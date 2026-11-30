import SwiftUI

/// How the panel is dressed.
///
/// Everything except Classic is drawn on glass, which macOS 26 and later provide. Each style is a different
/// idea of what floats and what stays flat.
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
    /// One sheet of the system's regular Liquid Glass in a window of our own, kept on its own side of the middle.
    case liquid
    /// No sheet at all, as in Control Center: every part of the panel is a tile of clear Liquid Glass, always
    /// dark, and the desktop shows between them.
    case tiles

    /// What the panel is shown in.
    enum Housing: Equatable {
        /// The popover, which on macOS 26 and later is a sheet of glass itself.
        case popover
        /// A window of our own.
        case window(WindowSheet)
    }

    /// What lies behind the whole panel in a window of our own.
    enum WindowSheet: Equatable {
        /// Clear Liquid Glass: shows the most, blurs the least.
        case clear
        /// The system's regular Liquid Glass.
        case regular
        /// Nothing. The parts of the panel bring their own glass.
        case none
    }

    static let userDefaultsKey = "panelStyle"
    /// The corners of a window of our own.
    static let windowCornerRadius: CGFloat = 24
    /// The corners of a tile. Control Center's large tiles have corners of about 30 points, but nothing in them
    /// reaches into the corners; here the last row of a tile does, and at 30 its pane was cut off.
    static let tileCornerRadius: CGFloat = 20
    /// The gap between tiles; Control Center's is 12.5 to 13.5 points.
    static let tileGap: CGFloat = 12

    var id: String { rawValue }

    var displayName: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// Real glass lenses for the parts that matter.
    var usesLens: Bool { self == .lens || self == .crystal }

    var housing: Housing {
        switch self {
        case .classic, .sheet, .cards, .lens, .smoke: return .popover
        case .crystal: return .window(.clear)
        case .liquid: return .window(.regular)
        case .tiles: return .window(.none)
        }
    }

    /// Whether the panel stands on glass that follows the backdrop: the system's regular glass, or tiles of
    /// clear glass as in Control Center. How bright the panel is then depends on what is behind it, so the
    /// glass is kept within limits and coloured text is drawn further from the middle than elsewhere.
    var isBareGlass: Bool { self == .liquid || self == .tiles }

    /// Whether each provider's accounts stand in a box of their own. The lamp of the account in use then
    /// stands inside that box, since the box's edge is the nearest one.
    var boxesGroups: Bool { self == .cards || self == .tiles }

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
