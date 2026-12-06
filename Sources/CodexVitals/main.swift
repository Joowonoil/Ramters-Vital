import AppKit
import Combine
import Darwin
import SwiftUI

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var menuBarUsageController: MenuBarUsageController?
    private var presenter: PanelPresenter?
    private var styleObservation: AnyCancellable?
    private var geminiSignInWindow: GeminiSignInWindowController?
    private let viewModel = UsageViewModel()
    private let authMirrorService = CodexAuthMirrorService()
    private let githubStarPrompt = GitHubStarPromptModel()
    private var appUpdater: AppUpdater!

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let removedProfileKeys = try? CapturedProfileDedupeService.removeAllDuplicates(),
           !removedProfileKeys.isEmpty {
            try? AccountProfileStore.remove(profileKeys: removedProfileKeys)
        }
        authMirrorService.start()
        appUpdater = AppUpdater()
        setupStatusItem()
        setupPanel()
        geminiSignInWindow = GeminiSignInWindowController(viewModel: viewModel) { [weak self] in
            self?.statusItemFrame()
        }
        viewModel.refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        _ = authMirrorService.syncActiveAuth()
        authMirrorService.stop()
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.setAccessibilityLabel(AppInfo.name)
        menuBarUsageController = MenuBarUsageController(button: button, viewModel: viewModel)
        button.action = #selector(togglePopover(_:))
        button.target = self
    }

    /// The menu bar icon on the screen, for windows that hang from it.
    private func statusItemFrame() -> (rect: NSRect, screen: NSScreen)? {
        guard let button = statusItem.button, let window = button.window,
              let screen = window.screen ?? NSScreen.main else { return nil }
        return (window.convertToScreen(button.convert(button.bounds, to: nil)), screen)
    }

    // MARK: - Panel

    private func setupPanel() {
        guard let button = statusItem.button else { return }
        let root = ContentView(
            viewModel: viewModel,
            appUpdater: appUpdater,
            githubStarPrompt: githubStarPrompt
        )
        let controller = NSHostingController(rootView: root)
        controller.preferredContentSize = Self.preferredContentSize
        if #available(macOS 13.0, *) {
            controller.sizingOptions = [.preferredContentSize]
        }

        let presenter = PanelPresenter(controller: controller, anchorView: button) { Self.preferredContentSize }
        presenter.setHousing(viewModel.effectivePanelStyle.housing)
        presenter.onOpen = { [weak self] in self?.githubStarPrompt.presentIfNeeded() }
        self.presenter = presenter

        // Some styles live in a window of their own; picking one, or leaving it, moves an open panel across.
        styleObservation = viewModel.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.presenter?.setHousing(self.viewModel.effectivePanelStyle.housing)
            }
    }

    private static var preferredContentSize: NSSize {
        NSSize(width: ContentView.preferredWidth, height: ContentView.preferredHeight())
    }

    @objc private func togglePopover(_ sender: Any?) {
        presenter?.toggle()
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
#if DEBUG
    if CommandLine.arguments.contains("--render-sanitized-screenshot") {
        app.setActivationPolicy(.prohibited)
        do {
            try SanitizedScreenshotRenderer.render()
            Darwin.exit(EXIT_SUCCESS)
        } catch {
            fputs("Failed to render sanitized screenshot: \(error)\n", stderr)
            Darwin.exit(EXIT_FAILURE)
        }
    }
    if CommandLine.arguments.contains("--glass-preview") {
        // Looks only: no status item, no updater, no account services. See GlassPreview.swift.
        app.setActivationPolicy(.accessory)
        GlassPreview.shared.start()
        app.run()
        Darwin.exit(EXIT_SUCCESS)
    }
    if CommandLine.arguments.contains("--render-menu-bar-usage-preview") {
        app.setActivationPolicy(.prohibited)
        do {
            try MenuBarUsagePreviewRenderer.render()
            Darwin.exit(EXIT_SUCCESS)
        } catch {
            fputs("Failed to render menu bar usage preview: \(error)\n", stderr)
            Darwin.exit(EXIT_FAILURE)
        }
    }
#endif
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)   // hide from Dock
    app.run()
}
