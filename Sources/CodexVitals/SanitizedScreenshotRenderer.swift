#if DEBUG
import AppKit
import SwiftUI
import UserNotifications

@MainActor
enum SanitizedScreenshotRenderer {
    static func render() throws {
        let repository = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let output = ProcessInfo.processInfo.environment["CODEX_VITALS_SCREENSHOT_PATH"]
            .map { URL(fileURLWithPath: $0) } ?? repository.appendingPathComponent("docs/screenshot.png")
        guard let icon = NSImage(
            contentsOf: repository.appendingPathComponent("Support/AppIcon-1024.png")
        ) else {
            throw CocoaError(.fileReadNoSuchFile)
        }

        let viewModel = UsageViewModel(resetNotificationService: ScreenshotNotificationService())
        configure(viewModel)
        let extraRows = viewModel.accounts.filter(\.isGeminiAccount)
            .reduce(0) { $0 + max(0, $1.supplementaryQuotaRowCount - 1) }
        let size = NSSize(width: 652, height: 435 + CGFloat(extraRows) * (CompactRowLayout.metricLineHeight + CompactRowLayout.metricLineSpacing))
        let rootView = SanitizedProductScreenshot(viewModel: viewModel, icon: icon, height: size.height)
            .overlay {
                if ProcessInfo.processInfo.environment["CODEX_VITALS_SCREENSHOT_LOGO"] == "1" {
                    BrandPreviewView(artwork: icon) {}
                }
            }
            .environment(\.colorScheme, .light)
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: size)

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSAppearance(named: .aqua)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = hostingView
        window.orderFrontRegardless()
        hostingView.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.25))

        let scale = 2
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width) * scale,
            pixelsHigh: Int(size.height) * scale,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw CocoaError(.fileWriteUnknown)
        }
        bitmap.size = size
        hostingView.cacheDisplay(in: hostingView.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: output, options: .atomic)
        window.close()
    }

    private static func configure(_ viewModel: UsageViewModel) {
        let codexKeys = ["codex-primary", "codex-research", "codex-team"]
        let geminiCase = ProcessInfo.processInfo.environment["CODEX_VITALS_SCREENSHOT_GEMINI_CASE"] ?? "pro"
        viewModel.accounts = [
            account(
                id: "alex@example.com|sample-1",
                profileKey: codexKeys[0],
                email: "alex@example.com",
                alias: "Personal",
                workspace: "Personal",
                plan: "pro",
                fiveHour: 78,
                weekly: 64,
                fiveHourReset: 9_800,
                weeklyReset: 345_600,
                provider: .codex,
                planDaysRemaining: 5
            ),
            account(
                id: "research01@example.com|sample-2",
                profileKey: codexKeys[1],
                email: "research01@example.com",
                alias: "Research One",
                workspace: "Lab",
                plan: "pro_lite",
                fiveHour: 100,
                weekly: 92,
                fiveHourReset: 14_400,
                weeklyReset: 432_000,
                provider: .codex,
                planDaysRemaining: 23,
                singleWindowSeconds: 30 * 24 * 60 * 60
            ),
            account(
                id: "team@example.com|sample-3",
                profileKey: codexKeys[2],
                email: "team@example.com",
                alias: "Shared Workspace",
                workspace: "Business",
                plan: "team",
                fiveHour: 48,
                weekly: 86,
                fiveHourReset: 7_200,
                weeklyReset: 518_400,
                provider: .codex,
                planDaysRemaining: 1
            ),
            account(
                id: "claude-native:sample-1",
                profileKey: nil,
                email: "claude@example.com",
                alias: "Claude Main",
                workspace: "Claude",
                plan: "Max 5x",
                fiveHour: 81,
                weekly: 73,
                fiveHourReset: 12_600,
                weeklyReset: 302_400,
                provider: .claude,
                providerProfileID: "claude-sample-1",
                providerIsActive: true,
                fable: 60
            ),
            account(
                id: "claude-native:sample-2",
                profileKey: nil,
                email: "paper@example.com",
                alias: "Paper Agent",
                workspace: "Research",
                plan: "Pro",
                fiveHour: 100,
                weekly: 98,
                fiveHourReset: 16_200,
                weeklyReset: 475_200,
                provider: .claude,
                providerProfileID: "claude-sample-2"
            ),
            account(
                id: "gemini:agy-current",
                profileKey: nil,
                email: "gemini@example.com",
                alias: "Gemini Main",
                workspace: "Gemini",
                plan: geminiCase == "pro" ? "Pro" : "Ultra",
                fiveHour: 83,
                weekly: 67,
                fiveHourReset: 9_600,
                weeklyReset: 302_400,
                provider: .gemini,
                providerProfileID: "gemini-sample-1",
                providerIsActive: true,
                argon: 42
            ),
        ]
        if let index = viewModel.accounts.firstIndex(where: \.isGeminiAccount) {
            viewModel.accounts[index].geminiQuotaDescription = "Models within this group: Gemini 4 Hydrogen, Gemini 3.8 Flash"
            let sharedArgon = ModelQuotaDetail(id: "argon", label: "Argon", sharesMainQuota: true)
            switch geminiCase {
            case "carbon-separate":
                viewModel.accounts[index].geminiQuotaDetails = [sharedArgon, ModelQuotaDetail(
                    id: "carbon", label: "Carbon", windows: [
                        QuotaWindow(limitSeconds: QuotaWindow.fiveHourSeconds, remainingPercent: 79, resetAfterSeconds: 9_600),
                        QuotaWindow(limitSeconds: QuotaWindow.weeklySeconds, remainingPercent: 54, resetAfterSeconds: 302_400),
                    ]
                )]
            case "carbon-shared":
                viewModel.accounts[index].geminiQuotaDetails = [sharedArgon,
                    ModelQuotaDetail(id: "carbon", label: "Carbon", sharesMainQuota: true),
                ]
                viewModel.accounts[index].geminiQuotaDescription = "Models within this group: Gemini 4 Neon, Gemini 4 Carbon, Gemini 4 Argon, Gemini 4 Hydrogen, Orchestrator (Neon), Orchestrator (Carbon), Orchestrator (Argon), Gemini 3.8 Flash"
            case "carbon-unknown":
                viewModel.accounts[index].geminiQuotaDetails = [sharedArgon,
                    ModelQuotaDetail(id: "carbon", label: "Carbon"),
                ]
            default: break
            }
        }
        viewModel.codexLoginStatus = CodexLoginStatus(
            accountIDs: [],
            sourceProfileKeys: Set(codexKeys),
            emailsWithoutAccountID: []
        )
        viewModel.isCodexInstalled = true
        viewModel.activeCodexProfileKey = codexKeys[0]
        viewModel.searchText = ""
        viewModel.groupByWorkspace = false
    }

    private static func account(
        id: String,
        profileKey: String?,
        email: String,
        alias: String,
        workspace: String,
        plan: String,
        fiveHour: Double,
        weekly: Double,
        fiveHourReset: TimeInterval,
        weeklyReset: TimeInterval,
        provider: AccountProvider,
        providerProfileID: String? = nil,
        providerIsActive: Bool = false,
        fable: Double? = nil,
        argon: Double? = nil,
        planDaysRemaining: Int? = nil,
        singleWindowSeconds: Double? = nil
    ) -> Account {
        let windows: [QuotaWindow]
        if let singleWindowSeconds {
            windows = [
                QuotaWindow(
                    limitSeconds: singleWindowSeconds,
                    remainingPercent: weekly,
                    resetAfterSeconds: weeklyReset
                )
            ]
        } else {
            windows = [
                QuotaWindow(
                    limitSeconds: QuotaWindow.fiveHourSeconds,
                    remainingPercent: fiveHour,
                    resetAfterSeconds: fiveHourReset
                ),
                QuotaWindow(
                    limitSeconds: QuotaWindow.weeklySeconds,
                    remainingPercent: weekly,
                    resetAfterSeconds: weeklyReset
                ),
            ]
        }

        return Account(
            id: id,
            profileKey: profileKey,
            email: email,
            alias: alias,
            workspace: workspace,
            plan: plan,
            sessionFree: fiveHour,
            weeklyFree: weekly,
            sessionResetSeconds: fiveHourReset,
            weeklyResetSeconds: weeklyReset,
            quotaWindows: windows,
            fableQuotaWindow: fable.map {
                QuotaWindow(
                    limitSeconds: QuotaWindow.weeklySeconds,
                    remainingPercent: $0,
                    resetAfterSeconds: 388_800
                )
            },
            argonQuotaWindow: argon.map {
                QuotaWindow(
                    limitSeconds: QuotaWindow.weeklySeconds,
                    remainingPercent: $0,
                    resetAfterSeconds: 302_400
                )
            },
            planRenewalDate: planDaysRemaining.flatMap {
                Calendar.current.date(byAdding: .day, value: $0, to: Date())
            },
            hasError: false,
            errorMessage: nil,
            provider: provider,
            providerProfileID: providerProfileID,
            providerIsActive: providerIsActive,
            providerStatus: "ok"
        )
    }
}

