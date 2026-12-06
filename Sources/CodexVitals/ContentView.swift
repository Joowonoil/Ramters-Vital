import AppKit
import Combine
import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: UsageViewModel
    @ObservedObject var appUpdater: AppUpdater
    @ObservedObject var githubStarPrompt: GitHubStarPromptModel
    @State private var isShowingSettings: Bool
    @State private var isShowingLogo: Bool

    init(
        viewModel: UsageViewModel, appUpdater: AppUpdater, githubStarPrompt: GitHubStarPromptModel,
        startInSettings: Bool = false, startShowingLogo: Bool = false
    ) {
        self.viewModel = viewModel
        self.appUpdater = appUpdater
        self.githubStarPrompt = githubStarPrompt
        _isShowingSettings = State(initialValue: startInSettings)
        _isShowingLogo = State(initialValue: startShowingLogo)
    }

    private var hasOverlay: Bool { isShowingLogo || githubStarPrompt.isPresented }

    static let preferredWidth: CGFloat = 652

    #if DEBUG
    /// Lets a preview make the panel short enough for its list to scroll.
    static var heightLimitForPreview: CGFloat?
    #endif

    static func preferredHeight() -> CGFloat {
        let visibleHeight = NSScreen.main?.visibleFrame.height ?? 900
        #if DEBUG
        if let heightLimitForPreview { return heightLimitForPreview }
        #endif
        return min(720, floor(visibleHeight * 0.85))
    }

    static func listMaxHeight() -> CGFloat {
        max(280, preferredHeight() - 84)
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                HeaderView(vm: viewModel, isShowingSettings: $isShowingSettings) {
                    isShowingLogo = true
                }
                .modifier(HeaderTile())
                HeaderRule()

                if isShowingSettings {
                    SettingsView(viewModel: viewModel, appUpdater: appUpdater) {
                        isShowingSettings = false
                    }
                    .frame(maxWidth: .infinity, maxHeight: Self.listMaxHeight())
                } else {
                    if viewModel.isLoading && viewModel.accounts.isEmpty && !viewModel.tracking.enabled.isEmpty {
                        SkeletonView().modifier(LooseTile())
                    } else if !viewModel.hasAnyAccount {
                        if viewModel.geminiAwaitsCode {
                            GeminiCodeEntry(vm: viewModel)
                        }
                        emptyState.modifier(LooseTile())
                    } else {
                        if viewModel.geminiAwaitsCode {
                            GeminiCodeEntry(vm: viewModel)
                        }
                        if viewModel.showsMenuBarUsageHint {
                            MenuBarUsageHint(
                                symbol: viewModel.menuBarSymbol,
                                turnOn: { viewModel.setMenuBarUsageEnabled(true) },
                                dismiss: { viewModel.dismissMenuBarUsageHint() }
                            )
                        }
                        // Classic frames the list, so its margin is outside the frame. On glass the margin moves
                        // inside the scrolling area: the lamp of the account in use stands in it, and a
                        // list that stopped short of the panel's edge would cut the lamp and its glow off.
                        // Tiles keep the margin outside again: there the lamp stands inside its tile, and the
                        // scrolling area is cut to a tile's shape.
                        let style = viewModel.effectivePanelStyle
                        let isFramed = style == .classic || style == .tiles
                        ScrollView(.vertical) {
                            AccountListView(vm: viewModel)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, isFramed ? 0 : CompactRowLayout.listInset)
                        }
                        .modifier(ListContainerChrome())
                        .modifier(TileScrollClip())
                        .padding(.horizontal, isFramed ? CompactRowLayout.listInset : 0)
                        .padding(.vertical, style == .tiles ? 0 : 7)
                        .frame(
                            maxHeight: Self.listMaxHeight()
                                - (viewModel.showsMenuBarUsageHint ? MenuBarUsageHint.height : 0)
                                - (viewModel.geminiAwaitsCode ? GeminiCodeEntry.height : 0)
                        )
                    }
                }

                if viewModel.effectivePanelStyle != .tiles { thinDivider }

                if !isShowingSettings && viewModel.errorsCount > 0 {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(Theme.warningText(onBareGlass: viewModel.effectivePanelStyle.isBareGlass))
                            .font(.system(size: 11))
                        Text("\(viewModel.errorsCount) account(s) with errors")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .modifier(LooseTile(gapAbove: true))
                    if viewModel.effectivePanelStyle != .tiles { thinDivider }
                }

                if let accountActionError = viewModel.accountActionError ?? viewModel.claudeTrackingError {
                    FooterView(message: accountActionError)
                        .modifier(LooseTile(gapAbove: true))
                }
            }
            .disabled(hasOverlay)
            .accessibilityHidden(hasOverlay)

            if githubStarPrompt.isPresented {
                GitHubStarPromptView(model: githubStarPrompt)
                    .modifier(PanelOverlayClip())
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(1)
            } else if isShowingLogo {
                BrandPreviewView { isShowingLogo = false }
                    .modifier(PanelOverlayClip())
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.16), value: githubStarPrompt.isPresented)
        .animation(.easeOut(duration: 0.14), value: isShowingLogo)
        .onReceive(NotificationCenter.default.publisher(for: .vitalPanelDidClose)) { _ in
            isShowingLogo = false
        }
        .frame(width: Self.preferredWidth)
        .background { PanelBackground() }
        .background(
            Group {
                Button("") { isShowingSettings.toggle() }.keyboardShortcut(",", modifiers: .command)
                Button("") { viewModel.toggleGroupByWorkspace() }.keyboardShortcut("g", modifiers: [.command, .shift])
                Button("") { viewModel.refresh(forceMetadataRefresh: true) }.keyboardShortcut("r", modifiers: .command)
                Button("") { NSApp.terminate(nil) }.keyboardShortcut("q", modifiers: .command)
            }.opacity(0).disabled(hasOverlay)
        )
        .environment(\.panelStyle, viewModel.effectivePanelStyle)
    }

    private var thinDivider: some View { Divider().opacity(0.15) }

    @ViewBuilder
    private var emptyState: some View {
        if viewModel.tracking.enabled.isEmpty {
            VStack(spacing: 10) {
                Text("Usage tracking is off")
                Button("Open Settings") { isShowingSettings = true }
                    .controlSize(.small)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else if !viewModel.searchText.isEmpty {
            Text("No account matches '\(viewModel.searchText)'")
                .font(.system(size: 14)).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .padding(.horizontal, 16)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "person.crop.circle.badge.questionmark")
                    .font(.system(size: 32)).foregroundColor(.secondary)
                Text("No accounts found")
                    .font(.system(size: 14)).foregroundColor(.secondary)
                Menu {
                    Button("Add GPT Account", systemImage: "command") {
                        viewModel.addCodexAccount()
                    }
                    Button("Add Gemini Account", systemImage: "sparkle") {
                        viewModel.addGeminiAccount()
                    }
                    Button {
                        viewModel.addClaudeAccount()
                    } label: {
                        Label {
                            Text("Add Claude Account")
                        } icon: {
                            ClaudeIconView(foregroundColor: .primary)
                        }
                    }
                } label: {
                    Label("Add account", systemImage: "person.badge.plus")
                        .font(.system(size: 12, weight: .semibold))
                }
                .controlSize(.small)
                .disabled(viewModel.hasPendingAccountAction)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .padding(.horizontal, 16)
        }
    }
}

