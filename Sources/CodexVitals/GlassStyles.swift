import SwiftUI

// The surfaces of the panel, one answer per `PanelStyle`. Classic reproduces the opaque look exactly.

extension View {
    /// A lens of Liquid Glass behind the view, or a plain fill where the system has none.
    @ViewBuilder
    func lensGlass(_ shape: some Shape, tint: Color? = nil, fallback: Color) -> some View {
        #if compiler(>=6.2) && !VITAL_NO_GLASS
        if #available(macOS 26.0, *) {
            glassEffect(.regular.tint(tint), in: shape)
        } else {
            background(fallback, in: shape)
        }
        #else
        background(fallback, in: shape)
        #endif
    }
}

extension View {
    /// A piece of clear Liquid Glass behind the view: it shows what is behind it nearly unblurred and bends
    /// it at the rim. A plain fill where the system has none.
    @ViewBuilder
    func clearLensGlass(_ shape: some Shape, fallback: Color) -> some View {
        #if compiler(>=6.2) && !VITAL_NO_GLASS
        if #available(macOS 26.0, *) {
            glassEffect(.clear, in: shape)
        } else {
            background(fallback, in: shape)
        }
        #else
        background(fallback, in: shape)
        #endif
    }
}

/// What the whole panel stands on: the opaque background, or a veil over the system glass that keeps text in
/// contrast whatever is behind the panel.
struct PanelBackground: View {
    @Environment(\.panelStyle) private var style
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        switch style {
        case .classic:
            Theme.appBackground
        case .sheet:
            dark ? Color.black.opacity(0.20) : Color.white.opacity(0.30)
        case .cards:
            dark ? Color.black.opacity(0.12) : Color.white.opacity(0.10)
        case .lens:
            dark ? Color.black.opacity(0.24) : Color.white.opacity(0.26)
        case .crystal:
            CrystalVeil(dark: dark)
        case .liquid:
            LiquidLimit(dark: dark)
        case .tiles:
            // Each tile brings its own glass.
            Color.clear
        case .smoke:
            ZStack(alignment: .top) {
                dark ? Color(red: 0.055, green: 0.065, blue: 0.085).opacity(0.66)
                     : Color(red: 0.985, green: 0.985, blue: 0.992).opacity(0.62)
                // Light falling on the top edge of the pane.
                LinearGradient(
                    colors: [Color.white.opacity(dark ? 0.11 : 0.42), .clear],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 110)
            }
        }
    }
}

/// What Crystal's clear glass is veiled with.
///
/// Clear glass is dim, and text needs something to stand on. More white in the veil would brighten the pane
/// but also hide more of what is behind it. So in light mode the veil stays as thin as it was and light is
/// added on top of it instead: everything gets brighter by the same amount and stays as visible as before.
/// In dark mode a grey veil in place of a black one does the same thing.
///
/// Measured on macOS 27.2 over a dark window, a white one and a colourful wallpaper: +0.10 of luminance in
/// light mode and +0.06 in dark mode, with the difference between the bright and the dark backdrop unchanged.
struct CrystalVeil: View {
    let dark: Bool

    var body: some View {
        // Shaped like the window. The glass clips what it holds, but the veil should not depend on that.
        let shape = RoundedRectangle(cornerRadius: PanelStyle.windowCornerRadius, style: .continuous)
        if dark {
            shape.fill(Color(white: 0.14).opacity(0.42))
        } else {
            ZStack {
                shape.fill(Color.white.opacity(0.40))
                // Reaches the glass only while nothing between here and the window masks its contents.
                shape.fill(Color.white.opacity(0.10)).blendMode(.plusLighter)
            }
        }
    }
}

/// Keeps the system's glass on its own side of the middle.
///
/// The regular glass follows whatever is behind it: over a dark window it turns mid-grey in light mode, and
/// over a white one in dark mode, and there even black or white text has a contrast of only about 3. So in
/// light mode the sheet is given a floor, which changes nothing over a bright backdrop, and in dark mode it
/// is dimmed, which keeps the colours of what is behind it. Nothing is drawn around or behind the text.
struct LiquidLimit: View {
    let dark: Bool
    /// Never darker than this in light mode.
    static let floor = 0.70
    /// What is left of the glass's brightness in dark mode.
    static let dim = 0.60

