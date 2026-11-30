import AppKit

/// Draws the status item image: the symbol, then one to three quota bars.
enum MenuBarUsageRenderer {
    static let height: CGFloat = 22
    static let warningPercent = 20.0
    static let dangerPercent = 5.0
    /// Seconds for the rainbow to travel one full hue cycle.
    static let rainbowCycleSeconds = 3.0

    private static let warningColor = NSColor(srgbRed: 1.0, green: 0.62, blue: 0.04, alpha: 1)
    private static let dangerColor = NSColor(srgbRed: 1.0, green: 0.27, blue: 0.23, alpha: 1)
    private static let symbolGap: CGFloat = 5
    private static let markerGap: CGFloat = 2.5
    private static let percentGap: CGFloat = 3.5
    /// Points covered by one full hue cycle, a little wider than a bar.
    private static let rainbowSpan: CGFloat = 44

    /// What the status item needs to let the rainbow flow as a layer animation instead of redrawing the image.
    struct RainbowMotion {
        /// Same size as the status image, so the two line up when centred on each other.
        var size: NSSize
        /// Opaque where a bar is filled with the rainbow, with any digits inside the bar left out.
        var mask: CGImage
        /// The spectrum, one cycle wider than the image; it starts one cycle to the left of the image.
        var strip: CGImage
        /// Points to move the strip to the right for one cycle.
        var span: CGFloat
        var scale: CGFloat
    }

    private struct Metrics {
        var rowPitch: CGFloat
        var barHeight: CGFloat
        var barWidth: CGFloat
        var markerSize: CGFloat
        var fontSize: CGFloat

        init(lineCount: Int, percent: MenuBarUsageSettings.PercentPlacement) {
            switch (lineCount, percent) {
            case (1, .inside): self.init(rowPitch: 0, barHeight: 13, barWidth: 34, markerSize: 0, fontSize: 9.5)
            case (1, .beside): self.init(rowPitch: 0, barHeight: 6, barWidth: 26, markerSize: 0, fontSize: 12.5)
            case (1, .off): self.init(rowPitch: 0, barHeight: 6, barWidth: 26, markerSize: 0, fontSize: 0)
            case (2, .inside): self.init(rowPitch: 10.5, barHeight: 9, barWidth: 30, markerSize: 8, fontSize: 7)
            case (2, .beside): self.init(rowPitch: 10, barHeight: 5, barWidth: 26, markerSize: 8, fontSize: 8.5)
            case (2, .off): self.init(rowPitch: 8, barHeight: 5, barWidth: 26, markerSize: 7.5, fontSize: 0)
            case (_, .beside), (_, .inside):
                self.init(rowPitch: 7, barHeight: 4, barWidth: 26, markerSize: 6.5, fontSize: 6.5)
            case (_, .off): self.init(rowPitch: 6.5, barHeight: 4, barWidth: 26, markerSize: 6, fontSize: 0)
            }
        }

        private init(rowPitch: CGFloat, barHeight: CGFloat, barWidth: CGFloat, markerSize: CGFloat, fontSize: CGFloat) {
            self.rowPitch = rowPitch
            self.barHeight = barHeight
            self.barWidth = barWidth
            self.markerSize = markerSize
            self.fontSize = fontSize
        }
    }

    /// Where everything sits, shared by the image and the rainbow mask so that they match exactly.
    private struct Layout {
        let lines: [MenuBarUsageLine]
        let percent: MenuBarUsageSettings.PercentPlacement
        let metrics: Metrics
        let font: NSFont
        let symbolSize: NSSize
        let markerX: CGFloat
        let barX: CGFloat
        let percentX: CGFloat
        let percentColumn: CGFloat
        let size: NSSize

        init(symbolSize: NSSize, lines: [MenuBarUsageLine], percent requested: MenuBarUsageSettings.PercentPlacement) {
            self.lines = lines
            percent = effectivePlacement(requested, lineCount: lines.count)
            metrics = Metrics(lineCount: lines.count, percent: percent)
            font = NSFont.monospacedDigitSystemFont(
                ofSize: metrics.fontSize, weight: percent == .inside ? .bold : .medium
            )
            self.symbolSize = NSSize(width: min(symbolSize.width, 20), height: min(symbolSize.height, height))
            percentColumn = percent == .beside
                ? ceil(NSAttributedString(string: "100%", attributes: [.font: font]).size().width) : 0
            var x = self.symbolSize.width + symbolGap
            markerX = x
            if lines.contains(where: { $0.marker != .none }) { x += metrics.markerSize + markerGap }
            barX = x
            x += metrics.barWidth
            percentX = x + percentGap
            if percent == .beside { x = percentX + percentColumn }
            size = NSSize(width: ceil(x), height: height)
        }

