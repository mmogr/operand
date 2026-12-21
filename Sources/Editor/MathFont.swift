import CoreText
import Foundation
import MathLayout

/// STIX Two Math, bundled in `Resources` with its licence, read once: its
/// glyphs for drawing, and its metrics and MATH constants for `MathLayout`.
///
/// It holds a `CTFont`, which is immutable and which Core Text documents as
/// safe to use from any thread.
public struct MathFont: @unchecked Sendable {
    /// The bundled font, or `nil` if the bundle does not hold it whole.
    public static let stixTwo: MathFont? = Bundle.module.url(
        forResource: "STIXTwoMath-Regular", withExtension: "otf"
    ).flatMap(MathFont.init)

    /// The font at a size of one em per font unit, so its numbers are the
    /// font's own.
    let font: CTFont
    let unitsPerEm: Double
    let table: MathTable
    public let metrics: FontMetrics
    /// The glyph each big operator is drawn with: its display form.
    let displayGlyphs: [LargeOperator: CGGlyph]

    /// The font in the file at `url`, read by Core Text, or `nil` if the
    /// file holds no font with a MATH table.
    private init?(url: URL) {
        guard let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
            let descriptor = descriptors.first
        else { return nil }
        let units = Double(CTFontGetUnitsPerEm(CTFontCreateWithFontDescriptor(descriptor, 1, nil)))
        let font = CTFontCreateWithFontDescriptor(descriptor, units, nil)
        guard let data = CTFontCopyTable(font, CTFontTableTag(kCTFontTableMATH), []),
            let table = MathTable(bytes: Array(data as Data), unitsPerEm: units)
        else { return nil }
        self.font = font
        unitsPerEm = units
        self.table = table
        var displayGlyphs: [LargeOperator: CGGlyph] = [:]
        for (sign, scalar): (LargeOperator, Character) in [(.sum, "∑"), (.product, "∏"), (.integral, "∫")] {
            guard let base = Self.glyph(font, scalar) else { return nil }
            let variants = table.verticalVariants(of: base)
            displayGlyphs[sign] =
                variants.first { $0.height >= table.displayOperatorMinHeight }?.glyph ?? variants.last?.glyph ?? base
        }
        self.displayGlyphs = displayGlyphs
        func measure(_ glyph: CGGlyph?) -> GlyphMetrics? {
            glyph.map { Self.glyphMetrics(font, $0, units) }
        }
        guard let fallback = measure(Self.glyph(font, "0")), let sum = measure(displayGlyphs[.sum]),
            let product = measure(displayGlyphs[.product]), let integral = measure(displayGlyphs[.integral])
        else { return nil }
        metrics = FontMetrics(
            upright: Self.table(font, units, GlyphRepertoire.upright) { $0 },
            italic: Self.table(font, units, GlyphRepertoire.letters, GlyphRepertoire.italic),
            fallback: fallback, sum: sum, product: product, integral: integral, constants: table.constants)
    }

    /// The glyph the font draws `character` with, set in `style`, or `nil`
    /// if it has none.
    func glyph(_ character: Character, _ style: GlyphStyle) -> CGGlyph? {
        Self.glyph(font, style == .italic ? GlyphRepertoire.italic(character) : character)
    }

    /// The metrics of each character of `characters`, read from the glyph
    /// `form` gives it; a character the font has no glyph for is left out.
    private static func table(
        _ font: CTFont, _ unitsPerEm: Double, _ characters: [Character], _ form: (Character) -> Character
    ) -> [Character: GlyphMetrics] {
        var table: [Character: GlyphMetrics] = [:]
        for character in characters {
            if let glyph = glyph(font, form(character)) { table[character] = glyphMetrics(font, glyph, unitsPerEm) }
        }
        return table
    }

    private static func glyph(_ font: CTFont, _ character: Character) -> CGGlyph? {
        let units = Array(String(character).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count), glyphs[0] != 0 else { return nil }
        return glyphs[0]
    }

    /// A glyph's advance and the height of its ink above and below the
    /// baseline, in ems.
    private static func glyphMetrics(_ font: CTFont, _ glyph: CGGlyph, _ unitsPerEm: Double) -> GlyphMetrics {
        var glyphs = [glyph]
        let advance = CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphs, nil, 1)
        let ink = CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyphs, nil, 1)
        return GlyphMetrics(
            advance: advance / unitsPerEm, ascent: max(0, ink.maxY) / unitsPerEm,
            descent: max(0, -ink.minY) / unitsPerEm)
    }
}
