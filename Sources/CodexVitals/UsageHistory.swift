import Foundation

/// One reading of a limit: how much was left, and when that limit was due to reset.
struct UsageSample: Codable, Equatable, Sendable {
    var time: Date
    var remaining: Double
    var resetAt: Date?
}

/// Recent readings per account and limit. They exist only so that a pace can be worked out,
/// and they never leave this Mac.
struct UsageHistory: Codable, Equatable {
    static let keepFor: TimeInterval = 8 * 24 * 60 * 60
    static let maximumSamples = 400
    static let resetTolerance: TimeInterval = 15 * 60

    /// Account ID, then limit key, then readings from oldest to newest.
    private(set) var series: [String: [String: [UsageSample]]] = [:]

    /// Names a limit within its account. Custom limits can share a length, so they also carry their position.
    static func windowKey(_ window: QuotaWindow, index: Int) -> String {
        let duration = Int(window.limitSeconds.rounded())
        return window.kind == .custom ? "quota:\(duration):\(index)" : "quota:\(duration)"
    }

    func samples(accountID: String, windowKey: String) -> [UsageSample] {
        series[accountID]?[windowKey] ?? []
    }

    /// Records freshly fetched accounts only; an error or a cached value says nothing new about usage.
    mutating func record(_ accounts: [Account], at now: Date) {
        for account in accounts where !account.hasError && account.providerStatus != "cached" {
            for (index, window) in account.usageWindows.enumerated() {
                let key = Self.windowKey(window, index: index)
                var samples = series[account.id]?[key] ?? []
                let sample = UsageSample(
                    time: now, remaining: window.remainingPercent,
                    resetAt: window.hasKnownResetTime && window.resetAfterSeconds > 0
                        ? now.addingTimeInterval(window.resetAfterSeconds) : nil
                )
                if samples.count >= 2,
                   Self.continues(samples[samples.count - 1], sample),
                   Self.continues(samples[samples.count - 2], sample) {
                    // Nothing was used since the last two readings: stretch the flat stretch instead of growing it.
                    samples[samples.count - 1].time = now
                } else {
                    samples.append(sample)
                }
                samples.removeAll { now.timeIntervalSince($0.time) > Self.keepFor }
                if samples.count > Self.maximumSamples {
                    samples.removeFirst(samples.count - Self.maximumSamples)
                }
                series[account.id, default: [:]][key] = samples
            }
        }
        prune(at: now)
    }

    mutating func remove(accountID: String) {
        series[accountID] = nil
    }

    /// Drops limits and accounts that have not been read for longer than readings are kept.
    private mutating func prune(at now: Date) {
        for (accountID, windows) in series {
            let live = windows.filter { _, samples in
                samples.last.map { now.timeIntervalSince($0.time) <= Self.keepFor } ?? false
            }
            series[accountID] = live.isEmpty ? nil : live
        }
    }

    /// The same amount left in the same window.
    private static func continues(_ earlier: UsageSample, _ later: UsageSample) -> Bool {
        guard earlier.remaining == later.remaining else { return false }
        switch (earlier.resetAt, later.resetAt) {
        case let (a?, b?): return abs(a.timeIntervalSince(b)) <= resetTolerance
        case (nil, nil): return true
        default: return false
        }
    }

    #if DEBUG
    mutating func replace(_ samples: [UsageSample], accountID: String, windowKey: String) {
        series[accountID, default: [:]][windowKey] = samples
    }
    #endif
}

enum UsageHistoryStore {
    private static var url: URL {
        AppStorage.rootURL.appendingPathComponent("usage-history.json")
    }

    static func load() -> UsageHistory {
        guard let data = try? Data(contentsOf: url),
              let history = try? JSONDecoder().decode(UsageHistory.self, from: data) else {
            return UsageHistory()
        }
        return history
    }