private final class ScreenshotNotificationService: UsageResetNotifying {
    func requestAuthorization() async -> Bool { false }
    func authorizationStatus() async -> UNAuthorizationStatus { .denied }
    func deliver(events: [UsageResetEvent]) async {}
}

private struct SanitizedProductScreenshot: View {
    @ObservedObject var viewModel: UsageViewModel
    let icon: NSImage
    let height: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.15)
            ScrollView(.vertical) {
                AccountListView(vm: viewModel)
                    .frame(maxWidth: .infinity)
            }
            .background(Theme.listSurfaceTint)
            .clipShape(RoundedRectangle(cornerRadius: Theme.panelCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.panelCornerRadius, style: .continuous)
                    .stroke(Theme.listBorder, lineWidth: 0.6)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
        }
        .frame(width: 652, height: height)
        .background(Theme.appBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.black.opacity(0.22), lineWidth: 0.8)
        }
        .padding(2)
    }

    private var header: some View {
        HStack(spacing: 8) {
            AppBrandIcon(size: 30, artwork: icon)
            AppBrandTitle()
            Spacer(minLength: 0)
            HStack(spacing: 1) {
                headerIcon("magnifyingglass")
                headerIcon("person.badge.plus", color: Theme.healthyAccent)
                headerIcon("arrow.clockwise")
                Rectangle()
                    .fill(Theme.controlBorder)
                    .frame(width: 0.5, height: 14)
                    .padding(.horizontal, 1)
                headerIcon("gearshape")
            }
            .padding(3)
            .background(.thinMaterial, in: Capsule())
            .background(Theme.toolbarSurface, in: Capsule())
            .clipShape(Capsule())
            .overlay { Capsule().stroke(Theme.toolbarBorder, lineWidth: 0.7) }
            .shadow(color: .white.opacity(0.24), radius: 0.7, y: -0.5)
            .shadow(color: .black.opacity(0.08), radius: 3, y: 1.5)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(height: 48)
    }

    private func headerIcon(_ name: String, color: Color = .secondary) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(color)
            .frame(width: 28, height: 28)
    }
}