private struct GitHubStarPromptView: View {
    @ObservedObject var model: GitHubStarPromptModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.16)
                .background(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "star.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.yellow.opacity(0.9))
                    .frame(width: 42, height: 42)
                    .background(.thinMaterial)
                    .clipShape(Circle())
                    .overlay {
                        Circle()
                            .stroke(Color.primary.opacity(0.12), lineWidth: 0.7)
                    }

                VStack(spacing: 5) {
                    Text("Enjoying \(AppInfo.name)?")
                        .font(.system(size: 16, weight: .semibold))

                    Text("It's free and open source. A GitHub star takes a second and helps the developer a lot.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 8) {
                    Button("No Thanks") {
                        model.complete()
                    }
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)

                    Button {
                        model.complete()
                        NSWorkspace.shared.open(AppInfo.repositoryURL)
                    } label: {
                        Label("Star on GitHub", systemImage: "star")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.regular)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(width: 330)
            .background(Theme.toolbarSurface)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Theme.toolbarBorder, lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Support \(AppInfo.name) on GitHub")
    }
}

// MARK: - Header

struct HeaderView: View {
    @Environment(\.panelStyle) private var style
    @ObservedObject var vm: UsageViewModel
    @Binding var isShowingSettings: Bool
    let showLogo: () -> Void
    @State private var manualRefreshPending = false
    @State private var showsRefreshSuccess = false
    @State private var refreshSuccessTask: Task<Void, Never>?
    @State private var isSearchVisible = false

