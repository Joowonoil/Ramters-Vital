import Foundation

/// What the menu bar shows beside the symbol: up to three quota bars, each bound to an account and a window.
struct MenuBarUsageSettings: Codable, Equatable {
    static let maxLines = 3
    static let userDefaultsKey = "menuBarUsage"

    enum Source: Codable, Hashable {
        /// Whichever account of this provider is signed in on this Mac.
        case active(AccountProvider)
        /// One saved account, by `Account.id`.
        case account(String)
    }

    enum Window: String, Codable, CaseIterable {
        case fiveHour, weekly, lowest

        var title: String {
            switch self {
            case .fiveHour: return "5h"
            case .weekly: return "Weekly"
            case .lowest: return "Lowest"
            }
        }
    }

    enum PercentPlacement: String, Codable, CaseIterable {
        case off, beside, inside

        var title: String {
            switch self {
            case .off: return "Off"
            case .beside: return "Beside"
            case .inside: return "Inside"
            }
        }
    }

    enum Palette: String, Codable, CaseIterable {
        case standard, rainbow

        var title: String {
            switch self {
            case .standard: return "Standard"
            case .rainbow: return "Rainbow"
            }
        }
    }

    struct Line: Codable, Equatable {
        var source: Source
        var window: Window
    }

    var isEnabled = false
    var lineCount = 2
    /// Always `maxLines` long, so lowering the line count keeps the hidden choices.
    var slots = Self.defaultSlots(for: .codex)
    var percent = PercentPlacement.off
    var palette = Palette.standard
    /// Provider logos and account numbers beside the bars.
    var showsMarkers = true

    var lines: [Line] { Array(slots.prefix(lineCount)) }

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = (try? values.decode(Bool.self, forKey: .isEnabled)) ?? false
        lineCount = (try? values.decode(Int.self, forKey: .lineCount)) ?? 2
        slots = (try? values.decode([Line].self, forKey: .slots)) ?? []
        percent = (try? values.decode(PercentPlacement.self, forKey: .percent)) ?? .off
        palette = (try? values.decode(Palette.self, forKey: .palette)) ?? .standard
        showsMarkers = (try? values.decode(Bool.self, forKey: .showsMarkers)) ?? true
        normalize()
    }

    private mutating func normalize() {
        lineCount = min(Self.maxLines, max(1, lineCount))
        let fallback = Self.defaultSlots(for: .codex)
        slots = Array((slots + fallback.dropFirst(min(slots.count, fallback.count))).prefix(Self.maxLines))
    }

    static func defaultSlots(for provider: AccountProvider) -> [Line] {
        [
            Line(source: .active(provider), window: .fiveHour),
            Line(source: .active(provider), window: .weekly),
            Line(source: .active(provider), window: .lowest),
        ]
    }

    /// First-time lines: the provider that has a signed-in account, so the bars are not empty when switched on.
    static func suggested(accounts: [Account], isActive: (Account) -> Bool) -> MenuBarUsageSettings {
        var settings = MenuBarUsageSettings()
        let provider = accounts.first(where: isActive)?.accountProvider
            ?? accounts.first?.accountProvider
            ?? .codex
        settings.slots = defaultSlots(for: provider)
        return settings
    }

    static func hasStoredValue(in defaults: UserDefaults = .standard) -> Bool {
        defaults.data(forKey: userDefaultsKey) != nil
    }

    static func stored(in defaults: UserDefaults = .standard) -> MenuBarUsageSettings {
        guard let data = defaults.data(forKey: userDefaultsKey),
              let settings = try? JSONDecoder().decode(MenuBarUsageSettings.self, from: data) else {
            return MenuBarUsageSettings()
        }
        return settings
    }

    func save(in defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(self) else { return }
        defaults.set(data, forKey: Self.userDefaultsKey)
    }
}

/// One bar, ready to draw.
struct MenuBarUsageLine: Equatable {
    enum Marker: Equatable {
        case none
        case provider(AccountProvider)
        case number(Int)
    }

    /// Remaining percent; `nil` when there is no value to show (no such account, window, or a load error).
    var percent: Double?
    /// The window's reset time has passed since the last refresh, so `percent` predates the reset.
    var isStale = false
    var marker = Marker.none
    var provider: AccountProvider?
    var accountName: String?
    var windowTitle = ""

    var summary: String {
        let name = accountName ?? "No account"
        let providerName = provider.map { " (\($0.groupName))" } ?? ""
        let value: String
        if let percent {
            value = "\(MenuBarUsageLine.percentText(percent))% left" + (isStale ? " before reset" : "")
        } else {
            value = "no data"
        }
        let prefix: String
        if case .number(let number) = marker { prefix = "\(number)  " } else { prefix = "" }
        return "\(prefix)\(name)\(providerName) · \(windowTitle) — \(value)"
    }

