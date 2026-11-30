import XCTest
@testable import CodexVitals

final class PanelStyleTests: XCTestCase {
    private let visible = NSRect(x: 0, y: 0, width: 1920, height: 1050)

    // MARK: - The setting

    func testNamesAreTheOnesShownInSettings() {
        XCTAssertEqual(
            PanelStyle.allCases.map(\.displayName), ["Classic", "Sheet", "Cards", "Lens", "Smoke", "Crystal"]
        )
    }

    func testAMissingOrUnknownValueReadsAsClassic() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PanelStyleTests.unknown"))
        defaults.removePersistentDomain(forName: "PanelStyleTests.unknown")
        XCTAssertEqual(PanelStyle.stored(in: defaults), .classic)

        defaults.set("holographic", forKey: PanelStyle.userDefaultsKey)
        XCTAssertEqual(PanelStyle.stored(in: defaults), .classic)
        defaults.removePersistentDomain(forName: "PanelStyleTests.unknown")
    }

    func testAChosenStyleIsReadBack() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PanelStyleTests.saved"))
        defaults.removePersistentDomain(forName: "PanelStyleTests.saved")
        for style in PanelStyle.allCases {
            style.save(in: defaults)
            XCTAssertEqual(PanelStyle.stored(in: defaults), style)
        }
        defaults.removePersistentDomain(forName: "PanelStyleTests.saved")
    }

    func testClassicIsDrawnWhereGlassIsMissingOrUnwanted() {
        for style in PanelStyle.allCases {
            XCTAssertEqual(PanelStyle.effective(chosen: style, glassAvailable: true, reduceTransparency: false), style)
            XCTAssertEqual(PanelStyle.effective(chosen: style, glassAvailable: false, reduceTransparency: false), .classic)
            XCTAssertEqual(PanelStyle.effective(chosen: style, glassAvailable: true, reduceTransparency: true), .classic)
        }
    }

    func testOnlyCrystalLeavesThePopover() {
        XCTAssertEqual(PanelStyle.allCases.filter(\.needsOwnWindow), [.crystal])
        XCTAssertEqual(PanelStyle.allCases.filter(\.usesLens), [.lens, .crystal])
    }

    // MARK: - Where the Crystal window goes

    func testTheWindowHangsCentredUnderTheStatusItem() {
        let anchor = NSRect(x: 900, y: 1055, width: 30, height: 22)
        let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 500), visible: visible)

        XCTAssertEqual(frame.midX, anchor.midX, accuracy: 1)
        XCTAssertEqual(frame.maxY, 1042)
        XCTAssertEqual(frame.size, NSSize(width: 652, height: 500))
    }

    func testTheWindowStaysOnScreenNearTheRightEdge() {
        // Status items live at the right end of the menu bar.
        let anchor = NSRect(x: 1880, y: 1055, width: 30, height: 22)
        let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 500), visible: visible)

        XCTAssertEqual(frame.maxX, 1912)
        XCTAssertEqual(frame.width, 652)
    }

    func testTheWindowStaysOnScreenNearTheLeftEdge() {
        let anchor = NSRect(x: 10, y: 1055, width: 30, height: 22)
        let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 500), visible: visible)

        XCTAssertEqual(frame.minX, 8)
    }

    func testADisplayToTheLeftUsesItsOwnEdges() {
        let left = NSRect(x: -1920, y: 0, width: 1920, height: 1050)
        let anchor = NSRect(x: -60, y: 1055, width: 30, height: 22)
        let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 500), visible: left)

        XCTAssertEqual(frame.maxX, -8)
        XCTAssertTrue(left.contains(frame))
    }

    func testContentTallerThanTheScreenIsCutAtTheBottom() {
        let anchor = NSRect(x: 900, y: 1055, width: 30, height: 22)
        let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 2_000), visible: visible)

        XCTAssertEqual(frame.maxY, 1042)
        XCTAssertEqual(frame.minY, 8)
    }

    func testTheTopEdgeStaysPutWhileTheContentGrows() {
        let anchor = NSRect(x: 900, y: 1055, width: 30, height: 22)
        let short = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 400), visible: visible)
        let tall = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 560), visible: visible)

        XCTAssertEqual(short.maxY, tall.maxY)
        XCTAssertEqual(tall.height - short.height, 160)
    }

    func testAnAnchorInsideTheVisibleAreaKeepsItsGap() {
        // The preview hangs the panel from a view on the desktop rather than from the menu bar.
        let anchor = NSRect(x: 900, y: 800, width: 20, height: 6)
        let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 300), visible: visible)

        XCTAssertEqual(frame.maxY, 793)
    }
}