    var body: some View {
        HStack(spacing: 8) {
            if isShowingSettings {
                settingsTitle
                Spacer(minLength: 0)
            } else if shouldShowSearchField {
                compactSearchField
            } else {
                appBrandLockup
                Spacer(minLength: 0)
                RefreshAgeLabel(
                    lastUpdated: vm.lastUpdated, isLoading: vm.isLoading,
                    refreshInterval: vm.autoRefreshInterval.seconds
                )
            }

            if !isShowingSettings {
                toolbarControls
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(height: 48)
        .background(style == .classic ? Theme.headerSurface : Color.clear)
        .animation(.easeInOut(duration: 0.16), value: shouldShowSearchField)
        .onReceive(vm.$isLoading.dropFirst()) { isLoading in
            handleLoadingChange(isLoading)
        }
    }

    @ViewBuilder
    private var toolbarControls: some View {
        HStack(spacing: 1) {
            HeaderActionButton(
                action: toggleSearch,
                isSelected: shouldShowSearchField,
                helpText: shouldShowSearchField ? "Hide search" : "Search",
                accessibilityText: shouldShowSearchField ? "Hide search" : "Search accounts"
            ) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(shouldShowSearchField ? Theme.brandAccent : .secondary)
            }

            if vm.isAddingAccount {
                HeaderActionButton(
                    action: { vm.cancelRelogin() },
                    isSelected: true,
                    helpText: "Cancel adding account",
                    accessibilityText: "Cancel adding account"
                ) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }
            } else {
                HeaderAccountMenu(vm: vm)
            }

            HeaderActionButton(
                action: requestRefresh,
                isDisabled: vm.isLoading || vm.tracking.enabled.isEmpty,
                helpText: showsRefreshSuccess ? "Updated" : "Refresh",
                accessibilityText: showsRefreshSuccess ? "Usage updated" : "Refresh all accounts"
            ) {
                if vm.isLoading {
                    ProgressView()
                        .controlSize(.mini)
                } else if showsRefreshSuccess {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.healthyAccent)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }

            toolbarDivider

            HeaderActionButton(
                action: { isShowingSettings = true },
                helpText: "Settings",
                accessibilityText: "Settings"
            ) {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.secondary)
            }
        }
        .padding(3)
        .modifier(ToolbarChrome())
    }

    private var settingsTitle: some View {
        HStack(spacing: 8) {
            Button {
                isShowingSettings = false
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Back to accounts")

            Text("Settings")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
    }

    private var toolbarDivider: some View {
        Rectangle()
            .fill(Theme.controlBorder)
            .frame(width: 0.5, height: 14)
            .padding(.horizontal, 1)
    }

    private func toggleSearch() {
        if shouldShowSearchField && vm.searchText.isEmpty {
            isSearchVisible = false
        } else {
            isSearchVisible = true
        }
    }

    private var shouldShowSearchField: Bool {
        isSearchVisible || !vm.searchText.isEmpty
    }

    private var appBrandLockup: some View {
        HStack(spacing: 7) {
            Button(action: showLogo) {
                AppBrandIcon(size: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Enlarge app icon")
            .accessibilityLabel("Enlarge app icon")

            AppBrandTitle()
        }
        .fixedSize()
        .transition(.opacity)
    }

    private var compactSearchField: some View {
        HStack(spacing: 6) {
            SearchTextField("Search", text: $vm.searchText)
                .frame(width: searchFieldWidth)
                .frame(minHeight: 16)

            if !vm.searchText.isEmpty {
                Button {
                    vm.searchText = ""
                    isSearchVisible = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Theme.toolbarSurface)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                .stroke(Theme.controlBorder, lineWidth: 0.6)
        }
        .transition(.opacity.combined(with: .move(edge: .trailing)))
    }

    private var searchFieldWidth: CGFloat {
        170
    }

    private func requestRefresh() {
        guard !vm.isLoading else { return }
        manualRefreshPending = true
        showsRefreshSuccess = false
        refreshSuccessTask?.cancel()
        vm.refresh(forceMetadataRefresh: true)
    }

    private func handleLoadingChange(_ isLoading: Bool) {
        guard !isLoading, manualRefreshPending else { return }
        manualRefreshPending = false
        showsRefreshSuccess = true
        refreshSuccessTask?.cancel()
        refreshSuccessTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            showsRefreshSuccess = false
        }
    }
}

private struct HeaderAccountMenu: View {
    @ObservedObject var vm: UsageViewModel
    @State private var isHovered = false

    var body: some View {
        Menu {
            Button("Add GPT Account", systemImage: "command") {
                vm.addCodexAccount()
            }
            Button("Add Gemini Account", systemImage: "sparkle") {
                vm.addGeminiAccount()
            }
            Button {
                vm.addClaudeAccount()
            } label: {
                Label {
                    Text("Add Claude Account")
                } icon: {
                    ClaudeIconView(foregroundColor: .primary)
                }
            }
        } label: {
            Image(systemName: "person.badge.plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Theme.healthyAccent)
                .frame(width: 28, height: 28)
                .background {
                    RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                        .fill(isHovered ? Theme.controlHoverSurface : .clear)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                        .stroke(isHovered ? Theme.controlBorder : .clear, lineWidth: 0.5)
                }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(vm.hasPendingAccountAction)
        .opacity(vm.hasPendingAccountAction ? 0.55 : 1)
        .scaleEffect(isHovered && !vm.hasPendingAccountAction ? 1.02 : 1)
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .onHover { isHovered = $0 }
        .help("Add account")
        .accessibilityLabel("Add account")
    }
}

private struct HeaderActionButton<Label: View>: View {
    let action: () -> Void
    var isSelected = false
    var isDisabled = false
    let helpText: String
    let accessibilityText: String
    let label: Label
    @State private var isHovered = false

    init(
        action: @escaping () -> Void,
        isSelected: Bool = false,
        isDisabled: Bool = false,
        helpText: String,
        accessibilityText: String,
        @ViewBuilder label: () -> Label
    ) {
        self.action = action
        self.isSelected = isSelected
        self.isDisabled = isDisabled
        self.helpText = helpText
        self.accessibilityText = accessibilityText
        self.label = label()
    }

    var body: some View {
        Button(action: action) {
            label
                .frame(width: 28, height: 28)
                .background {
                    RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                        .fill(controlSurface)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous)
                        .stroke(controlBorder, lineWidth: 0.5)
                }
                .contentShape(RoundedRectangle(cornerRadius: Theme.controlCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.55 : 1)
        .scaleEffect(isSelected ? 1.02 : (isHovered && !isDisabled ? 1.02 : 1))
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .animation(.easeOut(duration: 0.16), value: isSelected)
        .onHover { isHovered = $0 }
        .help(helpText)
        .accessibilityLabel(accessibilityText)
    }

    private var controlSurface: Color {
        if isSelected {
            return Theme.controlSelectedSurface
        }
        return isHovered ? Theme.controlHoverSurface : .clear
    }

    private var controlBorder: Color {
        if isSelected {
            return Theme.controlSelectedBorder
        }
        return isHovered ? Theme.controlBorder : .clear
    }
}

struct AppBrandTitle: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(AppInfo.name)
                .font(Theme.appTitleFont)
                .foregroundStyle(.primary)
            Text("by RamterStudio")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
    }
}

struct AppBrandIcon: View {
    let size: CGFloat
    var artwork: NSImage? = nil
    private static let icon: NSImage? = {
        Bundle.main.url(forResource: "AppIcon", withExtension: "icns")
            .flatMap { NSImage(contentsOf: $0) }
    }()

    var body: some View {
        Group {
            if let icon = artwork ?? Self.icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
            } else {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.healthyAccent)
            }
        }
        .frame(width: size, height: size)
    }
}

struct BrandPreviewView: View {
    var artwork: NSImage? = nil
    let dismiss: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .onTapGesture(perform: dismiss)
                .accessibilityHidden(true)

            VStack(spacing: 14) {
                AppBrandIcon(size: 176, artwork: artwork)
                    .accessibilityLabel("\(AppInfo.name) app icon")
                Text(AppInfo.name)
                    .font(Theme.appTitleFont)
                Button {
                    dismiss()
                    openURL(AppInfo.repositoryURL)
                } label: {
                    Label("GitHub", systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.bordered)
                .help("Open the Ramter's Vital repository")
            }
            .padding(18)
        }
        .frame(minHeight: 292)
        .overlay(alignment: .topTrailing) {
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close icon preview")
            .help("Close")
            .keyboardShortcut(.cancelAction)
            .padding(8)
        }
    }
}

struct SearchTextField: NSViewRepresentable {
    let placeholder: String
    @Binding var text: String

    init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        self._text = text
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> ShortcutTextField {
        let field = ShortcutTextField()
        field.delegate = context.coordinator
        field.placeholderString = placeholder
        field.font = NSFont.systemFont(ofSize: 13)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byTruncatingTail
        field.cell?.usesSingleLineMode = true
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ nsView: ShortcutTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        nsView.placeholderString = placeholder
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        @Binding var text: String

        init(text: Binding<String>) {
            self._text = text
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            text = field.stringValue
        }
    }
}

final class ShortcutTextField: NSTextField {
    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.control),
           event.charactersIgnoringModifiers?.lowercased() == "a" {
            currentEditor()?.selectAll(nil)
            return
        }
        super.keyDown(with: event)
    }
}