        var insideFont: NSFont? { percent == .inside ? font : nil }

        func centerY(_ index: Int) -> CGFloat {
            height / 2 + (CGFloat(lines.count - 1) / 2 - CGFloat(index)) * metrics.rowPitch
        }

        func bar(_ index: Int) -> CGRect {
            CGRect(
                x: barX, y: centerY(index) - metrics.barHeight / 2, width: metrics.barWidth, height: metrics.barHeight
            )
        }
    }

    /// A line keeps its warning colour or rainbow only while its value is current.
    private static func isLive(_ line: MenuBarUsageLine) -> Bool {
        guard let percent = line.percent else { return false }
        return percent > 0 && !line.isStale
    }

    private static func usesRainbow(_ line: MenuBarUsageLine, palette: MenuBarUsageSettings.Palette) -> Bool {
        palette == .rainbow && isLive(line) && (line.percent ?? 0) >= warningPercent
    }

    /// Colour forces a non-template image, which the menu bar no longer tints for us.
    static func usesColor(lines: [MenuBarUsageLine], palette: MenuBarUsageSettings.Palette) -> Bool {
        lines.contains { isLive($0) && (palette == .rainbow || ($0.percent ?? 100) < warningPercent) }
    }

    static func animates(lines: [MenuBarUsageLine], palette: MenuBarUsageSettings.Palette) -> Bool {
        lines.contains { usesRainbow($0, palette: palette) }
    }

    /// Three bars are too thin to hold digits, so that case moves the percentage beside them.
    static func effectivePlacement(
        _ percent: MenuBarUsageSettings.PercentPlacement, lineCount: Int
    ) -> MenuBarUsageSettings.PercentPlacement {
        percent == .inside && lineCount > 2 ? .beside : percent
    }

    static func image(
        symbol: NSImage,
        lines: [MenuBarUsageLine],
        percent: MenuBarUsageSettings.PercentPlacement,
        palette: MenuBarUsageSettings.Palette,
        isDark: Bool,
        phase: Double = 0
    ) -> NSImage {
        let layout = Layout(symbolSize: symbol.size, lines: lines, percent: percent)
        let isTemplate = !usesColor(lines: lines, palette: palette)
        let ink: NSColor = isTemplate ? .black : (isDark ? .white : NSColor(white: 0, alpha: 0.85))

        let image = NSImage(size: layout.size, flipped: false) { _ in
            drawTinted(
                symbol,
                in: CGRect(
                    x: 0, y: (height - layout.symbolSize.height) / 2,
                    width: layout.symbolSize.width, height: layout.symbolSize.height
                ),
                color: ink
            )
            for (index, line) in lines.enumerated() {
                let centerY = layout.centerY(index)
                let markerSize = layout.metrics.markerSize
                drawMarker(
                    line.marker,
                    in: CGRect(x: layout.markerX, y: centerY - markerSize / 2, width: markerSize, height: markerSize),
                    color: ink
                )
                drawBar(
                    line, in: layout.bar(index), insideFont: layout.insideFont, palette: palette, ink: ink,
                    isDark: isDark, rainbowOrigin: layout.barX, phase: phase
                )
                if layout.percent == .beside {
                    let text = line.percent.map { MenuBarUsageLine.percentText($0) + "%" } ?? "–"
                    let string = NSAttributedString(string: text, attributes: [
                        .font: layout.font,
                        .foregroundColor: ink.withAlphaComponent(
                            ink.alphaComponent * (line.percent == nil || line.isStale ? 0.5 : 1)
                        ),
                    ])
                    string.draw(at: CGPoint(
                        x: layout.percentX + layout.percentColumn - string.size().width,
                        y: baselineOrigin(centeredOn: centerY, font: layout.font)
                    ))
                }
            }
            return true
        }
        image.isTemplate = isTemplate
        return image
    }

