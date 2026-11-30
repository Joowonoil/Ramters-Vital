import AppKit
import SwiftUI

/// The pilot lamp of the account that is signed in on this Mac.
///
/// In dark mode it is a white-hot core with a green halo. On a bright pane a white core would vanish and leave
/// a pale ring, so in light mode the lamp is a solid green bead with a smaller halo.
///
/// The lamp breathes: it dims and brightens slowly, the halo more than the bead. Core Animation runs that in
/// the window server, so an open panel costs the app nothing for it. The lamp is still with Reduce Motion on
/// and in Low Power Mode.
struct ActiveRowLamp: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.lampBreathes) private var breathes

    static let diameter: CGFloat = 5.5
    /// Room for the halo: the layer-backed view is this much larger than the lamp on every side, so that
    /// nothing between it and the window can cut the halo off.
    static let haloMargin: CGFloat = 14

    var body: some View {
        LampRepresentable(dark: scheme == .dark, breathes: breathes && !reduceMotion)
            .frame(width: Self.diameter + Self.haloMargin * 2, height: Self.diameter + Self.haloMargin * 2)
            // Laid out as the lamp alone; the margin overhangs.
            .padding(-Self.haloMargin)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct LampBreathesKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// Whether lamps may breathe at all. Previews turn it off to hold still for a photograph.
    var lampBreathes: Bool {
        get { self[LampBreathesKey.self] }
        set { self[LampBreathesKey.self] = newValue }
    }
}

private struct LampRepresentable: NSViewRepresentable {
    let dark: Bool
    let breathes: Bool

    func makeNSView(context: Context) -> LampView { LampView() }

    func updateNSView(_ view: LampView, context: Context) {
        view.configure(dark: dark, breathes: breathes)
    }
}

/// The lamp, drawn with layers: a bead, a tight glow around it and a wide, faint bloom around that.
final class LampView: NSView {
    /// One breath, out and in again.
    static let cycle: CFTimeInterval = 4.4

    /// How much of each part is left at the bottom of a breath. The bead stays plainly lit, since it is what
    /// says "in use"; the light around it nearly goes out.
    static let dimmest: (bead: Float, glow: Float, bloom: Float) = (0.62, 0.30, 0.12)

    #if DEBUG
    /// Holds every lamp at one point of its breath for a photograph: 0 is brightest, 1 is dimmest.
    static var previewFreeze: Float?
    var isBreathingForPreview: Bool { bead.animation(forKey: "breath") != nil }
    #endif

    private let bloom = CALayer()
    private let glow = CALayer()
    private let bead = CAGradientLayer()
    private var dark = true
    private var breathes = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        let root = CALayer()
        root.masksToBounds = false
        layer = root
        wantsLayer = true
        for part in [bloom, glow, bead] { root.addSublayer(part) }
        bead.type = .radial
        bead.startPoint = CGPoint(x: 0.5, y: 0.5)
        bead.masksToBounds = true
        bloom.shadowOffset = .zero
        glow.shadowOffset = .zero
        NotificationCenter.default.addObserver(
            self, selector: #selector(conditionsChanged), name: .NSProcessInfoPowerStateDidChange, object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    /// The lamp is a light, not a control: clicks belong to the row under it.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// Glass must not wash the green out.
    override var allowsVibrancy: Bool { false }

    func configure(dark: Bool, breathes: Bool) {
        self.dark = dark
        self.breathes = breathes
        refresh()
    }

    override func layout() {
        super.layout()
        refresh()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Animations do not survive leaving a window, and a panel leaves its window every time it closes.
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        if let window {
            center.addObserver(
                self, selector: #selector(conditionsChanged), name: NSWindow.didChangeOcclusionStateNotification,
                object: window
            )
        }
        refresh()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        refresh()
    }

    @objc private func conditionsChanged() {
        if Thread.isMainThread {
            refresh()
        } else {
            DispatchQueue.main.async { [weak self] in self?.refresh() }
        }
    }

    /// Whether the lamp should be moving right now.
    static func shouldBreathe(allowed: Bool, inWindow: Bool, lowPower: Bool) -> Bool {
        allowed && inWindow && !lowPower
    }

    /// How opaque a part is at a point of the breath: 0 is brightest, 1 is dimmest.
    static func opacity(dimmest: Float, at point: Float) -> Float {
        1 + (dimmest - 1) * min(1, max(0, point))
    }

    private func refresh() {
        let diameter = ActiveRowLamp.diameter
        let frame = CGRect(
            x: bounds.midX - diameter / 2, y: bounds.midY - diameter / 2, width: diameter, height: diameter
        )
        let circle = CGPath(ellipseIn: CGRect(origin: .zero, size: frame.size), transform: nil)
        let green = CGColor(srgbRed: 0x30 / 255.0, green: 0xD1 / 255.0, blue: 0x58 / 255.0, alpha: 1)
        let parts: [(layer: CALayer, dimmest: Float)] = [
            (bead, Self.dimmest.bead), (glow, Self.dimmest.glow), (bloom, Self.dimmest.bloom),
        ]

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for part in parts {
            part.layer.frame = frame
            part.layer.contentsScale = window?.backingScaleFactor ?? 2
            part.layer.removeAnimation(forKey: "breath")
            part.layer.opacity = 1
        }
        bead.cornerRadius = diameter / 2
        if dark {
            // White-hot in the middle; the green is not quite reached at the rim.
            bead.colors = [CGColor(gray: 1, alpha: 1), green]
            let reach = 0.5 + 0.5 * 3.2 / (diameter / 2)
            bead.endPoint = CGPoint(x: reach, y: reach)
        } else {
            bead.colors = [
                CGColor(srgbRed: 0x8C / 255.0, green: 0xF0 / 255.0, blue: 0xA6 / 255.0, alpha: 1),
                CGColor(srgbRed: 0x23 / 255.0, green: 0xB8 / 255.0, blue: 0x51 / 255.0, alpha: 1),
            ]
            bead.endPoint = CGPoint(x: 1, y: 1)
        }
        glow.shadowPath = circle
        glow.shadowColor = green
        glow.shadowOpacity = dark ? 0.95 : 0.75
        glow.shadowRadius = dark ? 3 : 2.5
        bloom.shadowPath = circle
        bloom.shadowColor = green
        bloom.shadowOpacity = dark ? 0.55 : 0.35
        bloom.shadowRadius = dark ? 7 : 5

        #if DEBUG
        if let point = Self.previewFreeze {
            for part in parts { part.layer.opacity = Self.opacity(dimmest: part.dimmest, at: point) }
            CATransaction.commit()
            return
        }
        #endif
        CATransaction.commit()

        guard Self.shouldBreathe(
            allowed: breathes, inWindow: window != nil, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled
        ) else { return }

        let now = CACurrentMediaTime()
        for part in parts {
            let breath = CABasicAnimation(keyPath: "opacity")
            breath.fromValue = 1
            breath.toValue = part.dimmest
            breath.duration = Self.cycle / 2
            breath.autoreverses = true
            breath.repeatCount = .infinity
            breath.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            // Counted from a fixed point in time rather than from now, so that every lamp breathes in step
            // and a lamp that is lit again picks the breath up where the others are.
            breath.beginTime = part.layer.convertTime(now, from: nil) - now.truncatingRemainder(dividingBy: Self.cycle)
            part.layer.add(breath, forKey: "breath")
        }
    }
}
