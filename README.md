# Ramter's Vital: Codex, Claude, and Gemini usage from the menu bar

**Formerly Codex Vitals.** macOS releases from v1.8.0 onward are published here. Windows releases from v1.1.0 are also published here. Historical releases remain in [Codex-Vitals](https://github.com/Joowonoil/Codex-Vitals).

<p align="center">
  <img src="https://img.shields.io/badge/platform-macOS%2013+-000000?logo=apple" alt="macOS 13+">
  <img src="https://img.shields.io/badge/platform-Windows%2010%2F11-0078D4?logo=windows11" alt="Windows 10/11">
  <img src="https://img.shields.io/badge/swift-5.9-F05138?logo=swift" alt="Swift 5.9">
  <a href="https://github.com/Joowonoil/Ramters-Vital/releases/latest">
    <img src="https://img.shields.io/github/downloads/Joowonoil/Ramters-Vital/total?label=downloads&logo=github" alt="GitHub release downloads">
  </a>
  <img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT">
</p>

<p align="center">
  An unofficial, local-first app for monitoring Codex, Claude, and Gemini usage with explicit manual account switching.
</p>

<p align="center">
  <img src="docs/promo.jpg" alt="Ramter's Vital: Codex, Claude and Gemini usage in the Mac menu bar" width="900">
</p>

<p align="center">
  <a href="https://github.com/Joowonoil/Ramters-Vital/releases/download/v1.12.6/RamtersVital-1.12.6.dmg"><strong>Download for macOS</strong></a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="https://github.com/Joowonoil/Ramters-Vital/releases/download/windows-v1.1.2/CodexVitals-Windows-1.1.2-Setup.exe"><strong>Download for Windows</strong></a>
</p>

<p align="center">
  If Ramter's Vital saves you time, a ⭐ on GitHub helps the developer a lot.
</p>

<p align="center">
  <a href="https://github.com/sponsors/Joowonoil"><img src="docs/sponsor-hamster.svg" alt="Feed the hamster: sponsor the developer on GitHub Sponsors" height="74"></a>
</p>

<p align="center">
  <img src="docs/screenshot.png" alt="Ramter's Vital menu bar usage dashboard with sanitized sample accounts" width="900">
</p>

## Overview

**Ramter's Vital** helps you monitor OpenAI Codex usage, reset windows, account state, and workspaces from the macOS menu bar or Windows system tray. On macOS it also manages Claude Code accounts and provides experimental Gemini support through an installed Antigravity CLI (`agy`). Each provider remains independently signed in and switches independently. Windows also supports optional Claude Code profile tracking and quota reads for the signed-in agy account. Google account switching is handled in agy, not in Vital.

- View best-effort Codex quota and usage across all your accounts
- On macOS, use **Settings → Usage Tracking** to turn GPT (Codex), Claude, and Gemini (experimental) on or off independently. Turning one off hides its rows and skips it during manual and automatic refresh without removing accounts or signing out.
- On macOS, choose a menu bar symbol in Settings: Pixel V (default), Open Gauge, Classic Waveform, or one of three hamster designs.
- On macOS, turn on **Settings → Menu Bar Usage** to see remaining quota as one to three small bars beside the menu bar symbol, without opening the panel.
- On macOS, click an account row to see its usage pace: how fast each limit is going down and whether it will last until its reset.
- On macOS 26 and later, choose how the panel looks in **Settings → Panel Style**: the opaque Classic look or one of seven glass styles.
- On macOS, turn on **Settings → Low Usage Alerts** to be notified when an account signed in on this Mac drops below 20% or 5%.
- Group accounts by workspace/team
- Add local display aliases so personal accounts are easy to identify
- Choose Usage or Manual account order and drag rows into place; the first successful drop automatically enables Manual order
- Instantly see which account is active
- Switch the active account used by Codex CLI and the desktop app with one click
- View Claude 5-hour and 7-day limits, available Fable 5 weekly usage, detected plans, workspace labels, and optional plan renewal dates on macOS
- Reorder, group, reconnect, hide, and explicitly switch saved Claude Code accounts independently of Codex
- Monitor Gemini 5-hour and weekly limits plus model-specific Argon and Carbon details when reported; save and manage Gemini accounts independently on macOS
- Enable Launch at Login from the settings panel
- Tune automatic refresh cadence from the settings panel
- Enable grouped notifications on macOS after automatic refresh confirms that Codex, Claude, Gemini, or a separate Gemini model allowance has reset
- Check for signed app updates and enable automatic installation
- Identify invalid or deactivated accounts

> **Disclaimer:** Ramter's Vital is not affiliated with OpenAI, Anthropic, or Google. It does not change provider limits, share accounts, or automate account cycling. It only helps you view local usage state and manually switch between accounts you control.

> **Experimental Gemini integration:** Google does not officially support this integration. Its [Antigravity FAQ](https://antigravity.google/docs/faq) restricts third-party access, wrapping `agy` in third-party applications, and automated account rotation under consumer plans, and warns that third-party access can lead to suspension or termination. Manual switching and quota-only reads are not a guarantee of policy compliance. Review Google's current terms before enabling Gemini tracking; it can be disabled in Settings.

## Features

- **Codex Quota Dashboard** — Best-effort usage tracking across all linked accounts
- **Workspace Grouping** — Accounts organized by team/workspace
- **Display Aliases** — Local-only account labels for easier scanning while preserving the real email for auth and copy actions
- **Account Health** — Visual indicators for invalid or deactivated accounts
- **One-Click Switching** — Apply a saved account to Codex CLI and the supported desktop app
- **Claude Accounts on macOS** — Add, label, group, reorder, monitor 5-hour, 7-day, and available Fable 5 weekly limits, reconnect, hide, and explicitly switch Claude Code accounts inside Ramter's Vital
- **Claude Plan Context** — Detect available Claude plan metadata and optionally show a locally entered plan renewal date
- **Gemini Accounts on macOS (Experimental)** — Import the active `agy` account, show available Gemini, Argon, and Carbon quota details, save multiple accounts, reconnect, label, reorder, hide, and manually switch between them
- **Passive Auth Mirroring** — Codex-managed token rotations are mirrored back into saved local profiles
- **Local-First** — All data stays on your machine; no cloud sync
- **Secure Token Storage** — Saved Claude and Gemini credentials use the macOS Keychain; sensitive Codex files use owner-only permissions
- **Menu Bar Usage on macOS** — One to three quota bars beside the menu bar symbol, each bound to an account and a limit, with an optional percentage and a standard or rainbow color
- **Panel Styles on macOS 26 and later** — Classic, Sheet, Cards, Lens, Smoke, Crystal, Liquid, and Tiles: the opaque look or seven ways of drawing the panel on glass, switched instantly from Settings
- **Usage Pace on macOS** — Click an account row for a small chart of each limit, its recent rate of use, and whether it will run out before the reset; estimated from readings kept on your Mac
- **Low Usage Alerts on macOS** — An optional notification when an account signed in on this Mac drops below 20% or 5% after an automatic refresh
- **Settings Panel** — Manage Launch at Login, usage refresh, reset notifications, low usage alerts, and application updates inside the menu bar popover, and add a GPT, Claude, or Gemini account beside each provider's tracking switch. At its foot, two other apps from RamterStudio are listed; a click opens their page, and the list can be closed for good
- **Signed Automatic Updates** — Sparkle on macOS and WinSparkle on direct Windows builds verify EdDSA signatures before installation
- **Network-Friendly Refresh** — Automatic usage refresh defaults to 10 minutes, Claude requests use a 15-minute minimum and honor Anthropic backoff, and metadata is cached
- **Usage or Manual Ordering** — Keep the usage-based recommendation order or drag rows into a persistent manual order, independently within each provider

## Check, Switch, and Continue

Ramter's Vital is designed for using several accounts in rotation without losing track of your work:

1. **Check remaining usage** — Compare the quota left on every saved account and find one with capacity.
2. **Press the switch button** — Choose that account directly from the menu bar list.
3. **Use it in the CLI and desktop app** — The selected account becomes active for new Codex CLI runs and for ChatGPT on macOS or Codex Desktop on Windows.
4. **Continue the same conversation** — Session history is stored locally, so `/resume` or `codex resume` can reopen earlier work even after the account changes.

The conversation and workspace context remain available, while new requests use the switched account's limits and permissions. Switching is always manual. Ramter's Vital backs up the local state before applying the selected profile and relaunches the supported desktop app; a running CLI session may close during the handoff.

## Account Ordering

Choose **Usage** in Settings to keep the best account to use now near the top, or choose **Manual** to preserve your own order. Dragging a row automatically switches to Manual.

- **Smart score** — Uses the lowest remaining balance among the quota windows currently reported by OpenAI; the account with the highest bottlenecked balance wins.
- **Reset Soon strip** — In Usage order, accounts with useful balance whose weekly window resets in less than 24 hours appear in a dedicated top section.
- **Manual order** — Drag rows within a provider to persist a provider-specific order. With workspace grouping enabled, rows stay inside their current workspace.
- **Exhausted accounts** — Sorted by who resets first, so you know which one will be usable again soonest.
- **Free reset group** — Free-plan accounts waiting for session reset are grouped separately so daily-use paid/workspace accounts stay easier to scan.

## Menu Bar Usage

<p align="center">
  <img src="docs/menu-bar-usage.png" alt="Examples of Ramter's Vital quota bars in the macOS menu bar: one to three bars, percentages beside or inside the bars, provider logos, account numbers, low-quota colors, and the rainbow color" width="900">
</p>

On macOS, turn on **Settings → Menu Bar Usage** to keep remaining quota visible beside the menu bar symbol. It is off by default.

- **Lines** — Show one, two, or three bars.
- **What each line shows** — Pick the account signed in on this Mac for GPT (Codex), Claude, or Gemini, or any saved account. Then pick its 5-hour limit, its weekly limit, or **Lowest**, whichever of its limits has less left. For an account without a 5-hour limit, such as Claude Ultra, its weekly limit is shown instead.
- **Line labels** — Lines from different providers get a small logo, and different accounts of one provider are numbered. Turn the labels off to show bars only.
- **Percentage** — Hide it, show it beside each bar, or show it inside the bar.
- **Bar color** — Standard follows the menu bar's own color. Rainbow is a moving spectrum; it flows on the display you are working on and stands still on other displays, in Low Power Mode, and with Reduce Motion on. In both colors a bar turns orange under 20% and red under 5%.

A line with no value, such as a signed-out provider or an account that failed to load, shows an empty bar instead of 0%. A bar is dimmed once its reset time has passed, until the next refresh brings a new value. Hover over the menu bar item to read each line in full.

## Panel Styles

<p align="center">
  <img src="docs/panel-styles.png" alt="The eight panel styles of Ramter's Vital shown over the same colorful desktop: Classic, Sheet, Cards and Liquid in light mode, Lens, Smoke, Crystal and Tiles in dark mode" width="900">
</p>

On macOS 26 and later, **Settings → Panel Style** changes how the panel is drawn. The change applies as soon as you pick it. Classic is the default.

- **Classic** — Opaque surfaces. Looks the same whatever is behind the panel.
- **Sheet** — One flat sheet of glass. No boxes; type and hairlines carry the structure.
- **Cards** — Each provider is a raised card on the glass, and the usage pace sits in a recess inside it.
- **Lens** — The sheet stays flat, and the accounts in use, the group labels, and the controls float on it as lenses of Liquid Glass.
- **Smoke** — A tinted pane that keeps every number crisp over any background, with a thread of the brand colors under the header.
- **Crystal** — Clear Liquid Glass in a window of its own, with large corners and no arrow.
- **Liquid** — One sheet of the system's regular Liquid Glass in a window of its own: the material macOS itself uses for menus, which blurs what is behind it strongly and takes on its color.
- **Tiles** — No sheet at all, as in Control Center. The header and each provider are separate tiles of clear Liquid Glass with rounded ends, the desktop shows between them, and the text is white in light mode too. The tiles are about half as bright as Control Center's, so that the text stays readable over a white window, where Control Center's own does not.

Crystal, Liquid, and Tiles use a window of their own; if it cannot be shown, the panel opens in the usual popover. In Liquid and Tiles the brightness of the panel depends on what is behind it. The glass is kept within limits there (Liquid never crosses to the other side of mid-grey, Tiles never get bright), and colored text is drawn darker in light mode and paler in dark mode. Estimated on macOS 27.2 over a white window, a dark one, and a wallpaper, names, email addresses, times, percentages, and tags keep a contrast of about 3 to 1 or more; text that is dimmed on purpose, such as a limit that is used up, is fainter.

In the glass styles, the account signed in on this Mac is lifted on a pane of its own, or on a lens in Lens and Crystal, with a small green lamp lit beside it. The lamp breathes slowly; it holds still with Reduce Motion on and in Low Power Mode. Green is otherwise kept for how much of a limit is left.

The glass styles show what is behind the panel, so they look different over different windows and wallpapers. Classic is used on macOS 13 to 15, and whenever **Reduce Transparency** is turned on in System Settings.

## Requirements

- **macOS:** macOS 13 or newer; ChatGPT installed as `ChatGPT.app`, or the legacy `Codex.app`
- **Windows:** 64-bit Windows 10 or 11; Codex Desktop for desktop-session switching
- A Codex CLI installation and accounts you control
- **Optional Claude support on macOS:** Claude Code installed and available to your user account
- **Optional experimental Gemini support on macOS:** Antigravity CLI (`agy`) installed with a consumer Google account; version 1.5.0 or newer for interactive add and reconnect

## Installation

### macOS

Download the latest `.pkg` from [Releases](../../releases), double-click to run the installer, and Ramter's Vital will be installed to `/Applications`.

To add a Claude account, open Ramter's Vital, choose the account-add button, and select **Add Claude Account**, or choose **Add Account** beside Claude in Settings → Usage Tracking. Claude Code must be installed; when it is not, that row links to its install guide instead. The app starts the official `claude auth login` browser flow, then stores that account's saved credential in its own macOS Keychain service. Switching remains a manual action; Ramter's Vital does not automatically rotate accounts.

For experimental Gemini support, the app imports the currently signed-in consumer `agy` account. **Add Gemini Account** and Reconnect start the installed CLI's `agy acp --login` flow. After you sign in with Google in the browser, Google shows a code: paste it, or the address of that page, into the small Gemini Sign-In window that stays above the browser. Closing that window stops the sign-in. Close running `agy` sessions and Antigravity before adding, reconnecting, or switching Gemini accounts; Ramter's Vital refuses these changes rather than terminating your work. Gemini's tracking toggle is in Settings. An unavailable reset time is shown as `--` rather than being guessed. A second real-account login and switch still need broader field validation; this integration is best effort.

### Windows

**Ramter's Vital for Windows 1.1.2** keeps the previous installation and data paths. Download [`CodexVitals-Windows-1.1.2-Setup.exe`](https://github.com/Joowonoil/Ramters-Vital/releases/download/windows-v1.1.2/CodexVitals-Windows-1.1.2-Setup.exe) from this repository or [ramterstudio.com](https://ramterstudio.com/codex-vitals/). The installer is not Authenticode-signed, so Microsoft Defender SmartScreen may show a warning.

### Build From Source

```bash
git clone https://github.com/Joowonoil/Ramters-Vital.git
cd codex-vitals
swift test
swift build
./build-app.sh
open dist/CodexVitals.app
```

### Building the Installer

To generate a `.pkg` installer from the built app:

```bash
./build-app.sh
./build-pkg.sh
```

The installer will be created at `dist/CodexVitals-<version>.pkg`.

Windows build and installer instructions are in [windows/README.md](windows/README.md).

Sparkle release feeds are generated after a signed and notarized DMG is ready:

```bash
scripts/prepare-sparkle-update.sh <version> dist/CodexVitals-<version>.dmg [release-notes.md]
```

## Data & Privacy

Ramter's Vital is local-first and never syncs tokens or exposes a remote service.

### Local Files

| Path | Purpose |
|------|---------|
| `~/Library/Application Support/CodexVitals/accounts.json` | Account list |
| `~/Library/Application Support/CodexVitals/profiles/<profile>/auth.json` | Profile tokens |
| `~/Library/Application Support/CodexVitals/profiles/<profile>/meta.json` | Profile metadata |
| `~/Library/Application Support/CodexVitals/accounts-snapshot.json` | Usage snapshots |
| `~/Library/Application Support/CodexVitals/usage-history.json` | Usage readings of the last 8 days per account and limit, used only to estimate usage pace; removed with the account |
| `~/Library/Application Support/CodexVitals/team-name-cache.json` | Team name cache |
| `~/Library/Application Support/CodexVitals/backups/<timestamp>-remove-account/` | Backups before removal |
| macOS Keychain: `com.ramterstudio.CodexVitals.Claude` | Saved Claude credentials |
| `~/Library/Application Support/CodexVitals/claude-accounts.json` | Non-secret Claude aliases, ordering, workspace labels, visibility, plan metadata, and optional renewal dates |
| macOS Keychain: `app.codexvitals.menubar.Gemini` | Saved Gemini credentials |
| `~/Library/Application Support/CodexVitals/gemini-accounts.json` | Gemini email identities, aliases, ordering, workspace labels, visibility, plan metadata, and optional renewal dates; no tokens |
| macOS Keychain: service `gemini`, account `antigravity` | Active Antigravity consumer credential; only this provider's credential changes during a manual Gemini switch |
| `~/.claude.json` and Keychain: `Claude Code-credentials` | Active Claude Code account state; Ramter's Vital changes only the active account metadata and credential during a manual switch |
| `%APPDATA%\CodexVitals\` | Windows accounts, snapshots, settings, and local backups |

All sensitive files are written with `0600` permissions. Codex profile removal creates a local backup before deleting profile data. Removing an inactive Claude or Gemini profile deletes its saved app credential and metadata; removing the currently active profile only hides it from Ramter's Vital and leaves its CLI signed in. Re-adding the active account restores it to the list. Local metadata, usage snapshots, and usage history contain email addresses, aliases, and usage information: do not publish those files even though they contain no tokens.

### Network Calls

The app uses your local Codex/OpenAI auth tokens to query:

- `https://chatgpt.com/backend-api/codex/usage`
- `https://chatgpt.com/backend-api/accounts/check/v4-2023-04-27`
- `https://auth.openai.com/oauth/authorize`
- `https://auth.openai.com/oauth/token`
- `https://ramterstudio.com/codex-vitals/appcast.xml` for application update metadata
- `https://ramterstudio.com/codex-vitals/windows-appcast.xml` for direct Windows update metadata
- GitHub Releases for signed application update downloads

For Claude support on macOS, the app uses the official Claude Code CLI for interactive browser login, Anthropic's OAuth usage endpoint for quota reads, and Anthropic's OAuth token endpoint to refresh expiring inactive saved accounts. Manual switching updates Claude Code's local active credential and only the `oauthAccount` field in `~/.claude.json`, then verifies the result or rolls it back.

- `https://api.anthropic.com/api/oauth/usage`
- `https://platform.claude.com/v1/oauth/token`

For experimental Gemini support, the app reads Antigravity's consumer credential from the Keychain, queries Google's quota endpoints directly, and refreshes expiring Google access tokens as needed. OAuth client metadata is resolved locally from the installed `agy` executable rather than bundled as a secret. When the installed `agy` no longer exposes it, as with `agy` 1.5.24, the app lets `agy --print /usage` renew the signed-in account's expired token instead: a quota query with no model turn, run at most once per expired token, with the browser blocked. Interactive login runs only after an explicit Add or Reconnect action, and automatic usage refresh never sends a model prompt.

- `https://daily-cloudcode-pa.googleapis.com/v1internal:loadCodeAssist`
- `https://daily-cloudcode-pa.googleapis.com/v1internal:retrieveUserQuotaSummary`
- `https://oauth2.googleapis.com/token`

These are not official public APIs and may change without notice.

Automatic usage refresh defaults to 10 minutes. Account metadata is cached for 6 hours during automatic refreshes. Manual refresh requests fresh Codex usage and metadata immediately; Claude usage remains limited to once per account every 15 minutes and honors Anthropic `Retry-After` responses while retaining the last successful reading.

Gemini follows the selected refresh cycle, queries at most four saved accounts concurrently, and backs off after failures. Manual refresh can retry a transient failure but cannot bypass Google's server rate limits. Cached data does not trigger a reset notification.

Application update checks are separate from account refreshes. Sparkle and WinSparkle check at most once every 24 hours by default, and automatic checks can be changed in Settings. Microsoft Store builds leave updates to the Store.

### Security

- Bearer tokens are never logged or transmitted to third parties
- OAuth callback server binds only to `localhost:1455` and closes immediately after login
- Claude browser login launches only the fixed official `claude auth login --claudeai` command without a shell
- Claude credentials are never placed in process arguments, metadata files, snapshots, or logs
- Gemini credentials stay in the Keychain; saved metadata, usage snapshots, screenshots, logs, and process arguments do not contain them
- See [SECURITY.md](SECURITY.md) for the full threat model

## FAQ

### Does Ramter's Vital work with OpenAI Codex?

Yes. Ramter's Vital is built for local OpenAI Codex account usage visibility and manual account switching on macOS and Windows.

### Does it track Codex quota and reset windows?

It shows best-effort Codex usage and reset timing from the local app using your existing Codex/OpenAI auth state. The underlying endpoints are not official public APIs and may change.

### Does it switch Codex accounts automatically?

No. Ramter's Vital does not automate account cycling. It only changes the active local Codex account after an explicit manual action.

### Does account switching work in both the CLI and desktop app?

Yes. Check which account still has capacity, press its switch button, and Ramter's Vital applies it to new Codex CLI runs and to ChatGPT on macOS or Codex Desktop on Windows.

### Will switching accounts remove my Codex sessions?

No. Session history remains stored locally, so earlier conversations can be reopened with `/resume` or `codex resume` after switching. The conversation continues, while new requests run under the account that is active when the session is resumed.

### Does it upload tokens or account data?

No. Ramter's Vital is local-first and does not sync tokens, account data, or usage snapshots to a third-party service.

### How does Claude support work?

On macOS, Ramter's Vital imports the currently active Claude Code account, stores saved account credentials in an app-specific Keychain service, and queries best-effort 5-hour and 7-day usage. When Anthropic reports a scoped Fable 5 limit, the app also shows its weekly remaining usage and reset time in a separate detail row. Available account metadata is used to display the Claude plan, while an optional plan renewal date can be entered locally. Accounts can be grouped into named workspaces and reordered. Adding or reconnecting uses Claude Code's official browser login. Switching is explicit and transactional, affects Claude Code only, and preserves unrelated `~/.claude.json` settings. On Windows, Claude uses separate CLI profiles and last-reported 5h/weekly quotas, not Fable quotas. See the [Windows guide](windows/README.md).

### How does Gemini support work?

On macOS, the experimental integration uses the consumer account signed into Antigravity CLI (`agy`). The main Gemini row displays its 5-hour and weekly limits, with a tooltip identifying the models that share them when Google supplies that metadata. Separate model quotas, including Argon and Carbon, receive their own detail rows when reported. Models explicitly listed as sharing the main Gemini allowance display a link icon and `Gemini` instead of duplicating that balance. Hydrogen does not receive a duplicate row when it is included in the main allowance. Unsupported models are hidden, and a missing reported quota value is shown as `--`, not full or unlimited. Antigravity's third-party-model quotas are not shown.

Saved accounts support aliases, workspace labels, renewal dates, ordering, reconnect, and explicit manual switching independently of Codex and Claude. Existing running Antigravity sessions must be closed before authentication changes. Enterprise auth is not supported. Pro quota reads have been verified live; Carbon's separate, shared, and missing-value states are covered by fixture tests and sanitized UI previews, but a live Ultra account has not been verified. This integration is unofficial and subject to the Google policy warning above; Windows reads current agy usage and offers experimental last-reported account snapshots, not in-app Google account switching.

## Contributing

Issues and pull requests are welcome. Please keep changes local-first, avoid token logging, and run the platform-specific tests before opening a PR.

Ramter's Vital is maintainer-led and provided on a best-effort basis. Response times and the inclusion of proposed changes are not guaranteed.

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

[MIT](LICENSE)

The distributed apps include Sparkle or WinSparkle under their bundled license notices. Claude integration attribution is included in [THIRD-PARTY-NOTICES.txt](THIRD-PARTY-NOTICES.txt).
