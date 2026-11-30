import SwiftUI

/// How the panel is dressed.
///
/// Everything except Classic is drawn on the glass that macOS 26 and later give a popover once nothing opaque of
/// ours covers it. Each style is a different idea of what floats and what stays flat.
enum PanelStyle: String, CaseIterable, Identifiable {
    /// Opaque surfaces; looks the same whatever is behind the panel.
    case classic
    /// One flat sheet of glass; structure comes from type and hairlines only.
    case sheet
    /// Each provider is a raised card on the sheet.
    case cards
    /// The sheet stays flat; the accounts in use and the controls are lenses of Liquid Glass.
    case lens
    /// A smoked pane: a heavier tint that keeps every number crisp, lit along its top edge.
    case smoke
    /// Clear Liquid Glass in a window of our own instead of the popover.
    case crystal

    static let userDefaultsKey = "panelStyle"
    /// The corners of the Crystal style's window.
    static let crystalCornerRadius: CGFloat = 24

    var id: String { rawValue }

    var displayName: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// Real glass lenses for the parts that matter.
    var usesLens: Bool { self == .lens || self == .crystal }

    /// Shown in a window of its own rather than in the popover.
    var needsOwnWindow: Bool { self == .crystal }

    /// Whether this Mac can draw anything but Classic. A build made with an SDK older than macOS 26 has no
    /// glass to draw with, so it only ever offers Classic. `VITAL_NO_GLASS` forces that build for checking it.
    static var isSelectable: Bool {
        #if compiler(>=6.2) && !VITAL_NO_GLASS
        if #available(macOS 26.0, *) { return true }
        #endif
        return false
    }

    /// An unknown or missing value reads as Classic.
    static func stored(in defaults: UserDefaults = .standard) -> PanelStyle {
        defaults.string(forKey: userDefaultsKey).flatMap(PanelStyle.init(rawValue:)) ?? .classic
    }

    func save(in defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.userDefaultsKey)
    }

    /// The style that is actually drawn: Classic wherever glass is missing or the user asked macOS for less of it.
    static func effective(chosen: PanelStyle, glassAvailable: Bool, reduceTransparency: Bool) -> PanelStyle {
        glassAvailable && !reduceTransparency ? chosen : .classic
    }
}

private struct PanelStyleKey: EnvironmentKey {
    static let defaultValue = PanelStyle.classic
}

extension EnvironmentValues {
    /// The style the panel is drawn in. Views outside the panel see Classic.
    var panelStyle: PanelStyle {
        get { self[PanelStyleKey.self] }
        set { self[PanelStyleKey.self] = newValue }
    }
}
