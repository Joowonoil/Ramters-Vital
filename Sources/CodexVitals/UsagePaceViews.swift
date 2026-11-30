import SwiftUI

/// Unfolds below an account row: for each limit, how it has been going down and where it is heading.
struct AccountPaceDetail: View {
    let account: Account
    @ObservedObject var vm: UsageViewModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            HStack(alignment: .top, spacing: 8) {
                ForEach(Array(account.usageWindows.enumerated()), id: \.offset) { index, window in
                    PaceCard(
                        window: window,
                        pace: vm.usagePace(for: account, window: window, index: index, now: timeline.date),
                        now: timeline.date
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 9)
        }
        .transition(.opacity)
    }
}

private struct PaceCard: View {
    let window: QuotaWindow
    let pace: UsagePace
    let now: Date

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            PaceSparkline(window: window, pace: pace, now: now)
                .frame(width: 92, height: 30)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(window.label)
                        .font(Theme.metadataFont)
                        .foregroundStyle(.secondary)
                    Text(headline)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(headlineColor)
                        .lineLimit(1)
                }
                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.metricSurface, in: RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous)
                .stroke(Theme.metricBorder, lineWidth: 0.5)
        }
    }

    private var headline: String {
        switch pace.outlook {
        case .collecting: return "Measuring pace"
        case .idle: return "No recent use"
        case .lasts: return "Lasts until the reset"
        case .runsOut(let date): return "Runs out around \(PaceText.time(date, now: now))"
        case .usedUp: return "Used up"
        }
    }

    private var headlineColor: Color {
        switch pace.outlook {
        case .collecting, .idle, .usedUp: return .secondary
        case .lasts: return Theme.healthyText
        case .runsOut: return Theme.warningText
        }
    }

    private var detail: String {
        let reset = pace.resetAt.map { "resets \(PaceText.time($0, now: now))" }
        switch pace.outlook {
        case .collecting:
            return "Estimate after a few refreshes"
        case .idle, .usedUp:
            return reset.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? "Reset time unavailable"
        case .lasts, .runsOut:
            let rate = pace.percentPerHour.map { PaceText.rate($0) }
            return [rate, reset].compactMap { $0 }.joined(separator: " · ")
        }
    }
}

enum PaceText {
    static func time(_ date: Date, now: Date) -> String {
        ResetFormatter.compact(seconds: max(1, date.timeIntervalSince(now)))
    }

    static func rate(_ percentPerHour: Double) -> String {
        percentPerHour >= 1
            ? String(format: "%.0f%% per hour", percentPerHour)
            : String(format: "%.0f%% per day", percentPerHour * 24)
    }
}

/// Remaining quota over the current window: the readings so far, then a dashed line to where the pace leads.
private struct PaceSparkline: View {
    let window: QuotaWindow
    let pace: UsagePace
    let now: Date

    var body: some View {
        Canvas { context, size in
            let end = pace.resetAt ?? now.addingTimeInterval(UsagePaceEstimator.lookback(limitSeconds: window.limitSeconds))
            let start = min(
                pace.resetAt?.addingTimeInterval(-window.limitSeconds) ?? now,
                pace.samples.first?.time ?? now
            )
            let span = max(1, end.timeIntervalSince(start))
            func point(_ date: Date, _ remaining: Double) -> CGPoint {
                CGPoint(
                    x: size.width * CGFloat(min(1, max(0, date.timeIntervalSince(start) / span))),
                    y: 2 + (size.height - 4) * CGFloat(1 - min(100, max(0, remaining)) / 100)
                )
            }

            // Floor and the reset at the right edge.
            var floor = Path()
            floor.move(to: CGPoint(x: 0, y: size.height - 1))
            floor.addLine(to: CGPoint(x: size.width, y: size.height - 1))
            context.stroke(floor, with: .color(.secondary.opacity(0.28)), lineWidth: 1)

            let readings = pace.samples.map { point($0.time, $0.remaining) }
            let current = point(now, window.remainingPercent)
            let tint = Theme.barColor(for: window.remainingPercent)

            if readings.count > 1 {
                var line = Path()
                line.addLines(readings)
                context.stroke(line, with: .color(tint), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            }

            // Where the pace leads: down to empty, or to whatever is left at the reset.
            if let perHour = pace.percentPerHour, perHour > 0, let last = pace.samples.last {
                let target: CGPoint
                if case .runsOut(let emptyAt) = pace.outlook {
                    target = point(emptyAt, 0)
                } else {
                    let left = last.remaining - perHour * end.timeIntervalSince(last.time) / 3_600
                    target = point(end, left)
                }
                var projection = Path()
                projection.move(to: readings.last ?? current)
                projection.addLine(to: target)
                context.stroke(
                    projection, with: .color(tint.opacity(0.75)),
                    style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [2.5, 3])
                )
            }

            let dot = CGRect(x: (readings.last ?? current).x - 2.5, y: (readings.last ?? current).y - 2.5, width: 5, height: 5)
            context.fill(Path(ellipseIn: dot), with: .color(tint))
        }
    }
}
