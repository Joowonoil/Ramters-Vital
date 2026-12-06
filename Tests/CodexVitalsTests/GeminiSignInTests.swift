import XCTest
@testable import CodexVitals

final class GeminiSignInTests: XCTestCase {
    func testACodeIsHandedOverAsOneLine() throws {
        let input = GeminiSignInInput()
        XCTAssertFalse(input.submit("abc"), "Nothing is waiting yet")
        let pipe = Pipe()
        input.attach(pipe.fileHandleForWriting)
        XCTAssertFalse(input.submit("   "))
        XCTAssertFalse(input.submit("two\nlines"))
        XCTAssertTrue(input.submit("  4/0AbCd-efGh  "))
        input.detach()
        try pipe.fileHandleForWriting.close()
        XCTAssertEqual(String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self), "4/0AbCd-efGh\n")
        XCTAssertFalse(input.submit("abc"), "Nothing is waiting any more")
    }

    func testWhatAgyPrintsWhenItRejectsACodeReadsAsARejectedCode() {
        let printed = #"couldn't log in: token exchange failed: oauth2: "invalid_grant" "Malformed auth code.""#
        guard case .codeRejected = GeminiCLIUsageClient.signInError(output: printed) else {
            return XCTFail("Expected a rejected code")
        }
        guard case .unavailable = GeminiCLIUsageClient.signInError(output: "something else") else {
            return XCTFail("Expected a general failure")
        }
    }

    /// agy 1.5.24 prints a link and then waits on its input for the code; with no way in it gives up at once.
    private func fakeAgy() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("FakeAgy-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let script = directory.appendingPathComponent("agy")
        try """
        #!/bin/sh
        if [ "$1" = "--version" ]; then echo "1.5.24"; exit 0; fi
        echo "Open this link in a browser to log in with Google:"
        echo "https://accounts.google.com/o/oauth2/v2/auth?client_id=test"
        printf "Then paste the authorization code, or the full URL of the page you land on, and press Enter: "
        if ! read code; then echo "login cancelled: no authorization code was entered" >&2; exit 1; fi
        if [ "$code" = "good-code" ]; then echo "Signed in"; exit 0; fi
        echo 'couldn'"'"'t log in: token exchange failed: oauth2: "invalid_grant" "Malformed auth code."' >&2
        exit 1
        """.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
        return script
    }

    private func signIn(with code: String) async throws {
        let client = GeminiCLIUsageClient(executableURL: try fakeAgy())
        let login = Task { try await client.login() }
        // Wait until the stand-in is waiting for the code, then paste it as the panel would.
        var handedOver = false
        for _ in 0..<100 where !handedOver {
            try await Task.sleep(nanoseconds: 50_000_000)
            handedOver = GeminiSignInInput.shared.submit(code)
        }
        XCTAssertTrue(handedOver, "The sign-in never waited for a code")
        try await login.value
    }

    func testThePastedCodeCompletesTheSignIn() async throws {
        try await signIn(with: "good-code")
        XCTAssertFalse(GeminiSignInInput.shared.submit("late"), "Nothing waits once the sign-in is over")
    }

    func testARejectedCodeIsReportedAsSuch() async throws {
        do {
            try await signIn(with: "wrong-code")
            XCTFail("The sign-in should have failed")
        } catch GeminiUsageError.codeRejected {
        }
    }
}