    var body: some View {
        // Shaped like the window; see `CrystalVeil`.
        let shape = RoundedRectangle(cornerRadius: PanelStyle.windowCornerRadius, style: .continuous)
        if dark {
            shape.fill(Color(white: Self.dim)).blendMode(.multiply)
        } else {
            shape.fill(Color(white: Self.floor)).blendMode(.lighten)
        }
    }
}

/// The line under the header.
struct HeaderRule: View {
    @Environment(\.panelStyle) private var style

    var body: some View {
        switch style {
        case .classic:
            Divider().opacity(0.15)
        case .tiles:
            Color.clear.frame(height: PanelStyle.tileGap)
        case .smoke:
            // A thread of the brand colours, brightest in the middle.
            LinearGradient(
                colors: [.clear, Theme.brandAccent.opacity(0.85), Theme.healthyAccent.opacity(0.85), .clear],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(height: 1)
            .shadow(color: Theme.brandAccent.opacity(0.55), radius: 4, y: 1)
        default:
            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5)
        }
    }
}

/// The capsule that holds the header buttons.
struct ToolbarChrome: ViewModifier {
    @Environment(\.panelStyle) private var style
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        switch style {
        case .classic:
            content
                .background(.thinMaterial, in: Capsule())
                .background(Theme.toolbarSurface, in: Capsule())
                .clipShape(Capsule())
                .overlay { Capsule().stroke(Theme.toolbarBorder, lineWidth: 0.7) }
                .shadow(color: .white.opacity(0.24), radius: 0.7, y: -0.5)
                .shadow(color: .black.opacity(0.08), radius: 3, y: 1.5)
        case .lens, .crystal, .cards:
            content.lensGlass(Capsule(), fallback: Theme.toolbarSurface)
        case .sheet, .smoke, .liquid, .tiles:
            content
                .background(Color.white.opacity(dark ? 0.08 : 0.32), in: Capsule())
                .overlay { Capsule().strokeBorder(Color.white.opacity(dark ? 0.16 : 0.62), lineWidth: 0.6) }
        }
    }
}

/// The frame around the account list.
struct ListContainerChrome: ViewModifier {
    @Environment(\.panelStyle) private var style

    func body(content: Content) -> some View {
        if style == .classic {
            content
                .background(Theme.listSurfaceTint)
                .clipShape(RoundedRectangle(cornerRadius: Theme.panelCornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.panelCornerRadius, style: .continuous)
                        .stroke(Theme.listBorder, lineWidth: 0.6)
                }
        } else {
            content
        }
    }
}

/// A raised card: lit along its top edge, with a soft shadow below.
struct GlassCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = 14

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(dark ? Color.white.opacity(0.065) : Color.white.opacity(0.52), in: shape)
            .background(dark ? Color.black.opacity(0.28) : Color.clear, in: shape)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(dark ? 0.24 : 0.92), Color.white.opacity(dark ? 0.04 : 0.28)],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 0.8
                )
            }
            .shadow(color: .black.opacity(dark ? 0.32 : 0.10), radius: 9, y: 4)
    }
}

/// A recess: charts and other details that sit below the surface.
struct GlassWell: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = 10

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(Color.black.opacity(dark ? 0.26 : 0.055), in: shape)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [Color.black.opacity(dark ? 0.35 : 0.10), Color.white.opacity(dark ? 0.08 : 0.55)],
                        startPoint: .top, endPoint: .bottom
                    ),
                    lineWidth: 0.7
                )
            }
    }
}

/// A flat pane, a little brighter than the sheet it lies on.
struct GlassPane: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = 10

    func body(content: Content) -> some View {
        let dark = scheme == .dark
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(Color.white.opacity(dark ? 0.065 : 0.26), in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Color.white.opacity(dark ? 0.13 : 0.55), lineWidth: 0.6) }
    }
}

