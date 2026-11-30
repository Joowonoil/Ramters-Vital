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
            dark ? Color.black.opacity(0.42) : Color.white.opacity(0.40)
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

/// The line under the header.
struct HeaderRule: View {
    @Environment(\.panelStyle) private var style

    var body: some View {
        switch style {
        case .classic:
            Divider().opacity(0.15)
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
        case .sheet, .smoke:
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
        case .sheet:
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
        case .cards, .smoke:
            content.modifier(GlassWell(radius: Theme.rowCornerRadius))
        case .sheet:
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
        case .sheet, .smoke:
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
        let shape = RoundedRectangle(cornerRadius: style.usesLens ? 13 : Theme.rowCornerRadius, style: .continuous)
        switch style {
        case .classic:
            shape.fill(Theme.activeRowSurface.opacity(hovered ? 1 : 0.78))
        case .lens, .crystal:
            Color.clear.lensGlass(shape, fallback: Theme.activeRowSurface)
        case .sheet, .cards, .smoke:
            // A raised pane: lit along its top edge, with a soft shadow below.
            shape.fill(Color.white.opacity(dark ? 0.09 : 0.44))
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

/// The pilot lamp of the account that is signed in on this Mac.
///
/// In dark mode it is a white-hot core with a green halo. On a bright pane a white core would vanish and leave
/// a pale ring, so in light mode the lamp is a solid green bead with a smaller halo.
struct ActiveRowLamp: View {
    @Environment(\.colorScheme) private var scheme
    static let diameter: CGFloat = 5.5

    var body: some View {
        let dark = scheme == .dark
        Circle()
            .fill(
                RadialGradient(
                    colors: dark ? [.white, Theme.healthyAccent] : [Color(hex: "8CF0A6"), Color(hex: "23B851")],
                    center: .center, startRadius: 0, endRadius: dark ? 3.2 : Self.diameter / 2
                )
            )
            .frame(width: Self.diameter, height: Self.diameter)
            .shadow(color: Theme.healthyAccent.opacity(dark ? 0.95 : 0.75), radius: dark ? 3 : 2.5)
            .shadow(color: Theme.healthyAccent.opacity(dark ? 0.55 : 0.35), radius: dark ? 7 : 5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
