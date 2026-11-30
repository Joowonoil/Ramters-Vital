import XCTest
@testable import CodexVitals

final class UsagePaceTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let fiveHours = QuotaWindow.fiveHourSeconds
    private let week = QuotaWindow.weeklySeconds

    // MARK: - History

    func testRecordsEachLimitOfAFreshAccount() {
        var history = UsageHistory()
        history.record([account("a", fiveHour: 80, weekly: 60)], at: now)

        XCTAssertEqual(samples(history, "a", fiveHours).map(\.remaining), [80])
        XCTAssertEqual(samples(history, "a", week).map(\.remaining), [60])
        XCTAssertEqual(samples(history, "a", fiveHours).first?.resetAt, now.addingTimeInterval(3_600))
    }

    func testSkipsAccountsThatWereNotActuallyFetched() {
        var history = UsageHistory()
        history.record(
            [account("failed", hasError: true), account("paused", status: "cached")], at: now
        )

        XCTAssertTrue(history.series.isEmpty)
    }

    func testAnUnchangedLimitStaysTwoReadingsLong() {
        var history = UsageHistory()
        for minute in stride(from: 0.0, through: 120, by: 10) {
            history.record(
                [account("a", fiveHour: 80, fiveHourReset: 10_800 - minute * 60)],
                at: now.addingTimeInterval(minute * 60)
            )
        }

        let flat = samples(history, "a", fiveHours)
        XCTAssertEqual(flat.count, 2)
        XCTAssertEqual(flat.first?.time, now)
        XCTAssertEqual(flat.last?.time, now.addingTimeInterval(7_200))
    }

    func testUseAfterAFlatStretchIsKept() {
        var history = UsageHistory()
        for (minute, left) in [(0.0, 80.0), (10, 80), (20, 80), (30, 77), (40, 77), (50, 74)] {
            history.record(
                [account("a", fiveHour: left, fiveHourReset: 7_200 - minute * 60)],
                at: now.addingTimeInterval(minute * 60)
            )
        }

        XCTAssertEqual(samples(history, "a", fiveHours).map(\.remaining), [80, 80, 77, 77, 74])
    }

    func testOldReadingsAndForgottenAccountsAreDropped() {
        var history = UsageHistory()
        history.record([account("gone", fiveHour: 50), account("a", fiveHour: 90)], at: now)
        let later = now.addingTimeInterval(UsageHistory.keepFor + 60)
        history.record([account("a", fiveHour: 70)], at: later)

        XCTAssertNil(history.series["gone"])
        XCTAssertEqual(samples(history, "a", fiveHours).map(\.remaining), [70])
    }

    func testRemovingAnAccountRemovesItsReadings() {
        var history = UsageHistory()
        history.record([account("a"), account("ab")], at: now)
        history.remove(accountID: "a")

        XCTAssertNil(history.series["a"])
        XCTAssertNotNil(history.series["ab"])
    }

    func testHistorySurvivesEncoding() throws {
        var history = UsageHistory()
        history.record([account("a", fiveHour: 80)], at: now)
        let decoded = try JSONDecoder().decode(UsageHistory.self, from: JSONEncoder().encode(history))

        XCTAssertEqual(decoded, history)
    }

    func testCustomLimitsOfTheSameLengthAreKeptApart() {
        let month = 30.0 * 24 * 60 * 60
        let first = QuotaWindow(limitSeconds: month, remainingPercent: 90, resetAfterSeconds: 1_000)
        let second = QuotaWindow(limitSeconds: month, remainingPercent: 40, resetAfterSeconds: 1_000)

        XCTAssertNotEqual(UsageHistory.windowKey(first, index: 0), UsageHistory.windowKey(second, index: 1))
        XCTAssertEqual(
            UsageHistory.windowKey(QuotaWindow(limitSeconds: fiveHours, remainingPercent: 1, resetAfterSeconds: 1), index: 3),
            "quota:18000"
        )
    }

    // MARK: - Pace

    func testOneReadingIsNotEnough() {
        let resetAt = now.addingTimeInterval(3 * 3_600)
        let pace = estimate([sample(0, 80, resetAt)], remaining: 80, resetAt: resetAt, limit: fiveHours)

        XCTAssertEqual(pace.outlook, .collecting)
        XCTAssertNil(pace.percentPerHour)
    }

    func testFastUseRunsOutBeforeTheReset() {
        // 20% in 40 minutes with 60% left: empty in two hours, an hour before the reset.
        let resetAt = now.addingTimeInterval(3 * 3_600)
        let pace = estimate(
            [sample(-40, 80, resetAt), sample(-20, 70, resetAt), sample(0, 60, resetAt)],
            remaining: 60, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.outlook, .runsOut(at: now.addingTimeInterval(2 * 3_600)))
        XCTAssertEqual(pace.percentPerHour ?? 0, 30, accuracy: 0.001)
    }

    func testSlowUseLastsUntilTheReset() {
        let resetAt = now.addingTimeInterval(3_600)
        let pace = estimate(
            [sample(-40, 80, resetAt), sample(0, 76, resetAt)], remaining: 76, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.outlook, .lasts)
        XCTAssertEqual(pace.percentPerHour ?? 0, 6, accuracy: 0.001)
    }

    func testNoUseIsIdle() {
        let resetAt = now.addingTimeInterval(3_600)
        let pace = estimate(
            [sample(-50, 76, resetAt), sample(0, 76, resetAt)], remaining: 76, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.outlook, .idle)
    }

    func testALimitWithNothingLeftIsUsedUp() {
        let resetAt = now.addingTimeInterval(3_600)
        let pace = estimate(
            [sample(-40, 20, resetAt), sample(0, 0, resetAt)], remaining: 0, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.outlook, .usedUp)
    }

    func testOnlyTheLastHourCountsForAFiveHourLimit() {
        // Heavy use three hours ago, nothing in the last hour.
        let resetAt = now.addingTimeInterval(3_600)
        let pace = estimate(
            [sample(-200, 100, resetAt), sample(-170, 60, resetAt), sample(-50, 60, resetAt), sample(0, 60, resetAt)],
            remaining: 60, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.outlook, .idle)
    }

    func testTheStartOfTheLookbackIsReadOffTheLineAcrossIt() {
        // 90% two hours ago, 70% now: half of that drop falls in the last hour.
        let resetAt = now.addingTimeInterval(2 * 3_600)
        let pace = estimate(
            [sample(-120, 90, resetAt), sample(0, 70, resetAt)], remaining: 70, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.percentPerHour ?? 0, 10, accuracy: 0.001)
        XCTAssertEqual(pace.outlook, .lasts)
    }

    func testReadingsFromBeforeTheResetAreLeftOut() {
        let previousReset = now.addingTimeInterval(-30 * 60)
        let resetAt = previousReset.addingTimeInterval(fiveHours)
        let pace = estimate(
            [
                sample(-90, 30, previousReset), sample(-60, 10, previousReset),
                sample(-20, 100, resetAt), sample(0, 96, resetAt),
            ],
            remaining: 96, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.samples.map(\.remaining), [100, 96])
        XCTAssertEqual(pace.percentPerHour ?? 0, 12, accuracy: 0.001)
    }

    func testReadingsOfAnEarlierWindowSayNothingAboutThisOne() {
        // The app was closed across a reset: every stored reading is from the window before.
        let previousReset = now.addingTimeInterval(-2 * 3_600)
        let resetAt = now.addingTimeInterval(3 * 3_600)
        let pace = estimate(
            [sample(-200, 50, previousReset), sample(-150, 20, previousReset)],
            remaining: 100, resetAt: resetAt, limit: fiveHours
        )

        XCTAssertEqual(pace.outlook, .collecting)
        XCTAssertTrue(pace.samples.isEmpty)
    }

    func testAWeeklyLimitIsMeasuredOverADay() {
        let resetAt = now.addingTimeInterval(3 * 86_400)
        let pace = estimate(
            [sample(-24 * 60, 60, resetAt), sample(-12 * 60, 54, resetAt), sample(0, 48, resetAt)],
            remaining: 48, resetAt: resetAt, limit: week
        )

        XCTAssertEqual(pace.percentPerHour ?? 0, 0.5, accuracy: 0.001)
        XCTAssertEqual(pace.outlook, .lasts)
        XCTAssertEqual(PaceText.rate(pace.percentPerHour ?? 0), "12% per day")
        XCTAssertEqual(PaceText.rate(33.2), "33% per hour")
    }

    // MARK: - Low usage

    func testCrossingAThresholdIsReportedOnce() {
        let before = account("a", fiveHour: 24)
        let after = account("a", fiveHour: 18)

        let first = UsageLowQuotaDetector.detect(previousAccounts: [before], currentAccounts: [after]) { _ in true }
        let second = UsageLowQuotaDetector.detect(
            previousAccounts: [after], currentAccounts: [account("a", fiveHour: 12)]
        ) { _ in true }

        XCTAssertEqual(first.map(\.threshold), [20])
        XCTAssertEqual(first.map(\.windowLabel), ["5h"])
        XCTAssertTrue(second.isEmpty)
    }

    func testFallingThroughBothLevelsReportsTheLowerOne() {
        let events = UsageLowQuotaDetector.detect(
            previousAccounts: [account("a", fiveHour: 40, weekly: 30)],
            currentAccounts: [account("a", fiveHour: 3, weekly: 30)]
        ) { _ in true }

        XCTAssertEqual(events.map(\.threshold), [5])
    }

    func testOnlyAccountsInUseAreReported() {
        let events = UsageLowQuotaDetector.detect(
            previousAccounts: [account("a", fiveHour: 40), account("b", fiveHour: 40)],
            currentAccounts: [account("a", fiveHour: 10), account("b", fiveHour: 10)]
        ) { $0.id == "b" }

        XCTAssertEqual(events.map(\.accountName), ["b@example.com"])
    }

    func testNewFailedAndPausedAccountsAreNotReported() {
        let events = UsageLowQuotaDetector.detect(
            previousAccounts: [account("failed", fiveHour: 40), account("paused", fiveHour: 40)],
            currentAccounts: [
                account("new", fiveHour: 3), account("failed", fiveHour: 3, hasError: true),
                account("paused", fiveHour: 3, status: "cached"),
            ]
        ) { _ in true }

        XCTAssertTrue(events.isEmpty)
    }

    func testLowUsageNotificationNamesTheAccountAndLimit() {
        let events = [
            UsageLowQuotaEvent(
                accountKey: "a", provider: .codex, accountName: "Lab One", windowLabel: "5h",
                remainingPercent: 18, threshold: 20
            ),
            UsageLowQuotaEvent(
                accountKey: "b", provider: .claude, accountName: "Research", windowLabel: "1w",
                remainingPercent: 0, threshold: 5
            ),
        ]

        XCTAssertEqual(UsageLowQuotaNotificationSummary.title(for: events), "Usage limit used up")
        XCTAssertEqual(
            UsageLowQuotaNotificationSummary.body(for: events),
            "GPT · Lab One: 5h 18% left\nClaude · Research: 1w used up"
        )
        XCTAssertEqual(UsageLowQuotaNotificationSummary.title(for: [events[0]]), "Usage running low")
    }

    // MARK: - Labels

    func testAccountGroupsAreNamedAfterTheProvider() {
        XCTAssertEqual(AccountProvider.codex.groupName, "GPT")
        XCTAssertEqual(AccountProvider.codex.displayName, "Codex")
        XCTAssertEqual(AccountProvider.claude.groupName, "Claude")
        XCTAssertEqual(AccountProvider.gemini.groupName, "Gemini")
    }

    func testRefreshAgeText() {
        func text(_ secondsAgo: TimeInterval, loading: Bool = false) -> String? {
            RefreshAgeFormatter.text(lastUpdated: now.addingTimeInterval(-secondsAgo), isLoading: loading, now: now)
        }

        XCTAssertEqual(text(20), "Updated just now")
        XCTAssertEqual(text(185), "Updated 3 min ago")
        XCTAssertEqual(text(2 * 3_600 + 5), "Updated 2 hr ago")
        XCTAssertEqual(text(3 * 86_400), "Updated 3d ago")
        XCTAssertEqual(text(185, loading: true), "Updating…")
        XCTAssertNil(RefreshAgeFormatter.text(lastUpdated: nil, isLoading: false, now: now))
    }

    func testNumbersAreOldOnceTwoAutomaticRefreshesWereMissed() {
        func isOld(_ minutesAgo: Double, every interval: TimeInterval?, loading: Bool = false) -> Bool {
            RefreshAgeFormatter.isOld(
                lastUpdated: now.addingTimeInterval(-minutesAgo * 60), isLoading: loading, now: now,
                refreshInterval: interval
            )
        }

        XCTAssertFalse(isOld(25, every: 600))
        XCTAssertTrue(isOld(35, every: 600))
        XCTAssertFalse(isOld(55, every: 1_800))
        XCTAssertTrue(isOld(65, every: 1_800))
        XCTAssertFalse(isOld(35, every: 600, loading: true))
        // With Auto Refresh off nothing was missed, however long ago the last refresh was.
        XCTAssertFalse(isOld(600, every: nil))
    }

    func testSearchFindsGPTAccountsByTheirGroupName() {
        XCTAssertTrue(account("a").searchText.contains("GPT"))
        XCTAssertTrue(account("a").searchText.contains("Codex"))
    }

    // MARK: - Helpers

    private func samples(_ history: UsageHistory, _ id: String, _ limit: Double) -> [UsageSample] {
        history.samples(accountID: id, windowKey: "quota:\(Int(limit))")
    }

    private func sample(_ minutesFromNow: Double, _ remaining: Double, _ resetAt: Date?) -> UsageSample {
        UsageSample(time: now.addingTimeInterval(minutesFromNow * 60), remaining: remaining, resetAt: resetAt)
    }

    private func estimate(
        _ samples: [UsageSample], remaining: Double, resetAt: Date?, limit: Double
    ) -> UsagePace {
        UsagePaceEstimator.estimate(
            samples: samples, remaining: remaining, resetAt: resetAt, limitSeconds: limit, now: now
        )
    }

    private func account(
        _ id: String,
        fiveHour: Double = 62,
        weekly: Double = 81,
        fiveHourReset: Double = 3_600,
        hasError: Bool = false,
        status: String = "ok"
    ) -> Account {
        Account(
            id: id,
            profileKey: id,
            email: "\(id)@example.com",
            workspace: "Personal",
            plan: "pro",
            sessionFree: fiveHour,
            weeklyFree: weekly,
            sessionResetSeconds: fiveHourReset,
            weeklyResetSeconds: 86_400,
            quotaWindows: [
                QuotaWindow(
                    limitSeconds: QuotaWindow.fiveHourSeconds, remainingPercent: fiveHour,
                    resetAfterSeconds: fiveHourReset
                ),
                QuotaWindow(
                    limitSeconds: QuotaWindow.weeklySeconds, remainingPercent: weekly, resetAfterSeconds: 86_400
                ),
            ],
            hasError: hasError,
            errorMessage: hasError ? "Sign in again" : nil,
            provider: .codex,
            providerStatus: status
        )
    }
}
