// Part of neomycin (dnamatrix), a fork of cmatrix.
// Copyright (C) 2026 Michael Sedbon
// Licensed under the GNU General Public License v3 or later; see COPYING.
//
// GridRenderer — draws a RainEngine display buffer into a CGContext.
//
// Deliberately free of NSView, so the same code paints the screen saver and
// the offscreen frames used to check it.

import CoreGraphics
import CoreText
import Foundation

final class GridRenderer {
    let cellWidth: CGFloat
    let cellHeight: CGFloat
    let cols: Int
    let rows: Int

    private let font: CTFont
    private let boldFont: CTFont
    private let ascent: CGFloat
    private var fallbacks: [UInt32: CTFont] = [:]

    /// A font that can draw this character, for the ones Menlo lacks.
    /// Cached, because CTFontCreateForString is not cheap enough to call
    /// per cell per frame.
    private func fallbackFont(for scalar: Unicode.Scalar) -> CTFont? {
        if let f = fallbacks[scalar.value] { return f }
        let s = String(Character(scalar)) as CFString
        let f = CTFontCreateForString(font, s, CFRange(location: 0, length: 1))
        fallbacks[scalar.value] = f
        return f
    }

    init(size: CGSize, fontSize: CGFloat) {
        font = CTFontCreateWithName("Menlo-Regular" as CFString, fontSize, nil)
        boldFont = CTFontCreateWithName("Menlo-Bold" as CFString, fontSize, nil)

        // Monospaced, so one glyph's advance is the cell width.
        var glyph = CTFontGetGlyphWithName(font, "M" as CFString)
        var advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &advance, 1)
        cellWidth = max(1, advance.width)
        ascent = CTFontGetAscent(font)
        cellHeight = max(1, (ascent + CTFontGetDescent(font) + CTFontGetLeading(font)).rounded(.up))

        cols = max(8, Int(size.width / cellWidth))
        rows = max(8, Int(size.height / cellHeight))
    }

    func draw(_ display: [DisplayCell], in ctx: CGContext, size: CGSize,
              background: (Double, Double, Double) = (0, 0, 0)) {
        ctx.setFillColor(CGColor(red: CGFloat(background.0),
                                 green: CGFloat(background.1),
                                 blue: CGFloat(background.2), alpha: 1))
        ctx.fill(CGRect(origin: .zero, size: size))
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldSmoothFonts(true)

        // Row 0 is the top of the screen; CoreGraphics counts up from the
        // bottom, so flip when placing the baseline.
        for r in 0..<rows {
            let baseline = size.height - CGFloat(r + 1) * cellHeight + (cellHeight - ascent)
            for c in 0..<cols {
                let cell = display[r * cols + c]
                guard cell.scalar != 0, let scalar = Unicode.Scalar(cell.scalar) else { continue }

                // Menlo-Bold carries no box-drawing glyphs, so fall back to
                // the regular face rather than dropping the whiskers.
                var use = cell.bold ? boldFont : font
                var chars = Array(String(Character(scalar)).utf16)
                var glyphs = [CGGlyph](repeating: 0, count: chars.count)
                if !CTFontGetGlyphsForCharacters(use, &chars, &glyphs, chars.count) {
                    use = font
                    glyphs = [CGGlyph](repeating: 0, count: chars.count)
                    if !CTFontGetGlyphsForCharacters(use, &chars, &glyphs, chars.count) {
                        // Menlo has no Hebrew, and a theme may put dreidel
                        // letters in the rain: ask the system for a font
                        // that can draw this one, and remember it.
                        guard let fallback = fallbackFont(for: scalar) else { continue }
                        use = fallback
                        glyphs = [CGGlyph](repeating: 0, count: chars.count)
                        guard CTFontGetGlyphsForCharacters(use, &chars, &glyphs, chars.count)
                        else { continue }
                    }
                }

                ctx.setFillColor(CGColor(red: CGFloat(cell.color.0),
                                         green: CGFloat(cell.color.1),
                                         blue: CGFloat(cell.color.2),
                                         alpha: CGFloat(cell.alpha)))
                var position = CGPoint(x: CGFloat(c) * cellWidth, y: baseline)
                CTFontDrawGlyphs(use, &glyphs, &position, 1, ctx)
            }
        }
    }
}
