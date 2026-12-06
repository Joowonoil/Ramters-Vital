import AppKit
import XCTest
@testable import CodexVitals

/// The app has no Edit menu, so the field answers editing shortcuts itself, whatever the input source.
@MainActor
final class ShortcutTextFieldTests: XCTestCase {
    private func commandKey(_ typed: String, keyCode: UInt16, in window: NSWindow) -> NSEvent {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
            windowNumber: window.windowNumber, context: nil,
            characters: typed, charactersIgnoringModifiers: typed, isARepeat: false, keyCode: keyCode
        )!
    }

    func testSelectAllWorksWithAKoreanInputSource() throws {
        let window = NSWindow(
            contentRect: NSRect(x: -20000, y: -20000, width: 300, height: 60),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        let field = ShortcutTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.stringValue = "4/0AbCd"
        window.contentView?.addSubview(field)
        XCTAssertTrue(window.makeFirstResponder(field))
        let editor = try XCTUnwrap(field.currentEditor())
        editor.selectedRange = NSRange(location: 0, length: 0)

        // ⌘A on the A key while the 2-set Korean source is active carries ㅁ.
        XCTAssertTrue(field.performKeyEquivalent(with: commandKey("ㅁ", keyCode: 0, in: window)))
        XCTAssertEqual(editor.selectedRange, NSRange(location: 0, length: 7))
    }

    func testTheShortcutLetterFollowsTheTypedLetterOrTheKey() throws {
        let window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        XCTAssertEqual(ShortcutTextField.editingKey(commandKey("v", keyCode: 9, in: window)), "v")
        XCTAssertEqual(ShortcutTextField.editingKey(commandKey("ㅍ", keyCode: 9, in: window)), "v")
        // Another Latin layout puts V elsewhere; the typed letter decides.
        XCTAssertEqual(ShortcutTextField.editingKey(commandKey("v", keyCode: 47, in: window)), "v")
        XCTAssertNil(ShortcutTextField.editingKey(commandKey("ㅎ", keyCode: 4, in: window)))
    }

    func testAFieldNotBeingEditedLeavesTheShortcutAlone() {
        let window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        let field = ShortcutTextField(frame: NSRect(x: 0, y: 0, width: 100, height: 24))
        window.contentView?.addSubview(field)
        XCTAssertFalse(field.performKeyEquivalent(with: commandKey("a", keyCode: 0, in: window)))
    }
}
