/// What layout knows of the maths font, every length in ems of the line's
/// font size, so a layout is the same at every size and the view multiplies
/// by its own. The editor reads these once from the font it draws with and
/// passes them in; layout reads no font, and a test passes a made-up value.
///
/// A glyph's metrics are its advance and the height of its ink above and
/// below the baseline. A run of glyphs, such as a name or `lim`, is measured
/// as the sum of its glyphs' advances, with no kerning, and the tallest of
/// their ink.
public struct FontMetrics: Hashable, Sendable {
    /// Upright glyphs: digits, operators, brackets, function names longer
    /// than one letter, and the constants.
    public var upright: [Character: GlyphMetrics]
    /// Italic glyphs: the letters of names.
    public var italic: [Character: GlyphMetrics]
    /// For a glyph neither table holds.
    public var fallback: GlyphMetrics
    /// The display-size forms of the big operators, which the font holds as
    /// variants of the ordinary glyphs (OpenType MATH's
    /// `DisplayOperatorMinHeight` picks the variant). Layout scales each by
    /// the size of its slot and never picks a smaller form.
    public var sum: GlyphMetrics
    public var product: GlyphMetrics
    public var integral: GlyphMetrics
    public var constants: MathConstants

    public init(
        upright: [Character: GlyphMetrics], italic: [Character: GlyphMetrics], fallback: GlyphMetrics,
        sum: GlyphMetrics, product: GlyphMetrics, integral: GlyphMetrics, constants: MathConstants
    ) {
        self.upright = upright
        self.italic = italic
        self.fallback = fallback
        self.sum = sum
        self.product = product
        self.integral = integral
        self.constants = constants
    }

    /// The metrics of `text` set in `style`, at a size of one em.
    func measure(_ text: String, _ style: GlyphStyle) -> GlyphMetrics {
        let table = style == .italic ? italic : upright
        var run = GlyphMetrics(advance: 0, ascent: 0, descent: 0)
        for character in text {
            let glyph = table[character] ?? fallback
            run.advance += glyph.advance
            run.ascent = max(run.ascent, glyph.ascent)
            run.descent = max(run.descent, glyph.descent)
        }
        return run
    }
}

/// One glyph's advance, and its ink above and below the baseline, in ems.
public struct GlyphMetrics: Hashable, Sendable {
    public var advance: Double
    public var ascent: Double
    public var descent: Double

    public init(advance: Double, ascent: Double, descent: Double) {
        self.advance = advance
        self.ascent = ascent
        self.descent = descent
    }
}

/// How a run of text is set.
public enum GlyphStyle: Hashable, Sendable {
    case upright
    case italic
}
