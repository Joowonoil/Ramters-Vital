#if DEBUG
import AppKit
import SwiftUI

/// Shows the panel on screen in each style, over a backdrop of our own, and photographs it.
///
/// Glass is composited by the window server: drawn into an off-screen bitmap it is simply missing, along with
/// everything that stands on it. So the styles can only be looked at on a real screen.
///
/// Nothing here can reach real accounts. No status item, updater or account service is created, the accounts
/// are samples, `UsageViewModel.isPreviewOnly` turns refresh into a no-op, the windows ignore the mouse, and
/// the process quits by itself.
///
///     GLASS_OUT=<dir> GLASS_SHOTS="smoke:dark:list,crystal:light:settings" CodexVitals --glass-preview
///     GLASS_OUT=<dir> GLASS_MECHANICS=1 CodexVitals --glass-preview
///     GLASS_OUT=<dir> GLASS_SHOTS="" GLASS_BREATH=1 CodexVitals --glass-preview
///
/// A shot is `style:light|dark:list|rows|stress|settings|empty`. The second form drives the presenter through
/// opening, growing, changing hosts and closing, and writes what it measured to `mechanics.txt`. The third
/// photographs the lamp at the top and the bottom of its breath and measures what the breathing costs.
/// In ordinary shots every lamp is held at its brightest.
@MainActor
final class GlassPreview {
    static let shared = GlassPreview()

    private struct Shot {
        let name: String
        let style: PanelStyle
        let dark: Bool
        let scene: String
    }

    private let env = ProcessInfo.processInfo.environment
    private var outDir: URL { URL(fileURLWithPath: env["GLASS_OUT"] ?? NSTemporaryDirectory()) }
    private var backdrop: NSWindow?
    private var anchor: NSWindow?
    private var presenter: PanelPresenter?
    private var controller: NSViewController?
    private var viewModel: UsageViewModel?
    private var scene = NSRect.zero
    private var shots: [Shot] = []
    private var log: [String] = []