    /// The moving part of a rainbow image, or `nil` when no bar is filled with the rainbow.
    static func rainbowMotion(
        symbolSize: NSSize,
        lines: [MenuBarUsageLine],
        percent: MenuBarUsageSettings.PercentPlacement,
        palette: MenuBarUsageSettings.Palette,
        isDark: Bool,
        scale: CGFloat
    ) -> RainbowMotion? {
        guard animates(lines: lines, palette: palette) else { return nil }
        let layout = Layout(symbolSize: symbolSize, lines: lines, percent: percent)
        let mask = bitmap(size: layout.size, scale: scale) { context in
            for (index, line) in lines.enumerated() where usesRainbow(line, palette: palette) {
                let bar = layout.bar(index)
                guard let fill = fillShape(line, in: bar, holdsDigits: layout.insideFont != nil) else { continue }
                context.saveGState()
                clip(context, to: bar, and: fill.path)
                context.setFillColor(NSColor.black.cgColor)
                context.fill(fill.rect)
                context.restoreGState()
                if let font = layout.insideFont, let percent = line.percent {
                    cutDigits(context, MenuBarUsageLine.percentText(percent), font: font, bar: bar, fill: fill.path)
                }
            }
        }
        let stripSize = NSSize(width: layout.size.width + rainbowSpan, height: layout.size.height)
        let strip = bitmap(size: stripSize, scale: scale) { context in
            // The strip's left edge sits one cycle to the left of the image, so shift the origin to match.
            fillRainbow(
                context, in: CGRect(origin: .zero, size: stripSize), origin: layout.barX + rainbowSpan,
                isDark: isDark, phase: 0
            )
        }
        guard let mask, let strip else { return nil }
        return RainbowMotion(size: layout.size, mask: mask, strip: strip, span: rainbowSpan, scale: scale)
    }

    // MARK: - Parts

    private static func track(_ bar: CGRect) -> CGPath {
        CGPath(roundedRect: bar, cornerWidth: bar.height / 2, cornerHeight: bar.height / 2, transform: nil)
    }

    /// A plain bar fills as a pill; a bar that holds digits fills up to a straight edge.
    private static func fillShape(
        _ line: MenuBarUsageLine, in bar: CGRect, holdsDigits: Bool
    ) -> (rect: CGRect, path: CGPath)? {
        guard let percent = line.percent, percent > 0 else { return nil }
        let width = bar.width * CGFloat(min(percent, 100)) / 100
        let rect = CGRect(
            x: bar.minX, y: bar.minY, width: max(holdsDigits ? bar.height / 2 : bar.height, width), height: bar.height
        )
        let radius = bar.height / 2
        return (
            rect,
            holdsDigits
                ? CGPath(rect: rect, transform: nil)
                : CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        )
    }

    private static func clip(_ context: CGContext, to bar: CGRect, and fill: CGPath) {
        context.addPath(track(bar))
        context.clip()
        context.addPath(fill)
        context.clip()
    }

