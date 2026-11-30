import XCTest
@testable import CodexVitals

@MainActor
final class GitHubStarPromptTests: XCTestCase {
    private let day: TimeInterval = 24 * 60 * 60
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)

    func testPromptWaitsUntilTheAppHasBeenUsedForAWhile() {
        let defaults = makeDefaults()
        let model = makeModel(defaults)

        // Plenty of opens on the first day are not enough.
        open(model, times: GitHubStarPromptModel.minimumOpens + 5)
        XCTAssertFalse(model.isPresented)

        // Neither are enough days with too few opens.
        let quiet = makeDefaults()
        let seldom = makeModel(quiet)
        open(seldom, times: 1)
        clock += 30 * day
        open(seldom, times: GitHubStarPromptModel.minimumOpens - 2)
        XCTAssertFalse(seldom.isPresented)
        open(seldom, times: 1)
        XCTAssertTrue(seldom.isPresented)

        // The first model has now been in use long enough too, and its opens were kept.
        XCTAssertFalse(model.isPresented)
        open(makeModel(defaults), times: 1)
        open(model, times: 1)
        XCTAssertTrue(model.isPresented)
        XCTAssertFalse(defaults.bool(forKey: GitHubStarPromptModel.completedKey))
    }

    func testPromptStaysUntilTheUserMakesAChoiceAndNeverReturnsAfterwards() {
        let defaults = makeDefaults()
        let model = makeEligibleModel(defaults)
        XCTAssertTrue(model.isPresented)

        model.complete()
        XCTAssertFalse(model.isPresented)
        XCTAssertTrue(defaults.bool(forKey: GitHubStarPromptModel.completedKey))

        clock += 365 * day
        open(model, times: 50)
        open(makeModel(defaults), times: 1)
        XCTAssertFalse(model.isPresented)
    }

    func testAnAnswerForTheOldRepositoryDoesNotCount() {
        let defaults = makeDefaults()
        defaults.set(true, forKey: "githubStarPromptCompleted")

        XCTAssertTrue(makeEligibleModel(defaults).isPresented)
    }

    private func makeModel(_ defaults: UserDefaults) -> GitHubStarPromptModel {
        GitHubStarPromptModel(defaults: defaults) { [unowned self] in self.clock }
    }

    private func makeEligibleModel(_ defaults: UserDefaults) -> GitHubStarPromptModel {
        let model = makeModel(defaults)
        open(model, times: 1)
        clock += GitHubStarPromptModel.minimumDaysOfUse * day
        open(model, times: GitHubStarPromptModel.minimumOpens - 1)
        return model
    }

    private func open(_ model: GitHubStarPromptModel, times: Int) {
        for _ in 0..<times { model.presentIfNeeded() }
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "GitHubStarPromptTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock {
            defaults.removePersistentDomain(forName: suiteName)
        }
        return defaults
    }
}
