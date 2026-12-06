import XCTest
@testable import CodexVitals

final class AddAccountSetupTests: XCTestCase {
    private func state(
        _ provider: AccountProvider,
        tracked: Bool = true,
        pending: Bool = false,
        adding: AccountProvider? = nil,
        installed: Bool = true
    ) -> AddAccountState {
        AddAccountState.resolve(
            provider: provider,
            isTracked: tracked,
            hasPendingAction: pending,
            addingProvider: adding,
            toolInstalled: installed
        )
    }

    func testReadyWhenTrackedIdleAndInstalled() {
        for provider in AccountProvider.allCases {
            XCTAssertEqual(state(provider), .ready)
        }
    }

    func testTheProviderBeingAddedShowsProgress() {
        XCTAssertEqual(state(.claude, pending: true, adding: .claude), .adding)
        XCTAssertEqual(state(.codex, pending: true, adding: .claude), .busy)
        // A reconnect or switch is pending with no provider being added.
        XCTAssertEqual(state(.gemini, pending: true, adding: nil), .busy)
    }

    func testTrackingOffDisablesAdding() {
        // An account added while its provider is not tracked would not be shown.
        XCTAssertEqual(state(.codex, tracked: false), .trackingOff)
    }

    func testMissingToolPointsToItsInstallGuide() {
        XCTAssertEqual(state(.claude, installed: false), .needsInstall(URL(string: "https://code.claude.com/docs/en/setup")!))
        XCTAssertEqual(
            state(.gemini, tracked: false, installed: false),
            .needsInstall(URL(string: "https://antigravity.google/docs/getting-started/?tab=cli")!)
        )
    }

    func testGPTNeverNeedsATool() {
        XCTAssertNil(ProviderSignInTool.installURL(for: .codex))
        XCTAssertTrue(ProviderSignInTool.isInstalled(for: .codex))
        XCTAssertEqual(state(.codex, installed: false), .ready)
    }

    func testGeminiSignInWithoutAgySaysItIsMissing() async {
        do {
            try await GeminiCLIUsageClient(executableURL: nil).login()
            XCTFail("Expected the missing CLI error")
        } catch GeminiUsageError.cliMissing {
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
