import UserNotifications
import XCTest
@testable import CodexVitals

/// The sign-in window follows these phases: it is shown for anything but idle.
@MainActor
final class GeminiSignInPhaseTests: XCTestCase {
    private func waitFor(_ condition: () -> Bool) async throws {
        for _ in 0..<40 where !condition() { try await Task.sleep(nanoseconds: 25_000_000) }
    }

    func testTheWindowAppearsWhenAgyWaitsAndShowsTheOutcome() async throws {
        let vm = UsageViewModel(resetNotificationService: SilentNotifications())
        XCTAssertEqual(vm.geminiSignIn, .idle)
        let pipe = Pipe()
        GeminiSignInInput.shared.attach(pipe.fileHandleForWriting)
        defer { GeminiSignInInput.shared.detach() }
        try await waitFor { vm.geminiSignIn == .awaitingCode }
        XCTAssertEqual(vm.geminiSignIn, .awaitingCode, "agy waiting for the code shows the window")

        XCTAssertFalse(vm.submitGeminiCode("  "))
        XCTAssertTrue(vm.submitGeminiCode("4/0AbCd"))
        XCTAssertEqual(vm.geminiSignIn, .checking)

        vm.finishGeminiSignIn(error: GeminiUsageError.codeRejected)
        XCTAssertEqual(vm.geminiSignIn, .failed(GeminiUsageError.codeRejected.localizedDescription))
        vm.dismissGeminiSignIn()
        XCTAssertEqual(vm.geminiSignIn, .idle)
    }

    func testClosingTheWindowStopsASignInStillGoing() async throws {
        let vm = UsageViewModel(resetNotificationService: SilentNotifications())
        vm.showGeminiSignInForPreview(.awaitingCode)
        vm.dismissGeminiSignIn()
        XCTAssertEqual(vm.geminiSignIn, .idle)
        XCTAssertFalse(vm.hasPendingAccountAction)
    }

    func testAFailureBeforeTheCodeStepStaysInThePanel() {
        let vm = UsageViewModel(resetNotificationService: SilentNotifications())
        vm.finishGeminiSignIn(error: GeminiUsageError.sessionsRunning)
        XCTAssertEqual(vm.geminiSignIn, .idle, "no window pops up just to show an error the panel already shows")
        vm.showGeminiSignInForPreview(.checking)
        vm.finishGeminiSignIn(error: nil)
        XCTAssertEqual(vm.geminiSignIn, .connected)
    }
}

private final class SilentNotifications: UsageResetNotifying {
    func requestAuthorization() async -> Bool { false }
    func authorizationStatus() async -> UNAuthorizationStatus { .denied }
    func deliver(events: [UsageResetEvent]) async {}
}
