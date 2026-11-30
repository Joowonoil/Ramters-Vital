import AppKit
import Combine

/// Keeps the status item image in step with the chosen symbol, the usage settings, and the accounts.
@MainActor
final class MenuBarUsageController {
    private enum Shown: Equatable {
        case symbol(MenuBarSymbol)
        case usage(
            symbol: MenuBarSymbol, lines: [MenuBarUsageLine], percent: MenuBarUsageSettings.PercentPlacement,
            palette: MenuBarUsageSettings.Palette, isDark: Bool
        )
    }

    private let button: NSStatusBarButton
    private let viewModel: UsageViewModel
    private var subscriptions: Set<AnyCancellable> = []
    private var appearanceObservation: NSKeyValueObservation?
    private var resetTimer: Timer?
    private var scheduledReset: Date?
    private var shown: Shown?
    private var rainbow: RainbowOverlayView?
    private var rainbowState: RainbowState?

    private struct RainbowState: Equatable {
        var shown: Shown?
        var scale: CGFloat
        var isMotionAllowed: Bool
    }

    init(button: NSStatusBarButton, viewModel: UsageViewModel) {
        self.button = button
        self.viewModel = viewModel

        // `objectWillChange` fires before the new value is stored, so read it on the next main-queue turn.
        viewModel.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.update() }
            .store(in: &subscriptions)
        // The menu bar is light or dark depending on the wallpaper behind it, not on the system appearance.
        appearanceObservation = button.observe(\.effectiveAppearance) { [weak self] _, _ in
            Task { @MainActor in self?.update() }
        }
        observe(.NSProcessInfoPowerStateDidChange, in: .default)
        observe(NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, in: NSWorkspace.shared.notificationCenter)
        observe(NSWindow.didChangeBackingPropertiesNotification, in: .default)
        button.postsFrameChangedNotifications = true
        _ = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification, object: button, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.centerRainbow() }
        }
        update()
    }

    private func observe(_ name: Notification.Name, in center: NotificationCenter) {
        // Lives as long as the app, so the observer is never removed.
        _ = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
    }

    private func update() {
        let settings = viewModel.menuBarUsage
        let symbol = viewModel.menuBarSymbol
        guard settings.isEnabled else {
            scheduleReset(nil)
            if shown != .symbol(symbol) {
                shown = .symbol(symbol)
                button.image = symbol.image
                button.toolTip = nil
            }
            updateRainbow()
            return
        }

        let result = viewModel.menuBarUsageLines()
        scheduleReset(result.nextReset)
        let next = Shown.usage(
            symbol: symbol, lines: result.lines, percent: settings.percent, palette: settings.palette,
            isDark: button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        )
        if shown != next {
            shown = next
            button.image = MenuBarUsageRenderer.image(
                symbol: symbol.image, lines: result.lines, percent: settings.percent, palette: settings.palette,
                isDark: button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            )
            button.toolTip = result.lines.map(\.summary).joined(separator: "\n")
        }
        updateRainbow()
    }

    // MARK: - Rainbow motion

    /// The rainbow stands still when motion is unwanted.
    private var isMotionAllowed: Bool {
        !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// The image already holds a still rainbow. Motion is a layer on top of it, animated by the window server,
    /// because replacing the status item image many times a second is costly.
    private func updateRainbow() {
        let state = RainbowState(
            shown: shown, scale: button.window?.backingScaleFactor ?? 2, isMotionAllowed: isMotionAllowed
        )
        guard state != rainbowState else { return }
        rainbowState = state
        guard state.isMotionAllowed,
              case .usage(let symbol, let lines, let percent, let palette, let isDark) = shown,
              let motion = MenuBarUsageRenderer.rainbowMotion(
                  symbolSize: symbol.image.size, lines: lines, percent: percent, palette: palette, isDark: isDark,
                  scale: state.scale
              ) else {
            rainbow?.removeFromSuperview()
            rainbow = nil
            return
        }
        let overlay = rainbow ?? RainbowOverlayView()
        if overlay.superview == nil {
            button.addSubview(overlay)
            rainbow = overlay
        }
        overlay.setFrameSize(motion.size)
        centerRainbow()
        overlay.show(motion, cycle: MenuBarUsageRenderer.rainbowCycleSeconds)
    }

    /// The button centres its image, so the overlay is centred the same way and follows the button's size.
    private func centerRainbow() {
        guard let rainbow else { return }
        rainbow.setFrameOrigin(NSPoint(
            x: (button.bounds.width - rainbow.frame.width) / 2, y: (button.bounds.height - rainbow.frame.height) / 2
        ))
    }

    // MARK: - Reset

    /// A value from before its reset is dimmed at the reset time, without waiting for the next refresh.
    private func scheduleReset(_ date: Date?) {
        guard date != scheduledReset else { return }
        scheduledReset = date
        resetTimer?.invalidate()
        resetTimer = nil
        guard let date else { return }
        let timer = Timer(fire: date.addingTimeInterval(1), interval: 0, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.scheduledReset = nil
                self?.update()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        resetTimer = timer
    }
}

/// Slides a spectrum behind a mask shaped like the filled bars. Clicks pass through to the status item.
private final class RainbowOverlayView: NSView {
    private let strip = CALayer()
    private let maskLayer = CALayer()
    private var motion: MenuBarUsageRenderer.RainbowMotion?
    private var cycle: TimeInterval = 0

    init() {
        super.init(frame: .zero)
        let root = CALayer()
        root.addSublayer(strip)
        root.mask = maskLayer
        layer = root
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ motion: MenuBarUsageRenderer.RainbowMotion, cycle: TimeInterval) {
        self.motion = motion
        self.cycle = cycle
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let bounds = CGRect(origin: .zero, size: motion.size)
        maskLayer.frame = bounds
        maskLayer.contents = motion.mask
        maskLayer.contentsScale = motion.scale
        strip.contents = motion.strip
        strip.contentsScale = motion.scale
        strip.frame = CGRect(x: -motion.span, y: 0, width: motion.size.width + motion.span, height: motion.size.height)
        CATransaction.commit()
        if strip.animation(forKey: Self.animationKey) == nil { restart() }
    }

    /// Layer animations are dropped whenever the view leaves a window.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil, motion != nil { restart() }
    }

    private static let animationKey = "flow"

    private func restart() {
        guard let motion else { return }
        let animation = CABasicAnimation(keyPath: "position.x")
        animation.byValue = motion.span
        animation.duration = cycle
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.isRemovedOnCompletion = false
        strip.add(animation, forKey: Self.animationKey)
    }
}
