import AppKit
import Combine
import SwiftUI

/// Where a Gemini sign-in that needs Google's code stands. Anything but `idle` shows the sign-in window.
enum GeminiSignInPhase: Equatable {
    case idle
    /// agy is waiting for the code Google shows after sign-in.
    case awaitingCode
    /// A code was handed over and agy is checking it.
    case checking
    case connected
    case failed(String)

    var isInProgress: Bool { self == .awaitingCode || self == .checking }
}

/// A small window of its own for the code Google shows after a Gemini sign-in.
///
/// The panel closes as soon as agy opens the browser, so the code cannot be asked for there. This window floats
/// above the browser, is shown without taking focus away from it, and closing it stops the sign-in.
@MainActor
final class GeminiSignInWindowController: NSObject, NSWindowDelegate {
    private let viewModel: UsageViewModel
    private let anchor: () -> (rect: NSRect, screen: NSScreen)?
    private var window: NSPanel?
    private var host: NSHostingController<GeminiSignInView>?
    private var phaseObservation: AnyCancellable?
    private var closeTask: Task<Void, Never>?

    init(viewModel: UsageViewModel, anchor: @escaping () -> (rect: NSRect, screen: NSScreen)?) {
        self.viewModel = viewModel
        self.anchor = anchor
        super.init()
        phaseObservation = viewModel.$geminiSignIn
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] phase in self?.follow(phase) }
    }

    private func follow(_ phase: GeminiSignInPhase) {
        closeTask?.cancel()
        closeTask = nil
        switch phase {
        case .idle:
            window?.orderOut(nil)
        case .connected:
            show()
            closeTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                guard !Task.isCancelled else { return }
                self?.viewModel.dismissGeminiSignIn()
            }
        case .awaitingCode, .checking, .failed:
            show()
        }
    }

    private func show() {
        let panel = window ?? makeWindow()
        window = panel
        let wasVisible = panel.isVisible
        // SwiftUI lays the new phase out on the next pass; the window follows it from the top edge.
        DispatchQueue.main.async { [weak self] in
            // The sign-in may have ended meanwhile; a window shown then could not be closed by the phase.
            guard let self, self.viewModel.geminiSignIn != .idle,
                  let panel = self.window, let host = self.host else { return }
            let content = host.view.fittingSize
            let size = panel.frameRect(forContentRect: NSRect(origin: .zero, size: content)).size
            if wasVisible {
                var frame = panel.frame
                frame.origin.y += frame.height - size.height
                frame.size = size
                panel.setFrame(frame, display: true)
            } else {
                panel.setFrame(self.frame(for: size), display: false)
                // Shown without activating the app: the browser keeps the focus until the field is clicked.
                panel.orderFrontRegardless()
            }
        }
    }

    private func makeWindow() -> NSPanel {
        let host = NSHostingController(rootView: GeminiSignInView(viewModel: viewModel))
        self.host = host
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: GeminiSignInView.width, height: 150),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        panel.title = "Gemini Sign-In"
        panel.contentViewController = host
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        return panel
    }

    /// Under the menu bar icon, as the panel is; centred on the screen when the icon cannot be found.
    private func frame(for size: NSSize) -> NSRect {
        if let anchor = anchor() {
            return PanelPresenter.windowFrame(anchor: anchor.rect, content: size, visible: anchor.screen.visibleFrame)
        }
        let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.maxY - visible.height / 4 - size.height).rounded(),
            width: size.width,
            height: size.height
        )
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Closing stops a sign-in that is still going. The window is hidden, not closed, to be shown again.
        viewModel.dismissGeminiSignIn()
        sender.orderOut(nil)
        return false
    }
}

struct GeminiSignInView: View {
    static let width: CGFloat = 400

    @ObservedObject var viewModel: UsageViewModel
    @State private var code = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                ProviderIconView(provider: .gemini, usesProviderColor: true)
                    .frame(width: 16, height: 16)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
            }
            details
                .padding(.top, 8)
        }
        .padding(16)
        .frame(width: Self.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var title: String {
        switch viewModel.geminiSignIn {
        case .connected: return "Gemini is connected"
        case .failed: return "Gemini sign-in did not finish"
        default: return "Finish signing in to Gemini"
        }
    }

    @ViewBuilder
    private var details: some View {
        switch viewModel.geminiSignIn {
        case .idle, .awaitingCode:
            VStack(alignment: .leading, spacing: 10) {
                note("Sign in with Google in your browser. Google then shows a code: paste it here, or the address of that page.")
                CodeTextField("Code or page address", text: $code, onSubmit: send)
                    .padding(.horizontal, 8)
                    .frame(height: 26)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.16), lineWidth: 0.6)
                    }
                buttons {
                    Button("Cancel") { viewModel.dismissGeminiSignIn() }
                        .keyboardShortcut(.cancelAction)
                    Button("Connect", action: send)
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.brandAccent)
                        .disabled(isEmpty)
                }
            }
        case .checking:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    note("Checking the code…")
                }
                buttons {
                    Button("Cancel") { viewModel.dismissGeminiSignIn() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        case .connected:
            note("Its usage appears in the panel.")
        case let .failed(message):
            VStack(alignment: .leading, spacing: 10) {
                note(message)
                buttons {
                    Button("Close") { viewModel.dismissGeminiSignIn() }
                        .keyboardShortcut(.cancelAction)
                    Button("Try Again") { viewModel.retryGeminiSignIn() }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.brandAccent)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func buttons<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            content()
        }
        .controlSize(.regular)
    }

    private var isEmpty: Bool { code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func send() {
        guard !isEmpty, viewModel.submitGeminiCode(code) else { return }
        code = ""
    }
}