/// The one-line pointer to Menu Bar Usage.
struct HintChrome: ViewModifier {
    @Environment(\.panelStyle) private var style

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: style == .classic ? Theme.panelCornerRadius : 13, style: .continuous)
        switch style {
        case .classic:
            content
                .background(Theme.controlSelectedSurface, in: shape)
                .overlay { shape.stroke(Theme.controlSelectedBorder, lineWidth: 0.6) }
        case .cards:
            content.modifier(GlassCard(radius: 13))
        case .lens, .crystal:
            content.lensGlass(shape, tint: Theme.brandAccent.opacity(0.20), fallback: Theme.controlSelectedSurface)
        case .smoke:
            content
                .background(
                    LinearGradient(
                        colors: [Theme.brandAccent.opacity(0.24), Theme.brandAccent.opacity(0.04)],
                        startPoint: .leading, endPoint: .trailing
                    ),
                    in: shape
                )
                .overlay { shape.strokeBorder(Theme.brandAccent.opacity(0.32), lineWidth: 0.6) }
        case .tiles:
            content.modifier(TileGlass(fallback: Theme.controlSelectedSurface))
        case .sheet, .liquid:
            content.modifier(GlassPane(radius: 13))
        }
    }
}

/// One limit's chart under an unfolded row.
struct PaceCardChrome: ViewModifier {
    @Environment(\.panelStyle) private var style

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
        switch style {
        case .classic:
            content
                .background(Theme.metricSurface, in: shape)
                .overlay { shape.stroke(Theme.metricBorder, lineWidth: 0.5) }
        case .lens, .crystal:
            content.lensGlass(shape, fallback: Theme.metricSurface)
        case .cards, .smoke, .tiles:
            content.modifier(GlassWell(radius: Theme.rowCornerRadius))
        case .sheet, .liquid:
            content.modifier(GlassPane(radius: Theme.rowCornerRadius))
        }
    }
}

/// What a provider's group of accounts sits on.
struct ProviderSectionChrome: ViewModifier {
    @Environment(\.panelStyle) private var style
    let provider: AccountProvider

    func body(content: Content) -> some View {
        if style == .cards {
            content.modifier(GlassCard())
        } else if style == .tiles {
            content
                .padding(.bottom, CompactRowLayout.tileBottomInset)
                .modifier(TileGlass(fallback: Theme.settingsGroupSurface))
        } else {
            content.background(Theme.providerSectionSurface(for: provider))
        }
    }
}

/// A group of rows in Settings.
struct SettingsGroupChrome: ViewModifier {
    @Environment(\.panelStyle) private var style

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.settingsCardCornerRadius, style: .continuous)
        switch style {
        case .classic:
            content
                .background(Theme.settingsGroupSurface)
                .clipShape(shape)
                .overlay { shape.stroke(Theme.settingsGroupBorder, lineWidth: 1) }
        case .cards:
            content.modifier(GlassCard(radius: Theme.settingsCardCornerRadius))
        case .lens, .crystal:
            content.clipShape(shape).lensGlass(shape, fallback: Theme.settingsGroupSurface)
        case .tiles:
            content.modifier(TileGlass(fallback: Theme.settingsGroupSurface))
        case .sheet, .smoke, .liquid:
            content.modifier(GlassPane(radius: Theme.settingsCardCornerRadius))
        }
    }
}

/// The row of an account that is signed in on this Mac.
///
/// Green already says how much of a limit is left, so on glass it is not also spent on "in use": the row is
/// lifted on a pane of its own, or in the lens styles on a lens, and a small lamp is lit beside it.
struct ActiveRowBackground: View {
    @Environment(\.panelStyle) private var style
    @Environment(\.colorScheme) private var scheme
    let hovered: Bool

    var body: some View {
        let dark = scheme == .dark
        let shape = RoundedRectangle(
            cornerRadius: style.usesLens ? 13 : CompactRowLayout.paneRadius(for: style), style: .continuous
        )
        switch style {
        case .classic:
            shape.fill(Theme.activeRowSurface.opacity(hovered ? 1 : 0.78))
        case .lens, .crystal:
            Color.clear.lensGlass(shape, fallback: Theme.activeRowSurface)
        case .sheet, .cards, .smoke, .liquid, .tiles:
            // A raised pane: lit along its top edge, with a soft shadow below.
            // A tile is already as bright as white text allows, so there the pane adds less and leaves the work
            // to its edge.
            shape.fill(Color.white.opacity(style == .tiles ? 0.045 : dark ? 0.09 : 0.44))
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(dark ? 0.28 : 0.95), Color.white.opacity(dark ? 0.05 : 0.30)],
                            startPoint: .top, endPoint: .bottom
                        ),
                        lineWidth: 0.7
                    )
                }
                .shadow(color: .black.opacity(dark ? 0.30 : 0.10), radius: 5, y: 2)
        }
    }
}