    func start() {
        let life = Double(env["GLASS_LIFETIME"] ?? "") ?? 40
        DispatchQueue.global().asyncAfter(deadline: .now() + life) { Darwin.exit(EXIT_SUCCESS) }
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        try? "\(ProcessInfo.processInfo.processIdentifier)".write(
            to: outDir.appendingPathComponent("pid"), atomically: true, encoding: .utf8
        )

        guard let screen = NSScreen.screens.first else { Darwin.exit(EXIT_FAILURE) }
        let visible = screen.visibleFrame
        let size = NSSize(width: min(900, visible.width - 80), height: min(860, visible.height - 40))
        scene = NSRect(x: visible.minX + 40, y: visible.maxY - 20 - size.height, width: size.width, height: size.height)

        let back = NSWindow(contentRect: scene, styleMask: [.borderless], backing: .buffered, defer: false)
        // Below the Crystal window, which floats, and above everything of the user's.
        back.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
        back.isReleasedWhenClosed = false
        back.ignoresMouseEvents = true
        back.hasShadow = false
        back.contentView = NSHostingView(rootView: BusyBackdrop())
        back.orderFrontRegardless()
        backdrop = back

        // Stands in for the status item: the panel hangs from this.
        let anchorRect = NSRect(x: scene.midX - 10, y: scene.maxY - 34, width: 20, height: 6)
        let anchor = NSWindow(contentRect: anchorRect, styleMask: [.borderless], backing: .buffered, defer: false)
        anchor.level = .floating
        anchor.isReleasedWhenClosed = false
        anchor.isOpaque = false
        anchor.backgroundColor = .clear
        anchor.ignoresMouseEvents = true
        anchor.contentView = NSView(frame: NSRect(origin: .zero, size: anchorRect.size))
        anchor.orderFrontRegardless()
        self.anchor = anchor

        if env["GLASS_MECHANICS"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.runMechanics() }
            return
        }
        shots = (env["GLASS_SHOTS"] ?? "classic:light:list").split(separator: ",").compactMap { item in
            let parts = item.split(separator: ":").map(String.init)
            guard parts.count == 3, let style = PanelStyle(rawValue: parts[0]) else { return nil }
            return Shot(name: item.replacingOccurrences(of: ":", with: "-"), style: style, dark: parts[1] == "dark", scene: parts[2])
        }
        // A photograph wants every lamp at the same point of its breath: the brightest.
        LampView.previewFreeze = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.run(0) }
    }

    private func finish() -> Never {
        // Leave the debug build's own settings as they were found.
        UserDefaults.standard.removeObject(forKey: PanelStyle.userDefaultsKey)
        UserDefaults.standard.removeObject(forKey: "groupByWorkspace")
        UserDefaults.standard.removeObject(forKey: "menuBarUsageHintDismissed")
        Darwin.exit(EXIT_SUCCESS)
    }

    /// A panel in the given style, hung from the anchor, that nobody can click.
    private func makePanel(style: PanelStyle, dark: Bool, scene: String) -> PanelPresenter {
        let viewModel = SanitizedScreenshotRenderer.glassPreviewViewModel(scene: scene)
        viewModel.panelStyle = style
        self.viewModel = viewModel
        let star = GitHubStarPromptModel(defaults: UserDefaults(suiteName: "GlassPreview")!)
        let root = ContentView(
            viewModel: viewModel, appUpdater: AppUpdater(startingUpdater: false), githubStarPrompt: star,
            startInSettings: scene == "settings"
        )
        // Rows must not show their hover state because the mouse happens to rest over the picture.
        .allowsHitTesting(false)
        .environment(\.colorScheme, dark ? .dark : .light)
        let controller = NSHostingController(rootView: root)
        // As the app does it: a generous size first, which the content then corrects.
        controller.preferredContentSize = NSSize(width: ContentView.preferredWidth, height: ContentView.preferredHeight())
        controller.sizingOptions = [.preferredContentSize]
        self.controller = controller
        let presenter = PanelPresenter(controller: controller, anchorView: anchor!.contentView!) {
            NSSize(width: ContentView.preferredWidth, height: ContentView.preferredHeight())
        }
        presenter.isInert = true
        presenter.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        presenter.setPrefersOwnWindow(viewModel.effectivePanelStyle.needsOwnWindow)
        return presenter
    }

    private func run(_ index: Int) {
        presenter?.close()
        presenter = nil
        guard index < shots.count else {
            if env["GLASS_BREATH"] == "1" { runBreath() } else { finish() }
            return
        }
        let shot = shots[index]
        let presenter = makePanel(style: shot.style, dark: shot.dark, scene: shot.scene)
        presenter.show()
        self.presenter = presenter
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            self.capture(shot.name)
            self.run(index + 1)
        }
    }

    /// The window server's own picture of the scene, which is the only place the glass exists.
    private func capture(_ name: String) {
        guard let primary = NSScreen.screens.first else { return }
        if env["GLASS_DIAGNOSE"] == "1" {
            // Only layers and owning apps, never titles: enough to see what stands in front of the scene.
            var lines = ["backdrop visible=\(backdrop?.isVisible ?? false) onActiveSpace=\(backdrop?.isOnActiveSpace ?? false) occluded=\(!(backdrop?.occlusionState.contains(.visible) ?? false)) level=\(backdrop?.level.rawValue ?? -1)"]
            lines.append("panel visible=\(presenter?.currentWindow?.isVisible ?? false) onActiveSpace=\(presenter?.currentWindow?.isOnActiveSpace ?? false) level=\(presenter?.currentWindow?.level.rawValue ?? -1) host=\(String(describing: presenter?.host))")
            let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
            for info in list.prefix(14) {
                let bounds = info[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
                lines.append("layer \(info[kCGWindowLayer as String] ?? "?") owner \(info[kCGWindowOwnerName as String] ?? "?") x \(Int(bounds["X"] ?? 0)) y \(Int(bounds["Y"] ?? 0)) w \(Int(bounds["Width"] ?? 0)) h \(Int(bounds["Height"] ?? 0))")
            }
            try? lines.joined(separator: "\n").write(to: outDir.appendingPathComponent("\(name)-diagnose.txt"), atomically: true, encoding: .utf8)
        }
        let rect = "\(Int(scene.minX)),\(Int(primary.frame.height - scene.maxY)),\(Int(scene.width)),\(Int(scene.height))"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-x", "-R", rect, outDir.appendingPathComponent("\(name).png").path]
        try? process.run()
        process.waitUntilExit()
    }

    // MARK: - The lamp's breath

    private func cpuSeconds() -> Double {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1e6
            + Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1e6
    }

    /// The share of one core this process used over the next `seconds`.
    private func measure(_ label: String, for seconds: Double, then next: @escaping () -> Void) {
        let cpu = cpuSeconds()
        let wall = ProcessInfo.processInfo.systemUptime
        after(seconds) {
            let share = (self.cpuSeconds() - cpu) / (ProcessInfo.processInfo.systemUptime - wall) * 100
            self.note(String(format: "%@: %.2f%% of a core over %.1f s", label, share, seconds))
            next()
        }
    }

    private func lamps(in view: NSView?) -> [LampView] {
        guard let view else { return [] }
        return (view as? LampView).map { [$0] } ?? view.subviews.flatMap { lamps(in: $0) }
    }

    private func lampReport() -> String {
        let all = lamps(in: controller?.view)
        return "lamps=\(all.count) breathing=\(all.filter(\.isBreathingForPreview).count)"
    }

    private func still(_ name: String, style: PanelStyle, dark: Bool, at point: Float, then next: @escaping () -> Void) {
        presenter?.close()
        LampView.previewFreeze = point
        let presenter = makePanel(style: style, dark: dark, scene: "rows")
        presenter.show()
        self.presenter = presenter
        after(1.1) {
            self.capture(name)
            next()
        }
    }

    /// Photographs the lamp at the top and the bottom of its breath, then lets it breathe and measures what
    /// that costs: with the panel open in the popover, closed, and open in the Crystal window, where the
    /// window is hidden and shown again rather than left.
    private func runBreath() {
        still("breath-dark-bright", style: .smoke, dark: true, at: 0) {
            self.measure("held still, panel open", for: 2.5) {
                self.still("breath-dark-dim", style: .smoke, dark: true, at: 1) {
                    self.still("breath-light-bright", style: .smoke, dark: false, at: 0) {
                        self.still("breath-light-dim", style: .smoke, dark: false, at: 1) {
                            self.live()
                        }
                    }
                }
            }
        }
    }

    private func live() {
        presenter?.close()
        LampView.previewFreeze = nil
        let presenter = makePanel(style: .smoke, dark: true, scene: "rows")
        presenter.show()
        self.presenter = presenter
        after(1.2) {
            self.note("popover open: \(self.lampReport())")
            self.measure("breathing, panel open", for: 4) {
                presenter.close()
                self.measure("panel closed", for: 2.5) {
                    presenter.show()
                    self.after(1.0) {
                        self.note("popover opened again: \(self.lampReport())")
                        presenter.close()
                        let crystal = self.makePanel(style: .crystal, dark: true, scene: "rows")
                        crystal.show()
                        self.presenter = crystal
                        self.after(1.2) {
                            self.note("crystal window open: \(self.lampReport())")
                            self.measure("breathing, crystal window open", for: 2) {
                                crystal.close()
                                self.after(0.5) {
                                    crystal.show()
                                    self.after(1.0) {
                                        self.note("crystal window shown again: \(self.lampReport())")
                                        crystal.close()
                                        self.finish()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Mechanics

    private func note(_ line: String) {
        log.append(line)
        try? log.joined(separator: "\n").write(to: outDir.appendingPathComponent("mechanics.txt"), atomically: true, encoding: .utf8)
    }

    private func after(_ seconds: Double, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func describe(_ presenter: PanelPresenter) -> String {
        let frame = presenter.currentWindow?.frame ?? .zero
        return "host=\(presenter.host.map { "\($0)" } ?? "none") frame=(x \(Int(frame.minX)) y \(Int(frame.minY)) w \(Int(frame.width)) h \(Int(frame.height)) top \(Int(frame.maxY)))"
    }

    private func firstScrollView(in view: NSView?) -> NSScrollView? {
        guard let view else { return nil }
        if let scroll = view as? NSScrollView, scroll.documentView != nil, (scroll.documentView?.frame.height ?? 0) > scroll.contentSize.height + 40 {
            return scroll
        }
        for child in view.subviews {
            if let found = firstScrollView(in: child) { return found }
        }
        return nil
    }

    private func scrollOffset() -> Int {
        Int(firstScrollView(in: controller?.view)?.contentView.bounds.origin.y ?? -1)
    }

    /// Opens Crystal on the Settings screen, scrolls it, and moves it between the two hosts the way picking a
    /// style does. The user must still be in Settings, where they were, afterwards.
    private func runMechanics() {
        let presenter = makePanel(style: .crystal, dark: false, scene: "settings")
        self.presenter = presenter
        var closes = 0
        let token = NotificationCenter.default.addObserver(forName: .vitalPanelDidClose, object: nil, queue: .main) { _ in closes += 1 }
        note("anchor bottom \(Int(anchor!.frame.minY)) midX \(Int(anchor!.frame.midX)) preset \(controller!.preferredContentSize)")

        presenter.show()
        // Straight after opening, before any layout pass has had its say: a window that opened tall would show here.
        note("1a first frame: \(describe(presenter))")
        after(0.8) {
            self.note("1b settled:     \(self.describe(presenter))")
            if let scroll = self.firstScrollView(in: self.controller?.view) {
                scroll.contentView.scroll(to: NSPoint(x: 0, y: 260))
                scroll.reflectScrolledClipView(scroll.contentView)
            }
            self.after(0.5) {
                self.note("2 scrolled settings: offset=\(self.scrollOffset())")
                self.capture("mechanics-1-crystal-settings")
                self.viewModel?.panelStyle = .smoke
                presenter.setPrefersOwnWindow(false)
                self.after(1.0) {
                    self.note("3 crystal -> smoke while open: \(self.describe(presenter)) shown=\(presenter.isShown) closes=\(closes) offset=\(self.scrollOffset())")
                    self.capture("mechanics-2-smoke-settings")
                    self.viewModel?.panelStyle = .crystal
                    presenter.setPrefersOwnWindow(true)
                    self.after(1.0) {
                        self.note("4 smoke -> crystal while open: \(self.describe(presenter)) shown=\(presenter.isShown) closes=\(closes) offset=\(self.scrollOffset())")
                        self.capture("mechanics-3-crystal-settings")
                        presenter.close()
                        self.after(0.4) {
                            // Once for real: the app comes forward, the window takes the keyboard, and Escape is a key press.
                            presenter.isInert = false
                            presenter.show()
                            self.after(0.7) {
                                let window = presenter.currentWindow
                                self.note("5 live open: \(self.describe(presenter)) key=\(window?.isKeyWindow ?? false) appActive=\(NSApp.isActive) level=\(window?.level.rawValue ?? -1) alertLevel=\(NSWindow.Level.modalPanel.rawValue)")
                                if let window, let escape = NSEvent.keyEvent(
                                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                    windowNumber: window.windowNumber, context: nil, characters: "\u{1B}",
                                    charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53
                                ) {
                                    NSApp.postEvent(escape, atStart: false)
                                }
                                self.after(0.5) {
                                    self.note("6 escape key press: shown=\(presenter.isShown) closes=\(closes)")
                                    presenter.close()
                                    NotificationCenter.default.removeObserver(token)
                                    self.finish()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// A desktop of our own to look through: a colourful wallpaper, a bright document and a dark editor.
struct BusyBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.16, green: 0.20, blue: 0.52), Color(red: 0.72, green: 0.25, blue: 0.55), Color(red: 0.98, green: 0.62, blue: 0.28)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle().fill(Color(red: 0.10, green: 0.80, blue: 0.85)).frame(width: 460).blur(radius: 70).offset(x: -260, y: -210)
            Circle().fill(Color(red: 1.0, green: 0.86, blue: 0.30)).frame(width: 340).blur(radius: 60).offset(x: 300, y: 250)
            Circle().fill(Color(red: 0.30, green: 0.85, blue: 0.45)).frame(width: 260).blur(radius: 55).offset(x: 330, y: -260)

            HStack(alignment: .top, spacing: 26) {
                document
                editor
            }
            .padding(.top, 150)
            .padding(.horizontal, 60)
        }
        .clipped()
    }

    private var document: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Quarterly notes").font(.system(size: 26, weight: .bold))
            ForEach(0..<16, id: \.self) { line in
                Text("The quick brown fox jumps over the lazy dog while the report keeps going on and on. ")
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .opacity(line % 5 == 4 ? 0 : 1)
            }
        }
        .foregroundStyle(.black)
        .padding(22)
        .frame(width: 400, height: 520, alignment: .topLeading)
        .background(.white, in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(0..<22, id: \.self) { line in
                HStack(spacing: 8) {
                    Text("func").foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.65))
                    Text("render\(line)(frame: CGRect)").foregroundStyle(Color(red: 0.55, green: 0.85, blue: 1.0))
                    Text("// \(line * 7)").foregroundStyle(Color(red: 0.5, green: 0.9, blue: 0.55))
                }
                .font(.system(size: 12.5, design: .monospaced))
                .padding(.leading, CGFloat(line % 3) * 14)
            }
        }
        .padding(20)
        .frame(width: 340, height: 520, alignment: .topLeading)
        .background(Color(red: 0.08, green: 0.09, blue: 0.12), in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.4), radius: 18, y: 8)
    }
}
#endif
