import AppKit
import SwiftUI

/// The studio's other apps, offered at the foot of Settings until the user closes the offer.
///
/// Nothing is fetched or recorded: the apps and their lines are written here, a click only opens the app's
/// page on the studio's website, and the links carry no tag. Prices and trials are left to those pages,
/// since they change and an installed copy would keep showing old ones.
enum StudioPromo {
    struct App: Identifiable {
        let id: String
        let name: String
        /// What the app does, in the words of its page.
        let pitch: String
        /// What it does for someone who keeps an eye on coding agents.
        let reason: String
        let url: URL
        let iconName: String
    }

    static let dismissedKey = "studioPromoDismissed"

    static let apps: [App] = [
        App(
            id: "menupip", name: "MenuPiP",
            pitch: "Picture-in-Picture from any window",
            reason: "Keep a Codex or Claude run in a floating window",
            url: URL(string: "https://ramterstudio.com/menupip/")!, iconName: "PromoMenuPiP"
        ),
        App(
            id: "lumimax", name: "LumiMax",
            pitch: "XDR brightness boost, up to 1600 nits",
            reason: "Coding by a bright window? Push an XDR screen past 100%",
            url: URL(string: "https://ramterstudio.com/lumimax/")!, iconName: "PromoLumiMax"
        ),
    ]

    private static let icons: [String: NSImage] = Dictionary(uniqueKeysWithValues: apps.compactMap { app in
        let bundled = Bundle.main.url(forResource: app.iconName, withExtension: "png")
        let repository = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Support/\(app.iconName).png")
        let image = bundled.flatMap { NSImage(contentsOf: $0) } ?? NSImage(contentsOf: repository)
        return image.map { (app.iconName, $0) }
    })

    /// Read once, from the app or, in a build run from the repository, from `Support/`.
    static func icon(_ name: String) -> NSImage? {
        icons[name]
    }
}

struct PromoAppIcon: View {
    private let image: NSImage?
    let size: CGFloat

    init(app: StudioPromo.App, size: CGFloat) {
        image = StudioPromo.icon(app.iconName)
        self.size = size
    }

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: size * 0.22, style: .continuous).fill(.quaternary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
