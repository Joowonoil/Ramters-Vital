import AppKit
import SwiftUI

extension Notification.Name {
    /// Posted when the panel goes away, whichever window it was in.
    static let vitalPanelDidClose = Notification.Name("VitalPanelDidClose")
}

/// Puts the panel under the status item: in a popover, or for the Crystal style in a glass window of its own.
///
/// One view controller is moved between the two, so whatever the user was doing survives a change of style
/// while the panel is open. The popover is the fallback for everything: if the window cannot be shown, the
/// panel still opens, and Settings is still there to pick another style.
@MainActor
final class PanelPresenter: NSObject, NSPopoverDelegate {
    enum Host { case popover, window }

    private let controller: NSViewController
    private weak var anchorView: NSView?
    private let initialSize: () -> NSSize
    private let popover = NSPopover()
    private var window: NSPanel?
    private var sizeObservation: NSKeyValueObservation?
    private var outsideClickMonitor: Any?
    private var escapeMonitor: Any?
    private var observers: [NSObjectProtocol] = []
    /// A window that failed once is not tried again in this run.
    private var windowFailed = false

    /// Where the panel is right now, or nil while it is closed.
    private(set) var host: Host?
    private(set) var prefersOwnWindow = false
    var isShown: Bool { host != nil }
    /// Called when the user opens the panel, not when it merely moves between hosts.
    var onOpen: (() -> Void)?
    var onClose: (() -> Void)?

    /// For previews: a fixed appearance, and windows that neither take clicks nor watch for them.
    var appearance: NSAppearance?
    var isInert = false
    var currentWindow: NSWindow? { host == .window ? window : controller.view.window }

    init(controller: NSViewController, anchorView: NSView, initialSize: @escaping () -> NSSize) {
        self.controller = controller
        self.anchorView = anchorView
        self.initialSize = initialSize
        super.init()
        popover.animates = false
        popover.delegate = self
    }

    // MARK: - Opening and closing

    func toggle() {
        if isShown { close() } else { show() }
    }

    func show() {
        guard host == nil else { return }
        present()
        if host != nil { onOpen?() }
    }

    func close() {
        guard let host else { return }
        switch host {
        case .popover:
            popover.close()
            if self.host == .popover, !popover.isShown { finishClose() }
        case .window:
            dismantleWindow()
            finishClose()
        }
    }

    /// Follows the style: moves an open panel to the other host, and remembers the choice for the next opening.
    func setPrefersOwnWindow(_ value: Bool) {
        guard value != prefersOwnWindow else { return }
        prefersOwnWindow = value
        guard let host, (host == .window) != (value && !windowFailed) else { return }
        stopWatching()
        // Cleared first: the popover reports its closing at once, and this is a move, not a close.
        self.host = nil
        switch host {
        case .popover: popover.close()
        case .window: dismantleWindow()
        }
        present()
        if self.host == nil { finishClose() }
    }

    private func present() {
        guard anchorView?.window != nil else { return }
        if prefersOwnWindow, !windowFailed, showWindow() {
            host = .window
        } else if showPopover() {
            host = .popover
        }
        if host != nil { startWatching() }
    }

    private func finishClose() {
        host = nil
        stopWatching()
        NotificationCenter.default.post(name: .vitalPanelDidClose, object: self)
        onClose?()
    }

    // MARK: - Popover

    private func showPopover() -> Bool {
        guard let anchorView else { return false }
        let size = initialSize()
        controller.preferredContentSize = size
        popover.contentViewController = controller
        popover.contentSize = size
        popover.appearance = appearance
        // A preview must stay up while the person looking at it clicks elsewhere.
        popover.behavior = isInert ? .applicationDefined : .transient
        if !isInert { NSApp.activate(ignoringOtherApps: true) }
        popover.show(relativeTo: anchorView.bounds, of: anchorView, preferredEdge: .minY)
        let popoverWindow = controller.view.window
        if isInert {
            popoverWindow?.ignoresMouseEvents = true
        } else {
            popoverWindow?.makeKey()
        }
        return popover.isShown
    }

    func popoverDidClose(_ notification: Notification) {
        // A close of our own, while moving hosts, has already been accounted for.
        guard host == .popover, !popover.isShown else { return }
        finishClose()
    }

    // MARK: - Window