// MARK: - Tiles

/// A tile, made the way Control Center makes its own: clear Liquid Glass with round corners and white text,
/// in light mode too.
///
/// Control Center itself (macOS 27.2, photographed over a white window, a dark one and a colourful wallpaper)
/// lets 68% of what is behind it through and adds 10% of grey. Over a wallpaper that is lovely; over a white
/// window its white text has a contrast of 1.7 and cannot be read. A panel full of small numbers cannot
/// afford that, so a tile is the same clear glass at about half that brightness: the glass's own grey is
/// taken out and what is left is dimmed, which keeps the colours of what is behind it and holds a white
/// window to a brightness of about 0.36. Estimated from the
/// brightness of the glass in captures and the colours of the text, names, emails, times, percentages and tags
/// then keep a contrast of about 3 or more over those backdrops, in ordinary rows and on the pane of the
/// account in use. Text that is dimmed on purpose was not measured.
struct TileGlass: ViewModifier {
    let fallback: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PanelStyle.tileCornerRadius, style: .continuous)
        content
            .background {
                // These reach the glass only while nothing between here and the window masks its contents.
                ZStack {
                    Color(white: 0.835).blendMode(.plusDarker)
                    Color(white: 0.60).blendMode(.multiply)
                }
            }
            .clipShape(shape)
            .clearLensGlass(shape, fallback: fallback)
    }
}

/// In the Tiles style the header is a tile of its own.
struct HeaderTile: ViewModifier {
    @Environment(\.panelStyle) private var style

    func body(content: Content) -> some View {
        if style == .tiles {
            content
                .modifier(TileGlass(fallback: Theme.headerSurface))
                .padding(.horizontal, CompactRowLayout.listInset)
        } else {
            content
        }
    }
}

/// In the Tiles style nothing lies behind the panel, so whatever is not part of a tile already gets one:
/// the empty states, the loading rows, the lines at the foot of the panel. Elsewhere this does nothing.
struct LooseTile: ViewModifier {
    @Environment(\.panelStyle) private var style
    /// Room inside the tile, for content that brings none.
    var inset: CGFloat = 0
    /// A gap above, for a tile that follows another.
    var gapAbove = false
    /// The panel's side margin, for content that does not already keep it.
    var keepsSideMargin = true
    var alignment: Alignment = .center

    func body(content: Content) -> some View {
        if style == .tiles {
            content
                .padding(inset)
                .frame(maxWidth: .infinity, alignment: alignment)
                .modifier(TileGlass(fallback: Theme.settingsGroupSurface))
                .padding(.horizontal, keepsSideMargin ? CompactRowLayout.listInset : 0)
                .padding(.top, gapAbove ? PanelStyle.tileGap : 0)
        } else {
            content
        }
    }
}

/// In the Tiles style whatever scrolls is cut to a tile's shape, so that a tile leaving the scrolling area
/// keeps round corners instead of being sliced straight.
struct TileScrollClip: ViewModifier {
    @Environment(\.panelStyle) private var style

    // One modifier for every style, with only the radius changing: an `if` here would make the scroll view a
    // different view when the style changes, and it would forget how far it was scrolled.
    func body(content: Content) -> some View {
        content.clipShape(
            RoundedRectangle(cornerRadius: style == .tiles ? PanelStyle.tileCornerRadius : 0, style: .continuous)
        )
    }
}

/// What covers the whole panel, such as the request for a star, is cut to a tile's shape in the Tiles style.
/// With a sheet behind the panel, the sheet does the cutting.
struct PanelOverlayClip: ViewModifier {
    @Environment(\.panelStyle) private var style

    func body(content: Content) -> some View {
        if style == .tiles {
            content
                .clipShape(RoundedRectangle(cornerRadius: PanelStyle.tileCornerRadius, style: .continuous))
                .padding(.horizontal, CompactRowLayout.listInset)
        } else {
            content
        }
    }
}