/// "Updated 3 min ago" beside the toolbar, so the age of the numbers is never a guess.
struct RefreshAgeLabel: View {
    @Environment(\.panelStyle) private var style
    let lastUpdated: Date?
    let isLoading: Bool
    let refreshInterval: TimeInterval?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            if let text = RefreshAgeFormatter.text(lastUpdated: lastUpdated, isLoading: isLoading, now: timeline.date) {
                let isOld = RefreshAgeFormatter.isOld(
                    lastUpdated: lastUpdated, isLoading: isLoading, now: timeline.date, refreshInterval: refreshInterval
                )
                Text(text)
                    .font(.system(size: 10.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isOld ? Theme.warningText(onBareGlass: style.isBareGlass) : Color.secondary)
                    .lineLimit(1)
                    .padding(.trailing, 4)
                    .help(lastUpdated.map { "Usage last fetched \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "")
            }
        }
    }
}

/// Points at the menu bar bars once, with a picture of what they look like.
struct MenuBarUsageHint: View {
    let symbol: MenuBarSymbol
    let turnOn: () -> Void
    let dismiss: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.panelStyle) private var style

    /// Row plus the gap above it.
    static let height: CGFloat = 45

    private var sample: NSImage {
        MenuBarUsageRenderer.image(
            symbol: symbol.image,
            lines: [MenuBarUsageLine(percent: 62), MenuBarUsageLine(percent: 81)],
            percent: .off, palette: .standard, isDark: colorScheme == .dark
        )
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: sample)
                .renderingMode(.template)
                .foregroundStyle(.primary)
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(
                    style == .classic ? Theme.metricSurface : Color.primary.opacity(0.07),
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .accessibilityHidden(true)

            Text("See remaining usage right in the menu bar.")
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(1)

            Spacer(minLength: 8)

            if style == .classic {
                Button("Turn On", action: turnOn)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(Theme.brandAccent)
            } else {
                // On glass the system's prominent button washes out, so the capsule is drawn here.
                Button(action: turnOn) {
                    Text("Turn On")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .frame(height: 22)
                        .background(Theme.brandAccent, in: Capsule())
                        .overlay { Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.6) }
                }
                .buttonStyle(.plain)
            }

            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help("Dismiss")
            .accessibilityLabel("Dismiss")
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .frame(height: Self.height - 7)
        .modifier(HintChrome())
        .padding(.horizontal, 8)
        // A tile follows the header's gap and leaves one of its own below.
        .padding(.top, style == .tiles ? 0 : 7)
        .padding(.bottom, style == .tiles ? PanelStyle.tileGap : 0)
    }
}

