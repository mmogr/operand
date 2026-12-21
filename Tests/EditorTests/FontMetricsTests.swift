import MathLayout
import Testing

@testable import Editor

/// The metrics value holds every glyph layout asks for, read from the
/// glyph the view draws.
struct FontMetricsTests {
    @Test func everyGlyphTheLayoutSetsIsInTheTables() throws {
        let font = try #require(MathFont.stixTwo)
        let layout = MathLayout.Layout(try Expressions.everything(), metrics: font.metrics)
        var asked: [(Character, GlyphStyle)] = [("√", .upright), ("(", .upright), (")", .upright), ("|", .upright)]
        for piece in layout.pieces {
            if case .text(let text, let style) = piece.kind { asked += text.map { ($0, style) } }
        }
        #expect(asked.count > 150)
        for (character, style) in asked {
            let table = style == .italic ? font.metrics.italic : font.metrics.upright
            #expect(table[character] != nil, "\(character) \(style)")
            #expect(font.glyph(character, style) != nil, "\(character) \(style)")
        }
    }

    @Test func anItalicLetterIsTheMathematicalItalicGlyph() throws {
        let font = try #require(MathFont.stixTwo)
        for letter in GlyphLetters.all {
            #expect(font.glyph(letter, .italic) != font.glyph(letter, .upright), "\(letter)")
        }
        #expect(GlyphRepertoire.italic("h") == "\u{210E}")
        #expect(GlyphRepertoire.italic("x") == "\u{1D465}")
        #expect(GlyphRepertoire.italic("α") == "\u{1D6FC}")
        #expect(GlyphRepertoire.italic("2") == "2")
    }
}
