import XCTest
@testable import CodexVitals

final class PanelStyleTests: XCTestCase {
    private let visible = NSRect(x: 0, y: 0, width: 1920, height: 1050)

    // MARK: - The setting

    func testNamesAreTheOnesShownInSettings() {
        XCTAssertEqual(
            PanelStyle.allCases.map(\.displayName),
            ["Classic", "Sheet", "Cards", "Lens", "Smoke", "Crystal", "Liquid", "Tiles"]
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

    func testThreeStylesLeaveThePopoverEachForItsOwnSheet() {
        XCTAssertEqual(PanelStyle.allCases.filter { $0.housing == .popover }, [.classic, .sheet, .cards, .lens, .smoke])
        XCTAssertEqual(PanelStyle.crystal.housing, .window(.clear))
        XCTAssertEqual(PanelStyle.liquid.housing, .window(.regular))
        XCTAssertEqual(PanelStyle.tiles.housing, .window(.none))
        XCTAssertEqual(PanelStyle.allCases.filter(\.usesLens), [.lens, .crystal])
        XCTAssertEqual(PanelStyle.allCases.filter(\.boxesGroups), [.cards, .tiles])
        // The two that stand on the system's glass with nothing mixed in, where text has to look after itself.
        XCTAssertEqual(PanelStyle.allCases.filter(\.isBareGlass), [.liquid, .tiles])
    }

    func testTilesAreDarkWhateverTheSystemIsSetTo() {
        let light = NSAppearance(named: .aqua)
        XCTAssertEqual(PanelPresenter.appearance(for: .none, otherwise: light)?.name, .darkAqua)
        XCTAssertEqual(PanelPresenter.appearance(for: .none, otherwise: nil)?.name, .darkAqua)
        // The sheets of glass follow the system.
        XCTAssertEqual(PanelPresenter.appearance(for: .regular, otherwise: light)?.name, .aqua)
        XCTAssertNil(PanelPresenter.appearance(for: .clear, otherwise: nil))
    }

    // MARK: - Row heights

    func testExtraLimitsAddOnlyTheRoomTheyNeed() {
        XCTAssertEqual(CompactRowLayout.rowHeight(hasAlias: true, supplementaryRows: 0), 40)
        XCTAssertEqual(CompactRowLayout.rowHeight(hasAlias: false, supplementaryRows: 0), 34)
        // Two lines of limits decide the height, so an alias makes no difference.
        XCTAssertEqual(CompactRowLayout.rowHeight(hasAlias: true, supplementaryRows: 1), 47)
        XCTAssertEqual(CompactRowLayout.rowHeight(hasAlias: false, supplementaryRows: 1), 47)
        XCTAssertEqual(CompactRowLayout.rowHeight(hasAlias: true, supplementaryRows: 2), 68)
    }

    // MARK: - The last row of a tile

    func testThePaneOfATilesLastRowCurvesWithTheTile() {
        let side = CompactRowLayout.paneTrailing(for: .tiles)
        let below = CompactRowLayout.paneVerticalInset + CompactRowLayout.tileBottomInset
        XCTAssertEqual(side, below)
        // The same centre for both curves, so the pane's corner is never cut and the gap stays even around it.
        XCTAssertEqual(CompactRowLayout.paneRadius(for: .tiles) + side, PanelStyle.tileCornerRadius)
        for style in PanelStyle.allCases where style != .tiles {
            XCTAssertEqual(CompactRowLayout.paneTrailing(for: style), CompactRowLayout.paneInset)
            XCTAssertEqual(CompactRowLayout.paneRadius(for: style), Theme.rowCornerRadius)
        }
    }

    // MARK: - Room for the lamp

    private var glassStyles: [PanelStyle] { PanelStyle.allCases.filter { $0 != .classic } }

    func testTheGutterComesOutOfUnusedRoomAndNoColumnGetsNarrower() {
        let plain = CompactRowLayout.metrics(totalWidth: 636)
        XCTAssertEqual(CompactRowLayout.gutter(for: .classic), 0)

        for style in glassStyles {
            let gutter = CompactRowLayout.gutter(for: style)
            let glass = CompactRowLayout.metrics(totalWidth: 636, gutter: gutter)

            XCTAssertGreaterThan(gutter, 0, "\(style)")
            XCTAssertEqual(glass.emailWidth, plain.emailWidth, "\(style)")
            XCTAssertEqual(glass.workspaceWidth, plain.workspaceWidth, "\(style)")
            XCTAssertEqual(glass.metricWidth, plain.metricWidth, "\(style)")
            XCTAssertEqual(plain.quotaAreaWidth - glass.quotaAreaWidth, gutter, "\(style)")

            // Two limits side by side, each a meter and its reset time, must still fit.
            let twoLimits = glass.spacing
                + (glass.metricWidth + 2 + glass.sessionResetWidth)
                + glass.spacing
                + (glass.metricWidth + 2 + glass.weeklyResetWidth)
            XCTAssertGreaterThanOrEqual(glass.quotaAreaWidth, twoLimits, "\(style)")
        }
    }

    func testTheLampStandsOutsideThePaneMidwayToWhatSurroundsIt() {
        for style in glassStyles {
            // From the row's own edge: a card or a tile ends where the row does, the panel one list margin
            // further out.
            let surround: CGFloat = style.boxesGroups ? 0 : -CompactRowLayout.listInset
            let pane = CompactRowLayout.paneInset + CompactRowLayout.gutter(for: style)
            let lampStart = CompactRowLayout.lampLeading(for: style)
            let lampEnd = lampStart + ActiveRowLamp.diameter

            XCTAssertEqual(lampStart - surround, pane - lampEnd, accuracy: 0.001, "\(style)")
            // Enough on either side to read as a gap.
            XCTAssertGreaterThanOrEqual(pane - lampEnd, 4.5, "\(style)")
        }
    }

    // MARK: - The lamp's breath

    func testTheLampNeverGoesOutAndTheLightAroundItFadesFurtherThanTheBead() {
        let dimmest = LampView.dimmest
        XCTAssertGreaterThanOrEqual(dimmest.bead, 0.5)
        XCTAssertLessThan(dimmest.glow, dimmest.bead)
        XCTAssertLessThan(dimmest.bloom, dimmest.glow)
        XCTAssertGreaterThan(dimmest.bloom, 0)

        XCTAssertEqual(LampView.opacity(dimmest: 0.3, at: 0), 1)
        XCTAssertEqual(LampView.opacity(dimmest: 0.3, at: 1), 0.3, accuracy: 0.0001)
        XCTAssertEqual(LampView.opacity(dimmest: 0.3, at: 0.5), 0.65, accuracy: 0.0001)
        XCTAssertEqual(LampView.opacity(dimmest: 0.3, at: 7), 0.3, accuracy: 0.0001)
    }

    func testTheLampIsStillWhenMotionIsUnwantedOrNobodyCanSeeIt() {
        XCTAssertTrue(LampView.shouldBreathe(allowed: true, inWindow: true, lowPower: false))
        // Reduce Motion, or a preview holding still.
        XCTAssertFalse(LampView.shouldBreathe(allowed: false, inWindow: true, lowPower: false))
        // The panel is closed.
        XCTAssertFalse(LampView.shouldBreathe(allowed: true, inWindow: false, lowPower: false))
        XCTAssertFalse(LampView.shouldBreathe(allowed: true, inWindow: true, lowPower: true))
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

    func testAHeightWithAFractionNeverMovesTheTopEdge() {
        // Content sizes come in half points; the window must hang from the same top whatever they round to.
        let anchor = NSRect(x: 900, y: 996, width: 20, height: 6)
        for height in [685.5, 686.0, 691.5, 692.4] {
            let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: height), visible: visible)
            XCTAssertEqual(frame.maxY, 989, "\(height)")
            XCTAssertEqual(frame.height, height.rounded(), "\(height)")
        }
    }

    func testAnAnchorInsideTheVisibleAreaKeepsItsGap() {
        // The preview hangs the panel from a view on the desktop rather than from the menu bar.
        let anchor = NSRect(x: 900, y: 800, width: 20, height: 6)
        let frame = PanelPresenter.windowFrame(anchor: anchor, content: NSSize(width: 652, height: 300), visible: visible)

        XCTAssertEqual(frame.maxY, 793)
    }
}