// MARK: - Gemini sign-in

/// Where the code Google shows after a Gemini sign-in goes.
///
/// agy waits for it after opening the sign-in page. The panel usually closes while the browser is in front,
/// so this stays until agy stops waiting: the code is pasted when the panel is opened again.
struct GeminiCodeEntry: View {
    @ObservedObject var vm: UsageViewModel
    @Environment(\.panelStyle) private var style
    @State private var code = ""

    /// Card plus the gap above it.
    static let height: CGFloat = 90

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ProviderIconView(provider: .gemini, usesProviderColor: true)
                    .frame(width: 14, height: 14)
                Text("Finish signing in to Gemini")
                    .font(.system(size: 11.5, weight: .semibold))
                Spacer(minLength: 8)
                Button("Cancel") { vm.cancelRelogin() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .help("Stop signing in to Gemini")
            }
            Text("After you sign in, Google shows a code. Paste it here, or the address of that page.")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.9)
                .padding(.top, 3)
            HStack(spacing: 8) {
                if vm.geminiCodeSent {
                    ProgressView().controlSize(.small)
                    Text("Checking the code…")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                } else {
                    CodeTextField("Code or page address", text: $code, onSubmit: send)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .background(
                            Color.primary.opacity(style == .classic ? 0.05 : 0.08),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.6)
                        }
                    connectButton
                }
            }
            .frame(height: 24)
            .padding(.top, 8)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .modifier(HintChrome())
        .padding(.horizontal, 8)
        // A tile follows the header's gap and leaves one of its own below.
        .padding(.top, style == .tiles ? 0 : 7)
        .padding(.bottom, style == .tiles ? PanelStyle.tileGap : 0)
    }

    private var isEmpty: Bool { code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    @ViewBuilder
    private var connectButton: some View {
        if style == .classic {
            Button("Connect", action: send)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(Theme.brandAccent)
                .disabled(isEmpty)
        } else {
            // On glass the system's prominent button washes out, so the capsule is drawn here.
            Button(action: send) {
                Text("Connect")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .frame(height: 22)
                    .background(Theme.brandAccent.opacity(isEmpty ? 0.45 : 1), in: Capsule())
                    .overlay { Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.6) }
            }
            .buttonStyle(.plain)
            .disabled(isEmpty)
        }
    }

    private func send() {
        guard !isEmpty, vm.submitGeminiCode(code) else { return }
        code = ""
    }
}

