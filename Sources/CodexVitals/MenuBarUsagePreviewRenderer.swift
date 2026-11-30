#if DEBUG
import AppKit

/// Renders menu bar usage examples with the same drawing code as the status item:
/// a gallery for the README and website, or a sheet of every layout for checking changes.
@MainActor
enum MenuBarUsagePreviewRenderer {
    private struct Example {
        var title: String
        var detail = ""
        var lines: [MenuBarUsageLine]
        var percent = MenuBarUsageSettings.PercentPlacement.off
        var palette = MenuBarUsageSettings.Palette.standard
        var phase = 0.0
        var isDark = true
    }

    private static let darkBar = NSColor(srgbRed: 0.16, green: 0.17, blue: 0.21, alpha: 1)
    private static let lightBar = NSColor(srgbRed: 0.86, green: 0.88, blue: 0.90, alpha: 1)

    static func render() throws {
        let environment = ProcessInfo.processInfo.environment
        let repository = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let isSheet = environment["CODEX_VITALS_MENU_BAR_PREVIEW_LAYOUT"] == "sheet"
        let output = environment["CODEX_VITALS_MENU_BAR_PREVIEW_PATH"].map { URL(fileURLWithPath: $0) }
            ?? repository.appendingPathComponent(isSheet ? "dist/menu-bar-usage-sheet.png" : "docs/menu-bar-usage.png")
        let scale = environment["CODEX_VITALS_MENU_BAR_PREVIEW_SCALE"].flatMap(Double.init).map { CGFloat($0) } ?? 2
        let symbol = environment["CODEX_VITALS_MENU_BAR_PREVIEW_SYMBOL"].flatMap(MenuBarSymbol.init(rawValue:))
            ?? .pixelV

        let size = isSheet ? sheetSize : gallerySize
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else {
            throw CocoaError(.fileWriteUnknown)
        }
        bitmap.size = size // Before the context is made, so that it draws in points.
        guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
            throw CocoaError(.fileWriteUnknown)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        defer { NSGraphicsContext.restoreGraphicsState() }

        if isSheet {
            drawSheet(size: size, symbol: symbol.image)
        } else {
            drawGallery(size: size, symbol: symbol.image)
        }
        context.flushGraphics()
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: output, options: .atomic)
    }

    // MARK: - Gallery

    private static let galleryColumns = 4
    private static let galleryCard = NSSize(width: 204, height: 116)
    private static let galleryGap: CGFloat = 12
    private static let galleryPadding: CGFloat = 24
    private static let galleryZoom: CGFloat = 2.2

    private static var galleryExamples: [Example] {
        [
            Example(title: "One bar", detail: "The limit with less left", lines: [line(62)]),
            Example(title: "5h and weekly", detail: "Percentage beside the bars", lines: [line(62), line(81)], percent: .beside),
            Example(title: "Percentage inside", detail: "Digits cut out of the bar", lines: [line(62), line(81)], percent: .inside),
            Example(
                title: "One line per provider", detail: "GPT, Claude, and Gemini",
                lines: [line(62, .provider(.codex)), line(81, .provider(.claude)), line(100, .provider(.gemini))],
                percent: .beside
            ),
            Example(
                title: "One line per account", detail: "Numbered in your order",
                lines: [line(62, .number(1)), line(38, .number(2)), line(81, .number(3))]
            ),
            Example(title: "Running low", detail: "Orange under 20%, red under 5%", lines: [line(12), line(3)], percent: .beside),
            Example(
                title: "Rainbow", detail: "A moving spectrum", lines: [line(92), line(74)],
                percent: .inside, palette: .rainbow, phase: 0.12
            ),
            Example(
                title: "Light menu bar", detail: "Follows your wallpaper", lines: [line(62), line(81)],
                percent: .beside, isDark: false
            ),
        ]
    }

    private static var gallerySize: NSSize {
        let rows = (galleryExamples.count + galleryColumns - 1) / galleryColumns
        return NSSize(
            width: galleryPadding * 2 + CGFloat(galleryColumns) * galleryCard.width
                + CGFloat(galleryColumns - 1) * galleryGap,
            height: galleryPadding * 2 + CGFloat(rows) * galleryCard.height + CGFloat(rows - 1) * galleryGap
        )
    }

    private static func drawGallery(size: NSSize, symbol: NSImage) {
        NSColor(srgbRed: 0.067, green: 0.082, blue: 0.114, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(origin: .zero, size: size), xRadius: 20, yRadius: 20).fill()
        for (index, example) in galleryExamples.enumerated() {
            let column = index % galleryColumns, row = index / galleryColumns
            let card = NSRect(
                x: galleryPadding + CGFloat(column) * (galleryCard.width + galleryGap),
                y: size.height - galleryPadding - CGFloat(row + 1) * galleryCard.height - CGFloat(row) * galleryGap,
                width: galleryCard.width, height: galleryCard.height
            )
            let strip = NSRect(x: card.minX, y: card.maxY - 64, width: card.width, height: 64)
            (example.isDark ? darkBar : lightBar).setFill()
            NSBezierPath(roundedRect: strip, xRadius: 12, yRadius: 12).fill()
            let image = statusImage(example, symbol: symbol)
            let drawn = NSSize(width: image.size.width * galleryZoom, height: image.size.height * galleryZoom)
            image.draw(in: NSRect(
                x: strip.midX - drawn.width / 2, y: strip.midY - drawn.height / 2,
                width: drawn.width, height: drawn.height
            ))
            text(example.title, size: 12.5, weight: .semibold, color: NSColor(white: 1, alpha: 0.94))
                .draw(at: NSPoint(x: card.minX + 2, y: card.minY + 22))
            text(example.detail, size: 11, weight: .regular, color: NSColor(white: 1, alpha: 0.56))
                .draw(at: NSPoint(x: card.minX + 2, y: card.minY + 5))
        }
    }

    // MARK: - Sheet

    private static let sheetLabelWidth: CGFloat = 178
    private static let sheetCellWidth: CGFloat = 104
    private static let sheetCellGap: CGFloat = 6
    private static let sheetGroupGap: CGFloat = 16
    private static let sheetRowHeight: CGFloat = 34
    private static let sheetHeaderHeight: CGFloat = 34
    private static let sheetPadding: CGFloat = 16

    private static var sheetRows: [Example] {
        let providers = [line(62, .provider(.codex)), line(81, .provider(.claude)), line(100, .provider(.gemini))]
        let lowProviders = [line(100, .provider(.codex)), line(81, .provider(.claude)), line(12, .provider(.gemini))]
        return [
            Example(title: "1 line", lines: [line(62)]),
            Example(title: "2 lines · one account", lines: [line(62), line(81)]),
            Example(title: "2 lines · GPT + Claude", lines: [line(62, .provider(.codex)), line(81, .provider(.claude))]),
            Example(title: "2 lines · two accounts", lines: [line(62, .number(1)), line(81, .number(2))]),
            Example(title: "3 lines · one account", lines: [line(62), line(81), line(45)]),
            Example(title: "3 lines · GPT / Claude / Gemini", lines: providers),
            Example(title: "3 lines · three accounts", lines: [line(62, .number(1)), line(81, .number(2)), line(7, .number(3))]),
            Example(title: "3 lines · two GPT + Claude", lines: [line(62, .number(1)), line(38, .number(2)), line(81, .provider(.claude))]),
            Example(title: "Low: 12% and 3%", lines: [line(12), line(3)]),
            Example(title: "Used up, past reset, no data", lines: [line(0), line(40, stale: true), line(nil)]),
            Example(title: "Rainbow · 1 line", lines: [line(62)], palette: .rainbow),
            Example(title: "Rainbow · 2 lines", lines: [line(62), line(81)], palette: .rainbow, phase: 0.33),
            Example(title: "Rainbow · 3 lines, one low", lines: lowProviders, palette: .rainbow, phase: 0.66),
        ]
    }

    private static var sheetGroupWidth: CGFloat {
        let count = CGFloat(MenuBarUsageSettings.PercentPlacement.allCases.count)
        return count * sheetCellWidth + (count - 1) * sheetCellGap
    }

    private static var sheetSize: NSSize {
        NSSize(
            width: sheetPadding * 2 + sheetLabelWidth + sheetGroupWidth * 2 + sheetGroupGap,
            height: sheetPadding * 2 + sheetHeaderHeight + CGFloat(sheetRows.count) * sheetRowHeight
        )
    }

    private static func drawSheet(size: NSSize, symbol: NSImage) {
        NSColor(white: 0.96, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        let placements = MenuBarUsageSettings.PercentPlacement.allCases
        let secondary = NSColor(white: 0.42, alpha: 1)
        let groups: [(title: String, isDark: Bool)] = [("Dark menu bar", true), ("Light menu bar", false)]
        func cellX(_ group: Int, _ placement: Int) -> CGFloat {
            sheetPadding + sheetLabelWidth + CGFloat(group) * (sheetGroupWidth + sheetGroupGap)
                + CGFloat(placement) * (sheetCellWidth + sheetCellGap)
        }
        for (groupIndex, group) in groups.enumerated() {
            text(group.title, size: 10.5, weight: .semibold, color: secondary)
                .draw(at: NSPoint(x: cellX(groupIndex, 0), y: size.height - sheetPadding - 13))
            for (index, placement) in placements.enumerated() {
                text("Percent: \(placement.title)", size: 9, weight: .regular, color: secondary)
                    .draw(at: NSPoint(x: cellX(groupIndex, index), y: size.height - sheetPadding - 28))
            }
        }
        for (rowIndex, row) in sheetRows.enumerated() {
            let y = size.height - sheetPadding - sheetHeaderHeight - CGFloat(rowIndex + 1) * sheetRowHeight
            text(row.title, size: 10.5, weight: .medium, color: NSColor(white: 0.12, alpha: 1))
                .draw(at: NSPoint(x: sheetPadding, y: y + 10))
            for (groupIndex, group) in groups.enumerated() {
                for (index, placement) in placements.enumerated() {
                    let cell = NSRect(
                        x: cellX(groupIndex, index), y: y + (sheetRowHeight - 24) / 2, width: sheetCellWidth, height: 24
                    )
                    (group.isDark ? darkBar : lightBar).setFill()
                    NSBezierPath(roundedRect: cell, xRadius: 5, yRadius: 5).fill()
                    var example = row
                    example.percent = placement
                    example.isDark = group.isDark
                    let image = statusImage(example, symbol: symbol)
                    image.draw(in: NSRect(
                        x: cell.minX + 8, y: cell.midY - image.size.height / 2,
                        width: image.size.width, height: image.size.height
                    ))
                }
            }
        }
    }

    // MARK: - Shared

    private static func line(
        _ percent: Double?, _ marker: MenuBarUsageLine.Marker = .none, stale: Bool = false
    ) -> MenuBarUsageLine {
        MenuBarUsageLine(percent: percent, isStale: stale, marker: marker)
    }

    /// The status item image as the menu bar would show it, including the tint it gives template images.
    private static func statusImage(_ example: Example, symbol: NSImage) -> NSImage {
        let image = MenuBarUsageRenderer.image(
            symbol: symbol, lines: example.lines, percent: example.percent, palette: example.palette,
            isDark: example.isDark, phase: example.phase
        )
        guard image.isTemplate else { return image }
        let tint: NSColor = example.isDark ? .white : NSColor(white: 0, alpha: 0.85)
        return NSImage(size: image.size, flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.beginTransparencyLayer(in: rect, auxiliaryInfo: nil)
            image.draw(in: rect)
            context.setBlendMode(.sourceAtop)
            context.setFillColor(tint.cgColor)
            context.fill(rect)
            context.endTransparencyLayer()
            return true
        }
    }

    private static func text(_ string: String, size: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSAttributedString {
        NSAttributedString(string: string, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color,
        ])
    }
}
#endif