    private func showWindow() -> Bool {
        #if compiler(>=6.2) && !VITAL_NO_GLASS
        guard #available(macOS 26.0, *), anchorView?.window != nil else { return false }
        let panel = (window as? CrystalPanel) ?? CrystalPanel()
        window = panel
        panel.onCancel = { [weak self] in self?.close() }
        popover.contentViewController = nil
        // The popover is opened at a generous size and shrinks to fit; a window doing that would visibly jump,
        // so it starts at the size the content asks for.
        controller.preferredContentSize = controller.view.fittingSize
        panel.embed(controller.view)
        panel.appearance = appearance
        panel.ignoresMouseEvents = isInert
        layoutWindow()
        sizeObservation = controller.observe(\.preferredContentSize, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.layoutWindow() }
        }
        if isInert {
            panel.orderFrontRegardless()
        } else {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        }
        guard panel.isVisible, panel.frame.width >= 100, panel.frame.height >= 60 else {
            dismantleWindow()
            windowFailed = true
            return false
        }
        return true
        #else
        return false
        #endif
    }

    private func dismantleWindow() {
        sizeObservation = nil
        window?.orderOut(nil)
        #if compiler(>=6.2) && !VITAL_NO_GLASS
        if #available(macOS 26.0, *) {
            (window as? CrystalPanel)?.release(controller.view)
        }
        #endif
    }

    /// Keeps the window under the status item, growing downwards as the content does.
    private func layoutWindow() {
        guard let panel = window, let anchorView, let anchorWindow = anchorView.window,
              let screen = anchorWindow.screen ?? NSScreen.main else { return }
        let anchor = anchorWindow.convertToScreen(anchorView.convert(anchorView.bounds, to: nil))
        var content = controller.preferredContentSize
        if content.width < 1 || content.height < 1 { content = controller.view.fittingSize }
        let frame = Self.windowFrame(anchor: anchor, content: content, visible: screen.visibleFrame)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    /// Where the window goes: centred under the anchor with its top edge just below it, kept inside the visible
    /// part of the screen. Content taller than the screen is cut at the bottom, where the list scrolls.
    nonisolated static func windowFrame(
        anchor: NSRect, content: NSSize, visible: NSRect, gap: CGFloat = 7, margin: CGFloat = 8
    ) -> NSRect {
        let width = min(content.width, max(0, visible.width - margin * 2))
        let top = min(anchor.minY - gap, visible.maxY - margin)
        let bottom = max(top - content.height, visible.minY + margin)
        let x = min(max(anchor.midX - width / 2, visible.minX + margin), visible.maxX - margin - width)
        return NSRect(x: x.rounded(), y: bottom.rounded(), width: width.rounded(), height: max(0, top - bottom).rounded())
    }

    // MARK: - Watching for reasons to close

    private func startWatching() {
        guard !isInert else { return }
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isMouseOverAnchor() else { return }
                self.close()
            }
        }
        // A popover closes itself when the user turns to something else; the window has to be told.
        guard host == .window else { return }
        // Escape closes the window, as it closes a popover. While text is being edited the key belongs to the
        // field; if the field does not want it, it comes back through `cancelOperation`.
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53, let self, self.host == .window, let panel = self.window,
                  event.window === panel, panel.attachedSheet == nil, !(panel.firstResponder is NSText) else {
                return event
            }
            self.close()
            return nil
        }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.close() }
        })
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { [weak self] note in
            let other = note.object as? NSWindow
            Task { @MainActor in
                guard let self, self.host == .window, let panel = self.window, let other, other !== panel,
                      other.sheetParent !== panel, other.parent !== panel else { return }
                // Another window of ours took over, such as an alert or the updater. Sheets on the panel stay.
                self.close()
            }
        })
    }

    private func stopWatching() {
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        outsideClickMonitor = nil
        if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
        escapeMonitor = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }

    /// A click on the status item is the toggle's business, not an outside click.
    private func isMouseOverAnchor() -> Bool {
        guard let anchorView, let anchorWindow = anchorView.window else { return false }
        let rect = anchorWindow.convertToScreen(anchorView.convert(anchorView.bounds, to: nil))
        return rect.insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation)
    }
}

#if compiler(>=6.2) && !VITAL_NO_GLASS
/// The Crystal style's window: clear Liquid Glass with large corners and no arrow.
///
/// It floats above ordinary windows but below alerts, so the alerts the panel raises are never hidden behind it.
@available(macOS 26.0, *)
final class CrystalPanel: NSPanel {
    static let cornerRadius: CGFloat = 24

    var onCancel: (() -> Void)?
    private let glass = NSGlassEffectView()

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 652, height: 400), styleMask: [.borderless],
            backing: .buffered, defer: true
        )
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        hidesOnDeactivate = false
        isMovable = false
        animationBehavior = .none
        collectionBehavior = [.moveToActiveSpace, .transient, .ignoresCycle, .fullScreenAuxiliary]
        glass.style = .clear
        glass.cornerRadius = Self.cornerRadius
        contentView = glass
    }

    // A borderless window refuses the keyboard unless told otherwise, and search needs it.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Escape, when nothing inside the panel wanted it.
    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }

    func embed(_ view: NSView) {
        view.removeFromSuperview()
        view.wantsLayer = true
        view.layer?.cornerRadius = Self.cornerRadius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        view.autoresizingMask = [.width, .height]
        glass.contentView = view
        invalidateShadow()
    }

    /// Hands the view back the way it came, so the popover gets it with square corners.
    func release(_ view: NSView) {
        if glass.contentView === view { glass.contentView = nil }
        view.layer?.cornerRadius = 0
        view.layer?.masksToBounds = false
    }
}
#endif