/// A one-line field that hands its text over on Return.
struct CodeTextField: NSViewRepresentable {
    let placeholder: String
    @Binding var text: String
    let onSubmit: () -> Void

    init(_ placeholder: String, text: Binding<String>, onSubmit: @escaping () -> Void) {
        self.placeholder = placeholder
        self._text = text
        self.onSubmit = onSubmit
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, onSubmit: onSubmit)
    }

    func makeNSView(context: Context) -> ShortcutTextField {
        let field = ShortcutTextField()
        field.delegate = context.coordinator
        field.placeholderString = placeholder
        field.font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.lineBreakMode = .byTruncatingTail
        field.cell?.usesSingleLineMode = true
        field.cell?.wraps = false
        field.cell?.isScrollable = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ nsView: ShortcutTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        context.coordinator.onSubmit = onSubmit
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        @Binding var text: String
        var onSubmit: () -> Void

        init(text: Binding<String>, onSubmit: @escaping () -> Void) {
            self._text = text
            self.onSubmit = onSubmit
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let field = obj.object as? NSTextField else { return }
            text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard selector == #selector(NSResponder.insertNewline(_:)) else { return false }
            onSubmit()
            return true
        }
    }
}

// MARK: - Footer

struct FooterView: View {
    @Environment(\.panelStyle) private var style
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Text(message)
                .font(.system(size: 11))
                .foregroundColor(Theme.warningText(onBareGlass: style.isBareGlass))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(height: 40)
    }
}

// MARK: - Skeleton

struct SkeletonView: View {
    @State private var pulse = false

    private let rowHeight: CGFloat = 28

    var body: some View {
        VStack(spacing: 8) {
            ForEach(0..<6, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(pulse ? 0.08 : 0.04))
                    .frame(height: rowHeight)
                    .padding(.horizontal, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .onAppear {
            withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}
