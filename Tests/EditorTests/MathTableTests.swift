import CoreText
import Foundation
import MathLayout
import Testing

@testable import Editor

/// The MATH table read from the bundled font gives the constants the font
/// holds. The values pinned are those fontTools 4.60.2 reads from the same
/// file, STIX Two Math 2.13 b171, whose units are thousandths of an em.
struct MathTableTests {
    static func font() throws -> MathFont {
        try #require(MathFont.stixTwo)
    }

    @Test func theFontIsFoundInTheBuiltBundle() {
        #expect(Bundle.module.url(forResource: "STIXTwoMath-Regular", withExtension: "otf") != nil)
        #expect(Bundle.module.url(forResource: "OFL", withExtension: "txt") != nil)
        #expect(MathFont.stixTwo != nil)
    }

    @Test func theFontIsTheReleaseCommitted() throws {
        let version = CTFontCopyName(try Self.font().font, kCTFontVersionNameKey) as String?
        #expect(version == "Version 2.13 b171")
        #expect(try Self.font().unitsPerEm == 1_000)
    }

    @Test func everyConstantIsTheFontsOwn() throws {
        let read = try Self.font().table.constants
        let expected = MathConstants(
            axisHeight: 0.258, fractionRuleThickness: 0.068, fractionNumeratorShiftUp: 0.64,
            fractionDenominatorShiftDown: 0.64, fractionNumeratorGapMin: 0.15, fractionDenominatorGapMin: 0.15,
            superscriptShiftUp: 0.36, superscriptBaselineDropMax: 0.23, superscriptBottomMin: 0.12,
            subscriptShiftDown: 0.21, subscriptBaselineDropMin: 0.16, subSuperscriptGapMin: 0.15,
            spaceAfterScript: 0.04, scriptScale: 0.7, scriptScriptScale: 0.55, radicalVerticalGap: 0.17,
            radicalRuleThickness: 0.068, radicalExtraAscender: 0.078, radicalKernBeforeDegree: 0.065,
            radicalKernAfterDegree: -0.335, radicalDegreeBottomRaise: 0.55, upperLimitGapMin: 0.135,
            upperLimitBaselineRiseMin: 0.3, lowerLimitGapMin: 0.135, lowerLimitBaselineDropMin: 0.67)
        #expect(read == expected)
    }

    @Test func aBigOperatorIsItsDisplayForm() throws {
        let font = try Self.font()
        #expect(font.table.displayOperatorMinHeight == 1.8)
        let integral = try #require(font.glyph("∫", .upright))
        let variants = font.table.verticalVariants(of: integral)
        #expect(variants.map(\.height) == [0.954, 2.347])
        #expect(font.displayGlyphs[.integral] == variants.last?.glyph)
        #expect(font.metrics.integral.ascent + font.metrics.integral.descent > 2)
    }

    @Test func aTableTooShortIsRefused() throws {
        let data = try #require(CTFontCopyTable(try Self.font().font, CTFontTableTag(kCTFontTableMATH), []))
        let bytes = Array(data as Data)
        #expect(MathTable(bytes: bytes, unitsPerEm: 1_000) != nil)
        #expect(MathTable(bytes: Array(bytes.prefix(100)), unitsPerEm: 1_000) == nil)
        #expect(MathTable(bytes: [], unitsPerEm: 1_000) == nil)
    }
}