    static func save(_ history: UsageHistory) {
        guard let data = try? JSONEncoder().encode(history) else { return }
        try? data.write(to: url, options: [.atomic])
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

/// Where a limit is heading at the recent rate of use.
struct UsagePace: Equatable {
    enum Outlook: Equatable {
        /// Too few readings to say anything yet.
        case collecting
        /// Nothing measurable was used lately.
        case idle
        /// Some will still be left when the limit resets.
        case lasts
        /// It will be empty before the reset.
        case runsOut(at: Date)
        case usedUp
    }

    var outlook: Outlook
    var percentPerHour: Double?
    var resetAt: Date?
    /// The readings of the current window, oldest first, for drawing.
    var samples: [UsageSample] = []
}

enum UsagePaceEstimator {
    /// Percentages move in whole steps, so a smaller drop is noise.
    static let minimumDrop = 1.0

    /// How far back the rate is measured: an hour for a 5-hour limit, a day for longer ones.
    static func lookback(limitSeconds: Double) -> TimeInterval {
        min(max(limitSeconds * 0.2, 30 * 60), 24 * 60 * 60)
    }

    static func estimate(
        samples: [UsageSample], remaining: Double, resetAt: Date?, limitSeconds: Double, now: Date
    ) -> UsagePace {
        let cycle = currentCycle(samples, resetAt: resetAt)
        guard remaining > 0.001 else {
            return UsagePace(outlook: .usedUp, resetAt: resetAt, samples: cycle)
        }
        let lookback = lookback(limitSeconds: limitSeconds)
        let start = now.addingTimeInterval(-lookback)
        let recent = cycle.filter { $0.time >= start }
        // A rate needs a reading from the lookback period itself, and enough time between the first and the last.
        guard let last = recent.last, let first = startingPoint(of: cycle, recent: recent, start: start),
              last.time.timeIntervalSince(first.time) >= lookback * 0.25 else {
            return UsagePace(outlook: .collecting, resetAt: resetAt, samples: cycle)
        }
        let drop = first.remaining - last.remaining
        guard drop >= minimumDrop else {
            return UsagePace(outlook: .idle, percentPerHour: 0, resetAt: resetAt, samples: cycle)
        }
        let perSecond = drop / last.time.timeIntervalSince(first.time)
        let emptyAt = max(now, last.time.addingTimeInterval(last.remaining / perSecond))
        let runsOut = resetAt.map { emptyAt < $0 } ?? true
        return UsagePace(
            outlook: runsOut ? .runsOut(at: emptyAt) : .lasts,
            percentPerHour: perSecond * 3_600, resetAt: resetAt, samples: cycle
        )
    }

    /// Where the lookback period begins: the level at its start, read off the line between the reading before it
    /// and the first one inside it, or simply the first reading inside when there is none before.
    private static func startingPoint(of cycle: [UsageSample], recent: [UsageSample], start: Date) -> UsageSample? {
        guard let inside = recent.first else { return nil }
        guard let before = cycle.last(where: { $0.time < start }) else { return inside }
        let share = start.timeIntervalSince(before.time) / inside.time.timeIntervalSince(before.time)
        return UsageSample(
            time: start, remaining: before.remaining + (inside.remaining - before.remaining) * share,
            resetAt: inside.resetAt
        )
    }

    /// The readings since the limit last reset: walking back from the newest, stop where the value was lower
    /// (it has been refilled since) or where the reset time belonged to another window.
    static func currentCycle(_ samples: [UsageSample], resetAt: Date?) -> [UsageSample] {
        var cycle: [UsageSample] = []
        for sample in samples.reversed() {
            if let newer = cycle.first {
                if sample.remaining < newer.remaining - 0.5 { break }
                if let a = sample.resetAt, let b = newer.resetAt,
                   abs(a.timeIntervalSince(b)) > UsageHistory.resetTolerance { break }
            } else if let resetAt, let own = sample.resetAt,
                      abs(own.timeIntervalSince(resetAt)) > UsageHistory.resetTolerance {
                // The newest reading already belongs to an earlier window.
                break
            }
            cycle.insert(sample, at: 0)
        }
        return cycle
    }
}
