import Combine
import Foundation

/// Asks for a GitHub star once, after the app has been in use for a while.
@MainActor
final class GitHubStarPromptModel: ObservableObject {
    /// The key changed when the project moved to the Ramters-Vital repository,
    /// so an answer given for the old repository does not count and people are asked once more.
    static let completedKey = "ramtersVitalStarPromptCompleted"
    static let firstOpenKey = "ramtersVitalStarPromptFirstOpen"
    static let openCountKey = "ramtersVitalStarPromptOpenCount"
    static let minimumDaysOfUse = 3.0
    static let minimumOpens = 10

    @Published private(set) var isPresented = false

    private let defaults: UserDefaults
    private let now: () -> Date

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
    }

    /// Call each time the panel opens.
    func presentIfNeeded() {
        guard !defaults.bool(forKey: Self.completedKey) else { return }
        let opens = defaults.integer(forKey: Self.openCountKey) + 1
        defaults.set(opens, forKey: Self.openCountKey)
        let today = now()
        let firstOpen = defaults.object(forKey: Self.firstOpenKey) as? Date ?? today
        if defaults.object(forKey: Self.firstOpenKey) == nil { defaults.set(today, forKey: Self.firstOpenKey) }
        guard opens >= Self.minimumOpens,
              today.timeIntervalSince(firstOpen) >= Self.minimumDaysOfUse * 24 * 60 * 60 else { return }
        isPresented = true
    }

    #if DEBUG
    func presentForPreview() { isPresented = true }
    #endif

    func complete() {
        defaults.set(true, forKey: Self.completedKey)
        isPresented = false
    }
}
