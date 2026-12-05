import XCTest
@testable import CodexVitals

final class StudioPromoTests: XCTestCase {
    func testAppsOpenTheirOwnPageWithNothingAttached() {
        XCTAssertEqual(StudioPromo.apps.map(\.name), ["MenuPiP", "LumiMax"])
        for app in StudioPromo.apps {
            XCTAssertEqual(app.url.absoluteString, "https://ramterstudio.com/\(app.id)/", "Links carry no tag")
        }
    }

    func testCopyLeavesPricesAndTrialsToTheWebsite() {
        for app in StudioPromo.apps {
            let copy = "\(app.reason) \(app.pitch)".lowercased()
            XCTAssertFalse(copy.contains("$"))
            XCTAssertFalse(copy.contains("trial"))
            XCTAssertFalse(copy.contains("free"))
        }
    }

    func testIconsShipWithTheApp() {
        for app in StudioPromo.apps {
            XCTAssertNotNil(StudioPromo.icon(app.iconName), app.iconName)
        }
    }
}