    /// Same rounding as the account list, so the menu bar and the panel never disagree.
    static func percentText(_ percent: Double) -> String {
        String(format: "%.0f", percent)
    }
}

enum MenuBarUsageResolver {
    struct Result: Equatable {
        var lines: [MenuBarUsageLine]
        /// When the next shown window resets, so the bar can be dimmed on time.
        var nextReset: Date?
    }

    static func resolve(
        _ settings: MenuBarUsageSettings,
        accounts: [Account],
        isActive: (Account) -> Bool,
        lastRefresh: Date?,
        now: Date = Date()
    ) -> Result {
        var nextReset: Date?
        var identities: [String] = []
        var lines: [MenuBarUsageLine] = settings.lines.map { line in
            let account = account(for: line.source, in: accounts, isActive: isActive)
            let window = account.flatMap { quotaWindow(line.window, in: $0) }
            var resolved = MenuBarUsageLine()
            resolved.provider = account?.accountProvider ?? line.source.provider
            resolved.accountName = account?.displayName
            resolved.windowTitle = window.map { title(of: line.window, showing: $0) } ?? line.window.title
            resolved.percent = window?.remainingPercent
            if let window, window.hasKnownResetTime, window.remainingPercent < 100 {
                // Cached values come back with the timer already run down to zero, which the list shows as "now".
                let reset = window.resetAfterSeconds > 0
                    ? lastRefresh?.addingTimeInterval(window.resetAfterSeconds) : .distantPast
                if let reset, reset <= now {
                    resolved.isStale = true
                } else if let reset {
                    nextReset = min(nextReset ?? reset, reset)
                }
            }
            identities.append(account?.id ?? line.source.identity)
            return resolved
        }
        if settings.showsMarkers {
            for (index, marker) in markers(identities: identities, providers: lines.map(\.provider)).enumerated() {
                lines[index].marker = marker
            }
        }
        return Result(lines: lines, nextReset: nextReset)
    }

    static func account(
        for source: MenuBarUsageSettings.Source,
        in accounts: [Account],
        isActive: (Account) -> Bool
    ) -> Account? {
        switch source {
        case .active(let provider):
            return accounts.first { $0.accountProvider == provider && isActive($0) }
        case .account(let id):
            return accounts.first { $0.id == id }
        }
    }

    /// What a line shows, which is the limit it was set to, except where `quotaWindow` stood in for a missing one.
    private static func title(of window: MenuBarUsageSettings.Window, showing shown: QuotaWindow) -> String {
        switch window {
        case .lowest: return "Lowest (\(shown.label))"
        case .fiveHour where shown.kind == .weekly: return MenuBarUsageSettings.Window.weekly.title
        case .fiveHour, .weekly: return window.title
        }
    }

    static func quotaWindow(_ window: MenuBarUsageSettings.Window, in account: Account) -> QuotaWindow? {
        guard !account.hasError else { return nil }
        switch window {
        // Some accounts have no 5-hour limit, such as Claude Ultra; their weekly limit is the one that counts.
        case .fiveHour: return account.fiveHourQuotaWindow ?? account.weeklyQuotaWindow
        case .weekly: return account.weeklyQuotaWindow
        case .lowest: return account.usageWindows.min { $0.remainingPercent < $1.remainingPercent }
        }
    }

    /// Lines of one account need no marker. A provider shown through a single account gets its logo when
    /// several providers are on screen; accounts that share a provider are numbered in order of appearance.
    static func markers(identities: [String], providers: [AccountProvider?]) -> [MenuBarUsageLine.Marker] {
        var distinct: [String] = []
        for identity in identities where !distinct.contains(identity) { distinct.append(identity) }
        guard distinct.count > 1 else { return identities.map { _ in .none } }

        var providerOfIdentity: [String: AccountProvider] = [:]
        for (identity, provider) in zip(identities, providers) {
            if let provider { providerOfIdentity[identity] = provider }
        }
        let shownProviders = Set(providerOfIdentity.values)
        var numbers: [String: Int] = [:]
        return identities.map { identity in
            if let provider = providerOfIdentity[identity], shownProviders.count > 1,
               providerOfIdentity.values.filter({ $0 == provider }).count == 1 {
                return .provider(provider)
            }
            if numbers[identity] == nil { numbers[identity] = numbers.count + 1 }
            return .number(numbers[identity]!)
        }
    }
}

private extension MenuBarUsageSettings.Source {
    var provider: AccountProvider? {
        if case .active(let provider) = self { return provider }
        return nil
    }

    var identity: String {
        switch self {
        case .active(let provider): return "active:\(provider.rawValue)"
        case .account(let id): return "missing:\(id)"
        }
    }
}
