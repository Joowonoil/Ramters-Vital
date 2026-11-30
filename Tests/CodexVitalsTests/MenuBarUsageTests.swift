import AppKit
import XCTest
@testable import CodexVitals

final class MenuBarUsageTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - Settings

    func testDefaultsRoundTripAndRecovery() throws {
        let suite = "MenuBarUsageTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let initial = MenuBarUsageSettings.stored(in: defaults)
        XCTAssertFalse(MenuBarUsageSettings.hasStoredValue(in: defaults))
        XCTAssertFalse(initial.isEnabled)
        XCTAssertEqual(initial.lines.map(\.window), [.fiveHour, .weekly])
        XCTAssertEqual(initial.slots.count, MenuBarUsageSettings.maxLines)

        var changed = initial
        changed.isEnabled = true
        changed.lineCount = 3
        changed.slots[2] = .init(source: .account("a|1"), window: .lowest)
        changed.percent = .inside
        changed.palette = .rainbow
        changed.showsMarkers = false
        changed.save(in: defaults)
        XCTAssertTrue(MenuBarUsageSettings.hasStoredValue(in: defaults))
        XCTAssertEqual(MenuBarUsageSettings.stored(in: defaults), changed)

        defaults.set(Data("not json".utf8), forKey: MenuBarUsageSettings.userDefaultsKey)
        XCTAssertEqual(MenuBarUsageSettings.stored(in: defaults), MenuBarUsageSettings())
    }

    func testPartialOrOutOfRangeValuesAreNormalized() throws {
        let json = #"{"isEnabled":true,"lineCount":9,"slots":[{"source":{"account":{"_0":"a|1"}},"window":"weekly"}],"percent":"sideways"}"#
        let settings = try JSONDecoder().decode(MenuBarUsageSettings.self, from: Data(json.utf8))

        XCTAssertTrue(settings.isEnabled)
        XCTAssertEqual(settings.lineCount, MenuBarUsageSettings.maxLines)
        XCTAssertEqual(settings.slots.count, MenuBarUsageSettings.maxLines)
        XCTAssertEqual(settings.slots[0], .init(source: .account("a|1"), window: .weekly))
        XCTAssertEqual(settings.slots[1].source, .active(.codex))
        XCTAssertEqual(settings.percent, .off)
        XCTAssertEqual(settings.palette, .standard)
        XCTAssertTrue(settings.showsMarkers)
    }

    func testSuggestedLinesFollowTheSignedInProvider() {
        let accounts = [account("gpt", provider: .codex), account("claude", provider: .claude)]
        let suggested = MenuBarUsageSettings.suggested(accounts: accounts) { $0.id == "claude" }

        XCTAssertEqual(suggested.lines.map(\.source), [.active(.claude), .active(.claude)])
        XCTAssertEqual(MenuBarUsageSettings.suggested(accounts: []) { _ in false }.slots[0].source, .active(.codex))
    }

    // MARK: - Values

    func testActiveSourceFollowsTheSignedInAccountAndEachLineReadsItsWindow() {
        var settings = MenuBarUsageSettings()
        settings.lineCount = 3
        let accounts = [
            account("spare", provider: .codex, fiveHour: 10, weekly: 20),
            account("mine", provider: .codex, fiveHour: 62, weekly: 81),
        ]

        let lines = resolve(settings, accounts, active: ["mine"]).lines

        XCTAssertEqual(lines.map(\.percent), [62, 81, 62])
        XCTAssertEqual(lines.map(\.accountName), ["mine@example.com", "mine@example.com", "mine@example.com"])
        XCTAssertEqual(lines.map(\.marker), [.none, .none, .none])
        XCTAssertEqual(lines[0].summary, "mine@example.com (GPT) · 5h — 62% left")
        XCTAssertEqual(lines[2].windowTitle, "Lowest (5h)")
    }

    func testMissingAccountsErrorsAndAbsentWindowsShowNoValueInsteadOfZero() {
        var settings = MenuBarUsageSettings()
        settings.lineCount = 3
        settings.slots = [
            .init(source: .active(.claude), window: .lowest),
            .init(source: .account("broken"), window: .lowest),
            .init(source: .account("monthly"), window: .fiveHour),
        ]
        let accounts = [
            account("broken", provider: .codex, hasError: true),
            account("monthly", provider: .codex, windows: [
                QuotaWindow(limitSeconds: 30 * 24 * 60 * 60, remainingPercent: 44, resetAfterSeconds: 900),
            ]),
        ]

        let lines = resolve(settings, accounts, active: []).lines
        XCTAssertEqual(lines.map(\.percent), [nil, nil, nil])
        XCTAssertEqual(lines[0].summary, "No account (Claude) · Lowest — no data")

        settings.slots[2].window = .lowest
        XCTAssertEqual(resolve(settings, accounts, active: []).lines[2].percent, 44)
    }

    func testALineSetToFiveHoursShowsTheWeeklyLimitOfAnAccountWithoutOne() {
        // Claude Ultra has no 5-hour limit.
        let ultra = account("ultra", provider: .claude, windows: [
            QuotaWindow(limitSeconds: QuotaWindow.weeklySeconds, remainingPercent: 64, resetAfterSeconds: 86_400),
        ])
        var settings = MenuBarUsageSettings()
        settings.lineCount = 2
        settings.slots = MenuBarUsageSettings.defaultSlots(for: .claude)
        let lines = resolve(settings, [ultra], active: ["ultra"]).lines

        XCTAssertEqual(lines.map(\.percent), [64, 64])
        XCTAssertEqual(lines.map(\.windowTitle), ["Weekly", "Weekly"])
        XCTAssertEqual(lines.first?.summary, "ultra@example.com (Claude) · Weekly — 64% left")

        // An account that has one still shows it, and one with neither shows no value.
        let max = account("max", provider: .claude)
        XCTAssertEqual(resolve(settings, [max], active: ["max"]).lines.first?.windowTitle, "5h")
        let monthly = account("monthly", provider: .claude, windows: [
            QuotaWindow(limitSeconds: 30 * 86_400, remainingPercent: 50, resetAfterSeconds: 86_400),
        ])
        XCTAssertNil(resolve(settings, [monthly], active: ["monthly"]).lines.first?.percent)
    }

    func testValuePastItsResetIsStaleAndTheNextResetIsReported() {
        var settings = MenuBarUsageSettings()
        let accounts = [account("mine", provider: .codex, fiveHour: 30, weekly: 80, fiveHourReset: 600, weeklyReset: 9_000)]

        let fresh = resolve(settings, accounts, active: ["mine"], lastRefresh: now.addingTimeInterval(-300))
        XCTAssertEqual(fresh.lines.map(\.isStale), [false, false])
        XCTAssertEqual(fresh.nextReset, now.addingTimeInterval(300))

        let late = resolve(settings, accounts, active: ["mine"], lastRefresh: now.addingTimeInterval(-700))
        XCTAssertEqual(late.lines.map(\.isStale), [true, false])
        XCTAssertEqual(late.nextReset, now.addingTimeInterval(8_300))
        XCTAssertEqual(late.lines[0].summary, "mine@example.com (GPT) · 5h — 30% left before reset")

        // A cached value whose timer has already run down to zero is stale however recent the refresh.
        let cached = [account("mine", provider: .codex, fiveHour: 30, weekly: 80, fiveHourReset: 0)]
        XCTAssertEqual(resolve(settings, cached, active: ["mine"], lastRefresh: now).lines.map(\.isStale), [true, false])
        XCTAssertTrue(resolve(settings, cached, active: ["mine"], lastRefresh: nil).lines[0].isStale)

        // A full bar stays full across a reset, and an unknown reset time is never treated as passed.
        settings.lineCount = 1
        let full = [account("mine", provider: .codex, fiveHour: 100, weekly: 80, fiveHourReset: 600)]
        XCTAssertFalse(resolve(settings, full, active: ["mine"], lastRefresh: now.addingTimeInterval(-700)).lines[0].isStale)
        XCTAssertNil(resolve(settings, accounts, active: ["mine"], lastRefresh: nil).nextReset)
        let unknown = [account("mine", provider: .codex, windows: [
            QuotaWindow(limitSeconds: QuotaWindow.fiveHourSeconds, remainingPercent: 30, resetAfterSeconds: 0, resetTimeKnown: false),
        ])]
        XCTAssertFalse(resolve(settings, unknown, active: ["mine"], lastRefresh: now).lines[0].isStale)
    }

    // MARK: - Markers

    func testMarkersNameProvidersWithLogosAndSameProviderAccountsWithNumbers() {
        typealias Marker = MenuBarUsageLine.Marker
        func markers(_ lines: [(String, AccountProvider?)]) -> [Marker] {
            MenuBarUsageResolver.markers(identities: lines.map(\.0), providers: lines.map(\.1))
        }

        XCTAssertEqual(markers([("a", .codex), ("a", .codex)]), [.none, .none])
        XCTAssertEqual(
            markers([("a", .codex), ("b", .claude), ("c", .gemini)]),
            [.provider(.codex), .provider(.claude), .provider(.gemini)]
        )
        XCTAssertEqual(markers([("a", .codex), ("b", .codex), ("c", .codex)]), [.number(1), .number(2), .number(3)])
        XCTAssertEqual(markers([("a", .codex), ("b", .codex), ("c", .claude)]), [.number(1), .number(2), .provider(.claude)])
        XCTAssertEqual(markers([("a", .codex), ("a", .codex), ("b", .codex)]), [.number(1), .number(1), .number(2)])
        XCTAssertEqual(markers([("a", .codex), ("a", .codex), ("c", .claude)]), [.provider(.codex), .provider(.codex), .provider(.claude)])
        XCTAssertEqual(markers([("a", .codex), ("missing:x", nil)]), [.number(1), .number(2)])
    }

    func testResolvedLinesCarryMarkersForDifferentAccounts() {
        var settings = MenuBarUsageSettings()
        settings.slots = [
            .init(source: .account("one"), window: .lowest),
            .init(source: .account("two"), window: .lowest),
            .init(source: .active(.claude), window: .lowest),
        ]
        settings.lineCount = 3
        let accounts = [
            account("one", provider: .codex), account("two", provider: .codex),
            account("claude", provider: .claude),
        ]

        let lines = resolve(settings, accounts, active: ["claude"]).lines
        XCTAssertEqual(lines.map(\.marker), [.number(1), .number(2), .provider(.claude)])
        XCTAssertEqual(lines[1].summary, "2  two@example.com (GPT) · Lowest (5h) — 62% left")

        settings.showsMarkers = false
        let plain = resolve(settings, accounts, active: ["claude"]).lines
        XCTAssertEqual(plain.map(\.marker), [.none, .none, .none])
        XCTAssertEqual(plain[1].summary, "two@example.com (GPT) · Lowest (5h) — 62% left")
    }

    // MARK: - Drawing

    @MainActor
    func testImageIsTintedByTheMenuBarUnlessItNeedsColor() {
        let symbol = NSImage(size: NSSize(width: 16, height: 16))
        func image(
            _ lines: [MenuBarUsageLine], _ percent: MenuBarUsageSettings.PercentPlacement = .off,
            _ palette: MenuBarUsageSettings.Palette = .standard
        ) -> NSImage {
            MenuBarUsageRenderer.image(symbol: symbol, lines: lines, percent: percent, palette: palette, isDark: true)
        }
        let healthy = [MenuBarUsageLine(percent: 62), MenuBarUsageLine(percent: 81)]
        let low = [MenuBarUsageLine(percent: 12)]
        let staleLow = [MenuBarUsageLine(percent: 12, isStale: true)]

        XCTAssertTrue(image(healthy).isTemplate)
        XCTAssertFalse(image(low).isTemplate)
        XCTAssertTrue(image(staleLow).isTemplate)
        XCTAssertTrue(image([MenuBarUsageLine(percent: nil), MenuBarUsageLine(percent: 0)], .beside, .rainbow).isTemplate)
        XCTAssertFalse(image(healthy, .off, .rainbow).isTemplate)

        XCTAssertTrue(MenuBarUsageRenderer.animates(lines: healthy, palette: .rainbow))
        XCTAssertFalse(MenuBarUsageRenderer.animates(lines: healthy, palette: .standard))
        XCTAssertFalse(MenuBarUsageRenderer.animates(lines: low, palette: .rainbow))

        XCTAssertEqual(image(healthy).size.height, MenuBarUsageRenderer.height)
        XCTAssertGreaterThan(image(healthy, .beside).size.width, image(healthy).size.width)
        XCTAssertGreaterThan(
            image([MenuBarUsageLine(percent: 62, marker: .number(1)), MenuBarUsageLine(percent: 81, marker: .number(2))]).size.width,
            image(healthy).size.width
        )
    }

    @MainActor
    func testEveryLineCountCanHoldThePercentageInsideTheBars() {
        let symbol = NSImage(size: NSSize(width: 16, height: 16))
        for count in 1...MenuBarUsageSettings.maxLines {
            let lines = (0..<count).map { MenuBarUsageLine(percent: Double(40 + $0 * 20)) }
            func width(_ percent: MenuBarUsageSettings.PercentPlacement) -> CGFloat {
                MenuBarUsageRenderer.image(
                    symbol: symbol, lines: lines, percent: percent, palette: .standard, isDark: false
                ).size.width
            }
            // Inside needs no column beside the bars, so it is narrower than Beside and wider than no percentage.
            XCTAssertLessThan(width(.inside), width(.beside), "\(count) lines")
            XCTAssertGreaterThan(width(.inside), width(.off), "\(count) lines")
        }
    }

    @MainActor
    func testRainbowMotionCoversOnlyBarsThatShowTheRainbow() throws {
        let symbol = NSImage(size: NSSize(width: 16, height: 16))
        func motion(
            _ lines: [MenuBarUsageLine], _ palette: MenuBarUsageSettings.Palette
        ) -> MenuBarUsageRenderer.RainbowMotion? {
            MenuBarUsageRenderer.rainbowMotion(
                symbolSize: symbol.size, lines: lines, percent: .inside, palette: palette, isDark: true, scale: 2
            )
        }
        let healthy = [MenuBarUsageLine(percent: 62), MenuBarUsageLine(percent: 81)]

        XCTAssertNil(motion(healthy, .standard))
        XCTAssertNil(motion([MenuBarUsageLine(percent: 12), MenuBarUsageLine(percent: 62, isStale: true)], .rainbow))

        let moving = try XCTUnwrap(motion(healthy, .rainbow))
        let image = MenuBarUsageRenderer.image(
            symbol: symbol, lines: healthy, percent: .inside, palette: .rainbow, isDark: true
        )
        XCTAssertEqual(moving.size, image.size)
        XCTAssertEqual(moving.mask.width, Int(image.size.width * 2))
        XCTAssertEqual(moving.mask.height, Int(image.size.height * 2))
        XCTAssertEqual(moving.strip.width, Int((image.size.width + moving.span) * 2))

        // The mask is clear over the symbol and opaque at the start of the first bar.
        let pixels = try XCTUnwrap(moving.mask.dataProvider?.data as Data?)
        func alpha(x: Int, yFromTop: Int) -> UInt8 { pixels[yFromTop * moving.mask.bytesPerRow + x * 4 + 3] }
        XCTAssertEqual(alpha(x: 8, yFromTop: 12), 0)
        XCTAssertEqual(alpha(x: 21 * 2 + 6, yFromTop: 12), 255)
    }

    func testPercentTextMatchesTheAccountList() {
        XCTAssertEqual(MenuBarUsageLine.percentText(61.6), String(format: "%.0f", 61.6))
        XCTAssertEqual(MenuBarUsageLine.percentText(100), "100")
        XCTAssertEqual(MenuBarUsageLine.percentText(0), "0")
    }

    // MARK: - Helpers

    private func resolve(
        _ settings: MenuBarUsageSettings, _ accounts: [Account], active: Set<String>, lastRefresh: Date? = nil
    ) -> MenuBarUsageResolver.Result {
        MenuBarUsageResolver.resolve(
            settings, accounts: accounts, isActive: { active.contains($0.id) }, lastRefresh: lastRefresh, now: now
        )
    }

    private func account(
        _ id: String,
        provider: AccountProvider,
        fiveHour: Double = 62,
        weekly: Double = 81,
        fiveHourReset: Double = 3_600,
        weeklyReset: Double = 86_400,
        windows: [QuotaWindow]? = nil,
        hasError: Bool = false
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
            weeklyResetSeconds: weeklyReset,
            quotaWindows: windows ?? [
                QuotaWindow(
                    limitSeconds: QuotaWindow.fiveHourSeconds, remainingPercent: fiveHour,
                    resetAfterSeconds: fiveHourReset
                ),
                QuotaWindow(
                    limitSeconds: QuotaWindow.weeklySeconds, remainingPercent: weekly,
                    resetAfterSeconds: weeklyReset
                ),
            ],
            hasError: hasError,
            errorMessage: hasError ? "Sign in again" : nil,
            provider: provider
        )
    }
}
