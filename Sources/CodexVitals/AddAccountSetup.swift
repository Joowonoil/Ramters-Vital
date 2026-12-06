import Foundation

/// What the Add Account control beside a provider's tracking switch offers.
enum AddAccountState: Equatable {
    /// The provider can be added now.
    case ready
    /// This provider's account is being added.
    case adding
    /// Another account is being added, reconnected, switched, or removed.
    case busy
    /// Tracking is off: an account added now would not be shown.
    case trackingOff
    /// The command-line tool this provider signs in through is not installed.
    case needsInstall(URL)

    static func resolve(
        provider: AccountProvider,
        isTracked: Bool,
        hasPendingAction: Bool,
        addingProvider: AccountProvider?,
        toolInstalled: Bool
    ) -> AddAccountState {
        if hasPendingAction && addingProvider == provider { return .adding }
        if !toolInstalled, let url = ProviderSignInTool.installURL(for: provider) { return .needsInstall(url) }
        if !isTracked { return .trackingOff }
        if hasPendingAction { return .busy }
        return .ready
    }
}

/// The command-line tool each provider signs in through. GPT signs in inside the app and needs none.
enum ProviderSignInTool {
    static func installURL(for provider: AccountProvider) -> URL? {
        switch provider {
        case .codex: return nil
        case .claude: return URL(string: "https://code.claude.com/docs/en/setup")
        case .gemini: return URL(string: "https://antigravity.google/docs/getting-started/?tab=cli")
        }
    }

    static func name(for provider: AccountProvider) -> String? {
        switch provider {
        case .codex: return nil
        case .claude: return "Claude Code"
        case .gemini: return "agy"
        }
    }

    /// Looks for the tool's file only; nothing is run.
    static func isInstalled(for provider: AccountProvider) -> Bool {
        switch provider {
        case .codex: return true
        case .claude: return ClaudeAccountService.resolveClaudeExecutable() != nil
        case .gemini: return GeminiCLIUsageClient.resolveExecutable() != nil
        }
    }
}