    /// Digits over the filled part are cut out of it, like the battery percentage.
    private static func cutDigits(_ context: CGContext, _ text: String, font: NSFont, bar: CGRect, fill: CGPath) {
        context.saveGState()
        clip(context, to: bar, and: fill)
        context.setBlendMode(.destinationOut)
        NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.black])
            .draw(at: digitOrigin(text, font: font, in: bar))
        context.restoreGState()
    }

    private static func digitOrigin(_ text: String, font: NSFont, in bar: CGRect) -> CGPoint {
        let width = NSAttributedString(string: text, attributes: [.font: font]).size().width
        return CGPoint(x: bar.midX - width / 2, y: baselineOrigin(centeredOn: bar.midY, font: font))
    }

    private static func drawBar(
        _ line: MenuBarUsageLine,
        in bar: CGRect,
        insideFont: NSFont?,
        palette: MenuBarUsageSettings.Palette,
        ink: NSColor,
        isDark: Bool,
        rainbowOrigin: CGFloat,
        phase: Double
    ) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.addPath(track(bar))
        context.setFillColor(ink.withAlphaComponent(ink.alphaComponent * (line.percent == nil ? 0.14 : 0.28)).cgColor)
        context.fillPath()

        let fill = fillShape(line, in: bar, holdsDigits: insideFont != nil)
        if let fill, let percent = line.percent {
            context.saveGState()
            clip(context, to: bar, and: fill.path)
            if line.isStale {
                context.setFillColor(ink.withAlphaComponent(ink.alphaComponent * 0.45).cgColor)
                context.fill(fill.rect)
            } else if percent < dangerPercent {
                context.setFillColor(dangerColor.cgColor)
                context.fill(fill.rect)
            } else if percent < warningPercent {
                context.setFillColor(warningColor.cgColor)
                context.fill(fill.rect)
            } else if palette == .rainbow {
                fillRainbow(context, in: fill.rect, origin: rainbowOrigin, isDark: isDark, phase: phase)
            } else {
                context.setFillColor(ink.cgColor)
                context.fill(fill.rect)
            }
            context.restoreGState()
        }

        guard let insideFont, let percent = line.percent else { return }
        let text = MenuBarUsageLine.percentText(percent)
        if let fill { cutDigits(context, text, font: insideFont, bar: bar, fill: fill.path) }
        // Over the unfilled part the digits are drawn in the menu bar's own colour.
        context.saveGState()
        context.addRect(bar.insetBy(dx: -1, dy: -1))
        if let fill { context.addPath(fill.path) }
        context.clip(using: .evenOdd)
        NSAttributedString(string: text, attributes: [
            .font: insideFont,
            .foregroundColor: ink.withAlphaComponent(ink.alphaComponent * (line.isStale ? 0.5 : 1)),
        ]).draw(at: digitOrigin(text, font: insideFont, in: bar))
        context.restoreGState()
    }

    private static func fillRainbow(
        _ context: CGContext, in rect: CGRect, origin: CGFloat, isDark: Bool, phase: Double
    ) {
        let step: CGFloat = 0.5
        var x = rect.minX
        while x < rect.maxX {
            let position = Double((x - origin) / rainbowSpan) - phase
            let hue = position - position.rounded(.down)
            context.setFillColor(NSColor(
                calibratedHue: CGFloat(hue), saturation: isDark ? 0.72 : 0.95,
                brightness: isDark ? 1 : 0.86, alpha: 1
            ).cgColor)
            context.fill(CGRect(x: x, y: rect.minY, width: step + 0.1, height: rect.height))
            x += step
        }
    }

    private static func drawMarker(_ marker: MenuBarUsageLine.Marker, in rect: CGRect, color: NSColor) {
        switch marker {
        case .none:
            return
        case .provider(let provider):
            drawTinted(providerLogo(provider), in: rect, color: color)
        case .number(let number):
            let font = NSFont.systemFont(ofSize: rect.height + 0.5, weight: .bold)
            let string = NSAttributedString(string: "\(number)", attributes: [.font: font, .foregroundColor: color])
            string.draw(at: CGPoint(
                x: rect.midX - string.size().width / 2, y: baselineOrigin(centeredOn: rect.midY, font: font)
            ))
        }
    }

    static func providerLogo(_ provider: AccountProvider) -> NSImage {
        switch provider {
        case .codex: return CodexIconView.image
        case .claude: return ClaudeIconView.image
        case .gemini: return geminiLogo
        }
    }

    private static let geminiLogo: NSImage = {
        let image = NSImage(systemSymbolName: "sparkle", accessibilityDescription: "Gemini")
            ?? NSImage(size: NSSize(width: 16, height: 16))
        image.isTemplate = true
        return image
    }()

    /// Where to start drawing so that the digits, not the line box, are centred on `centerY`.
    private static func baselineOrigin(centeredOn centerY: CGFloat, font: NSFont) -> CGFloat {
        centerY - font.capHeight / 2 + font.descender
    }

    private static func drawTinted(_ image: NSImage, in rect: CGRect, color: NSColor) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        // Keep the artwork's proportions inside the box.
        var target = rect
        if image.size.width > 0, image.size.height > 0 {
            let scale = min(rect.width / image.size.width, rect.height / image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            target = CGRect(
                x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height
            )
        }
        context.saveGState()
        context.beginTransparencyLayer(in: target, auxiliaryInfo: nil)
        image.draw(in: target, from: .zero, operation: .sourceOver, fraction: 1)
        context.setBlendMode(.sourceAtop)
        context.setFillColor(color.cgColor)
        context.fill(target)
        context.endTransparencyLayer()
        context.restoreGState()
    }

    /// Draws in points into a bitmap of `scale` pixels per point.
    private static func bitmap(size: NSSize, scale: CGFloat, draw: (CGContext) -> Void) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: Int((size.width * scale).rounded(.up)), height: Int((size.height * scale).rounded(.up)),
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        draw(context)
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }
}
