import MathLayout

/// A made-up font for the tests, in round numbers that a binary fraction
/// holds exactly, so each expected frame is worked out by hand from the
/// rules. No font file is read. These are not any real font's values.
enum TestFont {
    static let digit = GlyphMetrics(advance: 0.5, ascent: 0.75, descent: 0)
    static let letter = GlyphMetrics(advance: 0.5, ascent: 0.5, descent: 0)
    static let operatorSign = GlyphMetrics(advance: 0.75, ascent: 0.5, descent: 0)
    static let delimiter = GlyphMetrics(advance: 0.375, ascent: 0.75, descent: 0.25)

    static let metrics = FontMetrics(
        upright: upright, italic: letters, fallback: GlyphMetrics(advance: 0.5, ascent: 0.75, descent: 0.25),
        sum: GlyphMetrics(advance: 1.5, ascent: 1, descent: 0.5),
        product: GlyphMetrics(advance: 1.5, ascent: 1, descent: 0.5),
        integral: GlyphMetrics(advance: 0.5, ascent: 1.25, descent: 0.75), constants: constants)

    static let constants = MathConstants(
        axisHeight: 0.25, fractionRuleThickness: 0.0625, fractionNumeratorShiftUp: 0.5,
        fractionDenominatorShiftDown: 0.5, fractionNumeratorGapMin: 0.125, fractionDenominatorGapMin: 0.125,
        superscriptShiftUp: 0.375, superscriptBaselineDropMax: 0.25, superscriptBottomMin: 0.125,
        subscriptShiftDown: 0.25, subscriptBaselineDropMin: 0.125, subSuperscriptGapMin: 0.25,
        spaceAfterScript: 0.0625, scriptScale: 0.75, scriptScriptScale: 0.5, radicalVerticalGap: 0.125,
        radicalRuleThickness: 0.0625, radicalExtraAscender: 0.0625, radicalKernBeforeDegree: 0.25,
        radicalKernAfterDegree: -0.5, radicalDegreeBottomRaise: 0.5, upperLimitGapMin: 0.125,
        upperLimitBaselineRiseMin: 0.25, lowerLimitGapMin: 0.125, lowerLimitBaselineDropMin: 0.5)

    /// Every letter a name may hold, Latin and Greek, the same size.
    static let letters: [Character: GlyphMetrics] = {
        let scalars = Array(0x41...0x5A) + Array(0x61...0x7A) + Array(0x391...0x3A9) + Array(0x3B1...0x3C9)
        return Dictionary(uniqueKeysWithValues: scalars.map { (Character(Unicode.Scalar($0)!), letter) })
    }()

    static let upright: [Character: GlyphMetrics] = {
        var table = letters
        for digit in "0123456789" { table[digit] = Self.digit }
        for sign in "+\u{2212}×÷=<>≤≥" { table[sign] = operatorSign }
        for bracket in "()|" { table[bracket] = delimiter }
        table[":"] = GlyphMetrics(advance: 0.25, ascent: 0.5, descent: 0)
        table["."] = GlyphMetrics(advance: 0.25, ascent: 0.125, descent: 0)
        table[","] = GlyphMetrics(advance: 0.25, ascent: 0.125, descent: 0.25)
        table["!"] = GlyphMetrics(advance: 0.25, ascent: 0.75, descent: 0)
        table["→"] = GlyphMetrics(advance: 1, ascent: 0.5, descent: 0)
        table["∞"] = GlyphMetrics(advance: 1, ascent: 0.5, descent: 0)
        table["√"] = GlyphMetrics(advance: 0.75, ascent: 0.75, descent: 0.25)
        return table
    }()
}
