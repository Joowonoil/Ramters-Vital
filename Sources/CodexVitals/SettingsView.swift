import AppKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: UsageViewModel
    @ObservedObject var appUpdater: AppUpdater
    /// Returns to the account list, where an account being added shows its progress and can be cancelled.
    var showAccounts: () -> Void = {}
    @StateObject private var launchAtLogin = LaunchAtLoginModel()
    @Environment(\.panelStyle) private var style

    /// Tiles keep the margin the header and the list keep; everything else has a wider one.
    private var contentWidth: CGFloat {
        ContentView.preferredWidth - (style == .tiles ? CompactRowLayout.listInset * 2 : 32)
    }

    @SwiftUI.AppStorage(StudioPromo.dismissedKey) private var promoDismissed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: style == .tiles ? PanelStyle.tileGap : 14) {
                appIdentity
                    .modifier(LooseTile(inset: 12, keepsSideMargin: false))

                settingsSection("General") {
                    generalSettings
                }

                settingsSection("Menu Bar Usage") {
                    menuBarUsageSettings
                }

                menuBarUsageNotes

                settingsSection("Usage Tracking") {
                    trackingSettings
                }

                statusMessages

                settingsSection("Updates") {
                    updateSettings
                }

                settingsSection("Support") {
                    aboutSettings
                }

                if !promoDismissed {
                    studioPromo
                }

                quitCard
            }
            .frame(width: contentWidth)
            .padding(.vertical, style == .tiles ? 0 : 14)
        }
        .frame(width: style == .tiles ? contentWidth : nil)
        .modifier(TileScrollClip())
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            launchAtLogin.refresh()
            viewModel.refreshResetNotificationAuthorization()
            appUpdater.refreshSettings()
        }
    }

    // MARK: - More from RamterStudio

    /// The studio's other apps, each with what it does for someone watching coding agents. Closing it is for good.
    private var studioPromo: some View {
        let header = HStack(spacing: 6) {
            Text("More from RamterStudio".uppercased())
                .font(Theme.sectionTitleFont)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Button { promoDismissed = true } label: {
                // As bright as the arrows beside the rows: on glass a fainter mark gets lost.
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Hide these apps")
            .accessibilityLabel("Hide these apps")
        }
        let rows = VStack(spacing: 0) {
            ForEach(Array(StudioPromo.apps.enumerated()), id: \.element.id) { index, app in
                if index > 0 { settingsDivider }
                promoRow(app)
            }
        }
        return Group {
            if style == .tiles {
                // As in `settingsSection`: the title moves into the tile it names.
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.leading, 14).padding(.trailing, 10).padding(.top, 11).padding(.bottom, 2)
                    rows
                }
                .modifier(SettingsGroupChrome())
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    header.padding(.leading, 2)
                    rows.modifier(SettingsGroupChrome())
                }
            }
        }
    }

    private func promoRow(_ app: StudioPromo.App) -> some View {
        Button { open(app.url) } label: {
            HStack(spacing: 11) {
                PromoAppIcon(app: app, size: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(app.reason)
                        .font(Theme.settingsLabelFont)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("\(app.name) · \(app.pitch)")
                        .font(Theme.metadataFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                externalArrow
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Open the \(app.name) page")
        .accessibilityLabel("\(app.name): \(app.reason)")
    }

    private var appIdentity: some View {
        HStack(spacing: 12) {
            AppBrandIcon(size: 80)
                .accessibilityLabel("\(AppInfo.name) app icon")

            VStack(alignment: .leading, spacing: 2) {
                Text(AppInfo.name)
                    .font(.system(size: 17, weight: .semibold))
                Text(AppInfo.versionText)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var generalSettings: some View {
        VStack(spacing: 0) {
            settingsRow {
                HStack {
                    settingsLabel("Menu Bar Symbol", systemImage: "menubar.rectangle")
                    Spacer(minLength: 8)
                    Picker("Menu Bar Symbol", selection: $viewModel.menuBarSymbol) {
                        ForEach(MenuBarSymbol.allCases, id: \.self) { symbol in
                            Image(nsImage: symbol.image)
                                .accessibilityLabel(symbol.title)
                                .help(symbol.title)
                                .tag(symbol)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                    .frame(width: CGFloat(MenuBarSymbol.allCases.count) * 34 + 8)
                }
            }

            settingsDivider

            if PanelStyle.isSelectable {
                settingsRow {
                    HStack {
                        settingsLabel("Panel Style", systemImage: "square.3.layers.3d")
                        Spacer(minLength: 8)
                        Picker("Panel Style", selection: $viewModel.panelStyle) {
                            ForEach(PanelStyle.allCases) { style in
                                Text(style.displayName).tag(style)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .controlSize(.small)
                        .frame(width: 104)
                    }
                    .help(
                        viewModel.effectivePanelStyle == viewModel.panelStyle
                            ? "How the panel is drawn. Every style except Classic is glass."
                            : "Classic is used while Reduce Transparency is on in System Settings."
                    )
                }

                settingsDivider
            }

            settingsRow {
                Toggle(isOn: Binding(
                    get: { launchAtLogin.isEnabled },
                    set: { launchAtLogin.setEnabled($0) }
                )) {
                    settingsLabel("Launch at Login", systemImage: "power.circle")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Theme.brandAccent)
            }

            settingsDivider

            settingsRow {
                Toggle(isOn: $viewModel.groupByWorkspace) {
                    settingsLabel("Group by Workspace", systemImage: "rectangle.3.group")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Theme.brandAccent)
            }

            settingsDivider

            settingsRow {
                HStack(spacing: 10) {
                    settingsLabel("Account Order", systemImage: "arrow.up.arrow.down")
                    Spacer(minLength: 8)
                    Picker("", selection: Binding(
                        get: { viewModel.accountSortMode },
                        set: { viewModel.setAccountSortMode($0) }
                    )) {
                        ForEach(AccountSortMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .frame(width: 96)
                }
            }

            settingsDivider

            settingsRow {
                HStack(spacing: 10) {
                    settingsLabel("Auto Refresh", systemImage: "clock.arrow.circlepath")
                    Spacer(minLength: 8)
                    Picker("", selection: $viewModel.autoRefreshInterval) {
                        ForEach(AutoRefreshInterval.allCases) { interval in
                            Text(interval.displayName).tag(interval)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .frame(width: 96)
                }
            }

            settingsDivider

            settingsRow {
                Toggle(isOn: Binding(
                    get: { viewModel.resetNotificationsEnabled },
                    set: { viewModel.setResetNotificationsEnabled($0) }
                )) {
                    settingsLabel("Reset Notifications", systemImage: "bell.badge")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Theme.brandAccent)
                .disabled(viewModel.isRequestingResetNotificationPermission)
                .help("Notify after an automatic refresh confirms that usage has reset")
            }

            settingsDivider

            settingsRow {
                Toggle(isOn: Binding(
                    get: { viewModel.lowQuotaAlertsEnabled },
                    set: { viewModel.setLowQuotaAlertsEnabled($0) }
                )) {
                    settingsLabel("Low Usage Alerts", systemImage: "exclamationmark.bubble")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Theme.brandAccent)
                .disabled(viewModel.isRequestingResetNotificationPermission)
                .help("Notify when an account signed in on this Mac drops below 20% or 5%. Needs Auto Refresh.")
            }
        }
    }

    private var menuBarUsageSettings: some View {
        VStack(spacing: 0) {
            settingsRow {
                Toggle(isOn: Binding(
                    get: { viewModel.menuBarUsage.isEnabled },
                    set: { viewModel.setMenuBarUsageEnabled($0) }
                )) {
                    settingsLabel("Show Usage in Menu Bar", systemImage: "chart.bar.fill")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Theme.brandAccent)
                .help("Show remaining quota as small bars beside the menu bar symbol")
            }

            if viewModel.menuBarUsage.isEnabled {
                settingsDivider

                settingsRow {
                    HStack(spacing: 10) {
                        settingsLabel("Lines", systemImage: "line.3.horizontal")
                        Spacer(minLength: 8)
                        Picker("Lines", selection: menuBarUsageBinding(\.lineCount)) {
                            ForEach(1...MenuBarUsageSettings.maxLines, id: \.self) { count in
                                Text("\(count)").tag(count)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .controlSize(.small)
                        .frame(width: 110)
                    }
                }

                let markers = viewModel.menuBarUsageLines().lines.map(\.marker)
                ForEach(0..<viewModel.menuBarUsage.lineCount, id: \.self) { index in
                    settingsDivider
                    settingsRow {
                        menuBarUsageLineRow(index, marker: index < markers.count ? markers[index] : .none)
                    }
                }

                if viewModel.menuBarUsage.lineCount > 1 {
                    settingsDivider

                    settingsRow {
                        Toggle(isOn: menuBarUsageBinding(\.showsMarkers)) {
                            settingsLabel("Line Labels", systemImage: "tag")
                        }
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .tint(Theme.brandAccent)
                        .help("Show a provider logo or an account number beside bars that belong to different accounts")
                    }
                }

                settingsDivider

                settingsRow {
                    HStack(spacing: 10) {
                        settingsLabel("Percentage", systemImage: "percent")
                        Spacer(minLength: 8)
                        Picker("Percentage", selection: menuBarUsageBinding(\.percent)) {
                            ForEach(MenuBarUsageSettings.PercentPlacement.allCases, id: \.self) { placement in
                                Text(placement.title).tag(placement)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .controlSize(.small)
                        .frame(width: 190)
                        .help("Show the remaining percentage beside each bar or inside it")
                    }
                }

                settingsDivider

                settingsRow {
                    HStack(spacing: 10) {
                        settingsLabel("Bar Color", systemImage: "paintpalette")
                        Spacer(minLength: 8)
                        Picker("Bar Color", selection: menuBarUsageBinding(\.palette)) {
                            ForEach(MenuBarUsageSettings.Palette.allCases, id: \.self) { palette in
                                Text(palette.title).tag(palette)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .controlSize(.small)
                        .frame(width: 160)
                        .help("Bars under 20% turn orange and under 5% red in either color")
                    }
                }
            }
        }
    }

    private func menuBarUsageLineRow(_ index: Int, marker: MenuBarUsageLine.Marker) -> some View {
        let source = viewModel.menuBarUsage.slots[index].source
        let providers = AccountProvider.allCases.filter {
            viewModel.tracking.enabled.contains($0) || source == .active($0)
        }
        let groups = UsageViewModel.groupByProvider(viewModel.accounts)
        let isMissing: Bool = {
            guard case .account(let id) = source else { return false }
            return !viewModel.accounts.contains { $0.id == id }
        }()
        return HStack(spacing: 8) {
            Label {
                Text("Line \(index + 1)")
                    .font(Theme.settingsLabelFont)
                    .foregroundStyle(.primary)
            } icon: {
                menuBarUsageMarker(marker)
                    .frame(width: 16, height: 16)
            }
            Spacer(minLength: 8)
            Picker("Account", selection: menuBarUsageBinding(\.slots[index].source)) {
                Section("Signed in on this Mac") {
                    ForEach(providers, id: \.self) { provider in
                        Text("Active \(provider.groupName) account")
                            .tag(MenuBarUsageSettings.Source.active(provider))
                    }
                }
                ForEach(groups, id: \.provider) { group in
                    Section(group.provider.groupName) {
                        ForEach(group.accounts) { account in
                            Text(account.displayName).tag(MenuBarUsageSettings.Source.account(account.id))
                        }
                    }
                }
                if isMissing {
                    Text("Unavailable account").tag(source)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
            .frame(width: 210)
            .help("Whose quota this bar shows")
            Picker("Limit", selection: menuBarUsageBinding(\.slots[index].window)) {
                ForEach(MenuBarUsageSettings.Window.allCases, id: \.self) { window in
                    Text(window.title).tag(window)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
            .frame(width: 92)
            .help("Lowest shows whichever limit has less left")
        }
    }

    /// The same mark the menu bar draws beside this line.
    @ViewBuilder
    private func menuBarUsageMarker(_ marker: MenuBarUsageLine.Marker) -> some View {
        switch marker {
        case .none:
            Image(systemName: "minus")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        case .provider(let provider):
            ProviderIconView(provider: provider)
        case .number(let number):
            Text("\(number)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var menuBarUsageNotes: some View {
        if viewModel.menuBarUsage.isEnabled, viewModel.autoRefreshInterval == .off {
            Text("Auto Refresh is off, so the menu bar changes only when you refresh.")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 2)
                .modifier(LooseTile(inset: 10, keepsSideMargin: false, alignment: .leading))
        }
    }

    private func menuBarUsageBinding<Value>(
        _ keyPath: WritableKeyPath<MenuBarUsageSettings, Value>
    ) -> Binding<Value> {
        Binding(
            get: { viewModel.menuBarUsage[keyPath: keyPath] },
            set: { viewModel.menuBarUsage[keyPath: keyPath] = $0 }
        )
    }

    private var trackingSettings: some View {
        VStack(spacing: 0) {
            ForEach(AccountProvider.allCases, id: \.self) { provider in
                if provider != .codex { settingsDivider }
                settingsRow {
                    HStack(spacing: 10) {
                        // The switch stays beside the name, where every other switch in Settings is.
                        Toggle(isOn: Binding(
                            get: { viewModel.tracking.enabled.contains(provider) },
                            set: { viewModel.setTracking($0, for: provider) }
                        )) {
                            Label {
                                HStack(spacing: 6) {
                                    Text(provider.groupName)
                                    if provider == .gemini {
                                        Text("Experimental")
                                            .font(Theme.metadataFont)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            } icon: {
                                ProviderIconView(provider: provider, usesProviderColor: true)
                            }
                        }
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .tint(Theme.brandAccent)
                        .help("Track usage for \(provider.groupName) without changing its saved accounts.")
                        Spacer(minLength: 8)
                        addAccountControl(for: provider)
                    }
                }
            }
        }
        .onAppear { viewModel.refreshSignInTools() }
    }

    /// Adds an account from Settings, or points to the tool the provider signs in through when it is missing.
    @ViewBuilder
    private func addAccountControl(for provider: AccountProvider) -> some View {
        let state = viewModel.addAccountState(for: provider)
        switch state {
        case .adding:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("Adding…")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        case let .needsInstall(url):
            let tool = ProviderSignInTool.name(for: provider) ?? provider.groupName
            Button { open(url) } label: {
                HStack(spacing: 4) {
                    Text("Install \(tool)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    externalArrow
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("\(provider.groupName) accounts sign in through \(tool). Opens its install guide.")
        case .ready, .busy, .trackingOff:
            SettingsAddAccountButton(isEnabled: state == .ready) {
                if viewModel.startAddingAccount(provider) { showAccounts() }
            }
            .help(state == .trackingOff
                ? "Turn on \(provider.groupName) to add an account."
                : "Add a \(provider.groupName) account")
        }
    }

    @ViewBuilder
    private var statusMessages: some View {
        if launchStatusMessage != nil || viewModel.resetNotificationStatusMessage != nil || viewModel.geminiStatusMessage != nil {
            VStack(alignment: .leading, spacing: 4) {
                if let launchStatusMessage {
                    Text(launchStatusMessage)
                }
                if let resetNotificationStatusMessage = viewModel.resetNotificationStatusMessage {
                    Text(resetNotificationStatusMessage)
                }
                if let geminiStatusMessage = viewModel.geminiStatusMessage {
                    Text(geminiStatusMessage)
                }
            }
            .font(.system(size: 10.5, weight: .medium))
            .foregroundColor(Theme.warningText(onBareGlass: style.isBareGlass))
            .lineLimit(2)
            .padding(.horizontal, 2)
            .modifier(LooseTile(inset: 10, keepsSideMargin: false, alignment: .leading))
        }
    }

    private var updateSettings: some View {
        VStack(spacing: 0) {
            settingsRow {
                Toggle(isOn: Binding(
                    get: { appUpdater.automaticallyChecksForUpdates },
                    set: { appUpdater.setAutomaticallyChecksForUpdates($0) }
                )) {
                    settingsLabel("Check Automatically", systemImage: "clock.badge.checkmark")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Theme.brandAccent)
            }

            settingsDivider

            settingsRow {
                Toggle(isOn: Binding(
                    get: { appUpdater.automaticallyInstallsUpdates },
                    set: { appUpdater.setAutomaticallyInstallsUpdates($0) }
                )) {
                    settingsLabel("Install Automatically", systemImage: "arrow.down.app")
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(Theme.brandAccent)
                .disabled(!appUpdater.automaticallyChecksForUpdates)
            }

            settingsDivider

            Button {
                appUpdater.checkForUpdates()
            } label: {
                externalRow("Check for Updates", systemImage: "arrow.clockwise.circle") {
                    Text(AppInfo.versionText)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
            .buttonStyle(.plain)
            .disabled(!appUpdater.canCheckForUpdates)
            .help("Check for a new \(AppInfo.name) version")
        }
    }

    private var aboutSettings: some View {
        VStack(spacing: 0) {
            Button {
                open(AppInfo.studioURL)
            } label: {
                HStack(spacing: 10) {
                    Text("Made by")
                        .font(Theme.metadataFont)
                        .foregroundStyle(.secondary)
                        .frame(width: 52, alignment: .leading)

                    RamterStudioLogoView()
                        .frame(width: 150, height: 24, alignment: .leading)

                    Spacer(minLength: 8)
                    externalArrow
                }
                .padding(.horizontal, 14)
                .frame(height: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Open RamterStudio website")

            settingsDivider

            Button {
                open(AppInfo.homepageURL)
            } label: {
                externalRow("Homepage", systemImage: "safari.fill") { externalArrow }
            }
            .buttonStyle(.plain)
            .help("Open \(AppInfo.name) homepage")

            settingsDivider

            Button {
                open(AppInfo.repositoryURL)
            } label: {
                externalRow("Star on GitHub", systemImage: "star") { externalArrow }
            }
            .buttonStyle(.plain)
            .help("Open \(AppInfo.name) on GitHub and leave a star")

            settingsDivider

            Button {
                open(AppInfo.sponsorURL)
            } label: {
                externalRow("Sponsor on GitHub", systemImage: "heart") { externalArrow }
            }
            .buttonStyle(.plain)
            .help("Support the developer of \(AppInfo.name) through GitHub Sponsors")

            settingsDivider

            Button {
                open(AppInfo.feedbackURL)
            } label: {
                externalRow("Feedback", systemImage: "envelope.fill") { externalArrow }
            }
            .buttonStyle(.plain)
            .help("Send feedback to RamterStudio")
        }
    }

    private var quitCard: some View {
        VStack(spacing: 0) {
            Button {
                NSApp.terminate(nil)
            } label: {
                HStack(spacing: 10) {
                    Label("Quit \(AppInfo.name)", systemImage: "power")
                        .font(Theme.settingsLabelFont)
                        .foregroundStyle(Theme.dangerText(onBareGlass: style.isBareGlass))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .frame(height: 42)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Quit \(AppInfo.name)")
        }
        .modifier(SettingsGroupChrome())
    }

    private var launchStatusMessage: String? {
        if let errorMessage = launchAtLogin.errorMessage {
            return errorMessage
        }
        return launchAtLogin.statusNotice
    }

    private func open(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    @ViewBuilder
    private func settingsSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        if style == .tiles {
            // Nothing lies behind the panel, so the title moves into the tile it names.
            VStack(alignment: .leading, spacing: 0) {
                Text(title.uppercased())
                    .font(Theme.sectionTitleFont)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 14)
                    .padding(.top, 11)
                    .padding(.bottom, 2)

                VStack(spacing: 0) {
                    content()
                }
            }
            .modifier(SettingsGroupChrome())
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(title.uppercased())
                    .font(Theme.sectionTitleFont)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 2)

                VStack(spacing: 0) {
                    content()
                }
                .modifier(SettingsGroupChrome())
            }
        }
    }

    private func settingsRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack {
            content()
                .font(Theme.settingsLabelFont)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .contentShape(Rectangle())
    }

    private var settingsDivider: some View {
        Divider()
            .opacity(0.14)
            .padding(.leading, 42)
    }

    private func settingsLabel(_ title: String, systemImage: String) -> some View {
        Label {
            Text(title)
                .font(Theme.settingsLabelFont)
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 16)
        }
    }

    private func externalRow<Trailing: View>(
        _ title: String,
        systemImage: String,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 10) {
            settingsLabel(title, systemImage: systemImage)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .contentShape(Rectangle())
    }

    private var externalArrow: some View {
        Image(systemName: "arrow.up.right")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.secondary)
    }
}

/// The Add Account button of a tracking row: a quiet button, as Settings asks for nothing until it is pressed.
/// Classic uses the system's; on glass the system's buttons wash out, so the capsule is drawn here with the
/// label colour every Settings row uses.
private struct SettingsAddAccountButton: View {
    let isEnabled: Bool
    let action: () -> Void
    @Environment(\.panelStyle) private var style

    var body: some View {
        if style == .classic {
            Button("Add Account", action: action)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!isEnabled)
        } else {
            Button(action: action) {
                Text("Add Account")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 11)
                    .frame(height: 22)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                    .overlay { Capsule().strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.6) }
                    .opacity(isEnabled ? 1 : 0.45)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!isEnabled)
        }
    }
}

private struct RamterStudioLogoView: View {
    private static let logo: NSImage? = {
        guard let url = Bundle.main.url(forResource: "RamterStudioLogo", withExtension: "png") else {
            return nil
        }
        let image = NSImage(contentsOf: url)
        image?.isTemplate = true
        return image
    }()

    var body: some View {
        Group {
            if let logo = Self.logo {
                Image(nsImage: logo)
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .foregroundStyle(.primary)
            } else {
                Text("RamterStudio")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
            }
        }
    }
}

@MainActor
final class LaunchAtLoginModel: ObservableObject {
    @Published var isEnabled = false
    @Published private(set) var statusNotice: String?
    @Published var errorMessage: String?

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled
        statusNotice = status.noticeText
    }

    func setEnabled(_ enabled: Bool) {
        errorMessage = nil
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }
}

private extension SMAppService.Status {
    var noticeText: String? {
        switch self {
        case .enabled, .notRegistered:
            return nil
        case .requiresApproval:
            return "Launch at Login needs approval in System Settings"
        case .notFound:
            return "Launch at Login is unavailable for this build"
        @unknown default:
            return "Launch at Login status is unknown"
        }
    }
}
