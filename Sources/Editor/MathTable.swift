import MathLayout

/// A font's OpenType MATH table, read from its bytes: the constants
/// `MathLayout` takes, and the vertical variants of a glyph, from which the
/// display forms of the big operators are taken.
///
/// The layout of the table is the OpenType specification's (MATH table,
/// version 1.0): a header of offsets, the `MathConstants` subtable of four
/// 16-bit fields, 51 value records and a last percentage, and the
/// `MathVariants` subtable with a coverage table and a glyph construction
/// for each covered glyph. Only what layout uses is read: no device tables,
/// no italic corrections or kerns, no glyph assemblies.
struct MathTable {
    let constants: MathConstants
    /// `DisplayOperatorMinHeight`, in ems: the least height of a big
    /// operator's display form.
    let displayOperatorMinHeight: Double
    private let bytes: [UInt8]
    private let unitsPerEm: Double
    private let variants: Int

    /// The value records of `MathConstants` that layout uses, by their
    /// place among the 51.
    private enum Record: Int {
        case axisHeight = 1
        case subscriptShiftDown = 4
        case subscriptBaselineDropMin = 6
        case superscriptShiftUp = 7
        case superscriptBottomMin = 9
        case superscriptBaselineDropMax = 10
        case subSuperscriptGapMin = 11
        case spaceAfterScript = 13
        case upperLimitGapMin = 14
        case upperLimitBaselineRiseMin = 15
        case lowerLimitGapMin = 16
        case lowerLimitBaselineDropMin = 17
        case fractionNumeratorDisplayStyleShiftUp = 29
        case fractionDenominatorDisplayStyleShiftDown = 31
        case fractionNumDisplayStyleGapMin = 33
        case fractionRuleThickness = 34
        case fractionDenomDisplayStyleGapMin = 36
        case radicalDisplayStyleVerticalGap = 46
        case radicalRuleThickness = 47
        case radicalExtraAscender = 48
        case radicalKernBeforeDegree = 49
        case radicalKernAfterDegree = 50
    }

    /// The table in `bytes`, of a font with `unitsPerEm` units to the em, or
    /// `nil` if the bytes are too short for what is read.
    init?(bytes: [UInt8], unitsPerEm: Double) {
        self.bytes = bytes
        self.unitsPerEm = unitsPerEm
        guard let start = Self.uint16(bytes, 4), let variants = Self.uint16(bytes, 8), variants > 0,
            let percent = Self.int16(bytes, start + 212), let minHeight = Self.uint16(bytes, start + 6),
            let script = Self.int16(bytes, start), let scriptScript = Self.int16(bytes, start + 2)
        else { return nil }
        self.variants = variants
        displayOperatorMinHeight = Double(minHeight) / unitsPerEm
        func value(_ record: Record) -> Double {
            Double(Self.int16(bytes, start + 8 + 4 * record.rawValue) ?? 0) / unitsPerEm
        }
        constants = MathConstants(
            axisHeight: value(.axisHeight), fractionRuleThickness: value(.fractionRuleThickness),
            fractionNumeratorShiftUp: value(.fractionNumeratorDisplayStyleShiftUp),
            fractionDenominatorShiftDown: value(.fractionDenominatorDisplayStyleShiftDown),
            fractionNumeratorGapMin: value(.fractionNumDisplayStyleGapMin),
            fractionDenominatorGapMin: value(.fractionDenomDisplayStyleGapMin),
            superscriptShiftUp: value(.superscriptShiftUp),
            superscriptBaselineDropMax: value(.superscriptBaselineDropMax),
            superscriptBottomMin: value(.superscriptBottomMin), subscriptShiftDown: value(.subscriptShiftDown),
            subscriptBaselineDropMin: value(.subscriptBaselineDropMin),
            subSuperscriptGapMin: value(.subSuperscriptGapMin), spaceAfterScript: value(.spaceAfterScript),
            scriptScale: Double(script) / 100, scriptScriptScale: Double(scriptScript) / 100,
            radicalVerticalGap: value(.radicalDisplayStyleVerticalGap),
            radicalRuleThickness: value(.radicalRuleThickness), radicalExtraAscender: value(.radicalExtraAscender),
            radicalKernBeforeDegree: value(.radicalKernBeforeDegree),
            radicalKernAfterDegree: value(.radicalKernAfterDegree), radicalDegreeBottomRaise: Double(percent) / 100,
            upperLimitGapMin: value(.upperLimitGapMin), upperLimitBaselineRiseMin: value(.upperLimitBaselineRiseMin),
            lowerLimitGapMin: value(.lowerLimitGapMin), lowerLimitBaselineDropMin: value(.lowerLimitBaselineDropMin))
    }

    /// The vertical variants of `glyph`, smallest first, each with its
    /// height in ems; empty if the table gives it none.
    func verticalVariants(of glyph: UInt16) -> [(glyph: UInt16, height: Double)] {
        guard let coverage = Self.uint16(bytes, variants + 2), let count = Self.uint16(bytes, variants + 6),
            let index = coverageIndex(of: glyph, in: variants + coverage), index < count,
            let construction = Self.uint16(bytes, variants + 10 + 2 * index),
            let records = Self.uint16(bytes, variants + construction + 2)
        else { return [] }
        return (0..<records).compactMap { record in
            let offset = variants + construction + 4 + 4 * record
            guard let variant = Self.uint16(bytes, offset), let height = Self.uint16(bytes, offset + 2) else {
                return nil
            }
            return (UInt16(variant), Double(height) / unitsPerEm)
        }
    }

    /// Where `glyph` is in the coverage table at `start`, of format 1 (a
    /// list of glyphs) or 2 (ranges of glyphs), or `nil`.
    private func coverageIndex(of glyph: UInt16, in start: Int) -> Int? {
        guard let format = Self.uint16(bytes, start), let count = Self.uint16(bytes, start + 2) else { return nil }
        let target = Int(glyph)
        for item in 0..<count {
            if format == 1, Self.uint16(bytes, start + 4 + 2 * item) == target { return item }
            if format == 2, let first = Self.uint16(bytes, start + 4 + 6 * item),
                let last = Self.uint16(bytes, start + 6 + 6 * item), (first...max(first, last)).contains(target),
                let base = Self.uint16(bytes, start + 8 + 6 * item)
            {
                return base + target - first
            }
        }
        return nil
    }

    /// The big-endian unsigned 16-bit number at `offset`, or `nil` past the
    /// end.
    private static func uint16(_ bytes: [UInt8], _ offset: Int) -> Int? {
        guard offset >= 0, offset + 1 < bytes.count else { return nil }
        return Int(bytes[offset]) << 8 | Int(bytes[offset + 1])
    }

    private static func int16(_ bytes: [UInt8], _ offset: Int) -> Int? {
        uint16(bytes, offset).map { $0 >= 0x8000 ? $0 - 0x10000 : $0 }
    }
}