extension SanitizedScreenshotRenderer {
    /// Sample accounts for the glass preview. Nothing made here can reach a real account.
    ///
    /// - `list`: the usual accounts plus two low ones, so the warning colours are on screen, with one row unfolded.
    /// - `stress`: grouped by workspace, with an account waiting for its reset and one that needs reconnecting.
    /// - `rows`: the same accounts with nothing unfolded and no hint above them.
    /// - `margins`: rows with one, two and three lines of limits, a plan badge beside an extra limit, and such
    ///   a row unfolded.
    /// - `errors`: `rows` with a failed account and a message at the foot of the panel.
    /// - `overflow`: `stress` in a panel short enough for the list to scroll. `star` and `logo` are `rows`
    ///   under the request for a star and the enlarged icon.
    /// - `search`: a search that found nothing. `loading`: the rows that stand in during the first refresh.
    /// - `settings`: the same accounts; the caller opens Settings.
    /// - `empty`: no accounts at all.
    static func glassPreviewViewModel(scene: String = "list") -> UsageViewModel {
        UsageViewModel.isPreviewOnly = true
        let viewModel = UsageViewModel(resetNotificationService: ScreenshotNotificationService())
        configure(viewModel)
        if scene == "empty" || scene == "search" || scene == "loading" {
            viewModel.accounts = []
            // What the list shows instead of accounts: an invitation, a search that found nothing, or
            // the rows that stand in while the first refresh is on its way.
            if scene == "search" { viewModel.searchText = "nobody" }
            if scene == "loading" { viewModel.isLoading = true }
            return viewModel
        }
        viewModel.accounts.append(account(
            id: "side@example.com|sample-4", profileKey: "codex-side", email: "side@example.com",
            alias: "Side Project", workspace: "Personal", plan: "plus",
            fiveHour: 12, weekly: 41, fiveHourReset: 5_400, weeklyReset: 259_200, provider: .codex
        ))
        viewModel.accounts.append(account(
            id: "claude-native:sample-3", profileKey: nil, email: "thesis@example.com",
            alias: "Thesis", workspace: "Research", plan: "Pro",
            fiveHour: 3, weekly: 18, fiveHourReset: 2_700, weeklyReset: 172_800, provider: .claude,
            providerProfileID: "claude-sample-3"
        ))
        var knownKeys: Set<String> = ["codex-primary", "codex-research", "codex-team", "codex-side"]
        if scene == "stress" || scene == "overflow" {
            viewModel.accounts.append(account(
                id: "spent@example.com|sample-5", profileKey: "codex-spent", email: "spent@example.com",
                alias: "Spent", workspace: "Lab", plan: "plus",
                fiveHour: 0, weekly: 55, fiveHourReset: 3_000, weeklyReset: 200_000, provider: .codex
            ))
            // Not among the known keys, so the row asks to be reconnected.
            viewModel.accounts.append(account(
                id: "lost@example.com|sample-6", profileKey: "codex-lost", email: "lost@example.com",
                alias: "Signed Out", workspace: "Lab", plan: "plus",
                fiveHour: 70, weekly: 70, fiveHourReset: 6_000, weeklyReset: 300_000, provider: .codex
            ))
            knownKeys.insert("codex-spent")
            viewModel.groupByWorkspace = true
        }
        viewModel.codexLoginStatus = CodexLoginStatus(
            accountIDs: [], sourceProfileKeys: knownKeys, emailsWithoutAccountID: []
        )
        let now = Date()
        viewModel.lastRefresh = now
        viewModel.setLastUpdatedForPreview(now.addingTimeInterval(-185))
        var history = UsageHistory()
        if let personal = viewModel.accounts.first(where: { $0.email == "alex@example.com" }) {
            for (index, window) in personal.usageWindows.enumerated() {
                let resetAt = now.addingTimeInterval(window.resetAfterSeconds)
                var samples: [UsageSample] = []
                if window.kind == .fiveHour {
                    for step in 0...8 {
                        samples.append(UsageSample(time: now.addingTimeInterval(-Double(40 - step * 5) * 60), remaining: 100 - Double(step) * 2.75, resetAt: resetAt))
                    }
                } else {
                    for step in 0...36 {
                        samples.append(UsageSample(time: now.addingTimeInterval(-Double(72 - step * 2) * 3600), remaining: 82 - Double(step) * 0.5, resetAt: resetAt))
                    }
                }
                history.replace(samples, accountID: personal.id, windowKey: UsageHistory.windowKey(window, index: index))
            }
            viewModel.expandedAccountID = personal.id
        }
        viewModel.setUsageHistoryForPreview(history)
        if scene == "rows" || scene == "errors" || scene == "overflow" {
            viewModel.expandedAccountID = nil
            viewModel.dismissMenuBarUsageHint()
        }
        if scene == "margins" {
            viewModel.dismissMenuBarUsageHint()
            if let claude = viewModel.accounts.firstIndex(where: { $0.email == "claude@example.com" }) {
                viewModel.accounts[claude] = account(
                    id: "claude-native:sample-1", profileKey: nil, email: "claude@example.com",
                    alias: "Claude Main", workspace: "Claude", plan: "Max 5x",
                    fiveHour: 81, weekly: 73, fiveHourReset: 12_600, weeklyReset: 302_400,
                    provider: .claude, providerProfileID: "claude-sample-1", providerIsActive: true,
                    fable: 60, planDaysRemaining: 5
                )
            }
            if let gemini = viewModel.accounts.firstIndex(where: \.isGeminiAccount) {
                viewModel.accounts[gemini].geminiQuotaDetails = [ModelQuotaDetail(
                    id: "carbon", label: "Carbon", windows: [
                        QuotaWindow(limitSeconds: QuotaWindow.fiveHourSeconds, remainingPercent: 79, resetAfterSeconds: 9_600),
                        QuotaWindow(limitSeconds: QuotaWindow.weeklySeconds, remainingPercent: 54, resetAfterSeconds: 302_400),
                    ]
                )]
            }
            viewModel.expandedAccountID = "claude-native:sample-1"
        }
        if scene == "errors" {
            // The two lines at the foot of the panel: a count of failed accounts and a message.
            viewModel.accounts.append(Account(
                id: "broken@example.com|sample-7", profileKey: "codex-broken", email: "broken@example.com",
                workspace: "Personal", plan: "plus", sessionFree: 0, weeklyFree: 0,
                sessionResetSeconds: 0, weeklyResetSeconds: 0, hasError: true,
                errorMessage: "Sign in again", provider: .codex
            ))
            viewModel.accountActionError = "Could not switch accounts. Codex is still running."
        }
        return viewModel
    }
}
#endif
