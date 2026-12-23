import SwiftUI
import Testing

@testable import Editor

/// A letter on a key is drawn as the worksheet draws a name: its
/// mathematical italic form, in the maths font, while `×` stays as it is,
/// and a constant is drawn upright in the same font.
@MainActor
struct MathTextTests {
    @Test func aLettersFormIsTheWorksheetsItalicGlyphAndTimesStaysUpright() throws {
        let font = try #require(MathFont.stixTwo)
        #expect(MathFont.italicForm("x") == "\u{1D465}" && MathFont.italicForm("y") == "\u{1D466}")
        #expect(MathFont.italicForm("×") == "×")
        #expect(MathFont.italicForm("x") != MathFont.italicForm("×"))
        #expect(font.glyph("x", .italic) != nil)
        #expect(ImageRenderer(content: font.italic("x", size: 24)).cgImage != nil)
        #expect(MathFont.italicForm("e") == "\u{1D452}" && font.glyph("e", .italic) != font.glyph("e", .upright))
        #expect(font.upright("e", size: 24) != font.italic("e", size: 24))
    }
}
