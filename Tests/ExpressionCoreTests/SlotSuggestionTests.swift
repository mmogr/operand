import Testing

@testable import ExpressionCore

/// What the context row offers for the empty slot the cursor is in, from
/// the table of offers by kind and role, and that a suggestion typed there
/// fills the slot.
struct SlotSuggestionTests {
    /// The text of each suggestion for the cursor `text` marks.
    private func offered(_ text: String) throws -> [String] {
        let (tree, cursor) = try TreeNotation.place(text)
        return tree.suggestions(at: cursor).map(\.text)
    }

    @Test func theTableOffersAVariableNameAndLimitsOfIntegrationAndNothingElse() {
        #expect(
            SlotOffer.table == [
                .integral: [.variable: .variableName, .lowerLimit: SlotOffer.limits, .upperLimit: SlotOffer.limits],
                .derivative: [.variable: .variableName],
            ])
        #expect(
            SlotOffer.limits
                == .atoms([
                    SlotSuggestion(atom: .digit(Digit(0)!), text: "0"),
                    SlotSuggestion(atom: .digit(Digit(1)!), text: "1"),
                    SlotSuggestion(atom: .constant(.infinity), text: "∞"),
                ]))
    }

    @Test func aLimitOfIntegrationIsOfferedZeroOneAndInfinity() throws {
        #expect(try offered("@int(|;;;)") == ["0", "1", "∞"])
        #expect(try offered("@int(0;|;x;x)") == ["0", "1", "∞"])
    }

    @Test func aVariableSlotIsOfferedTheNamesInTheLineTheTemplatesFirstOrElseX() throws {
        #expect(try offered("@int(;|)") == ["x"])
        #expect(try offered("@diff(|;)") == ["x"])
        #expect(try offered("@int(0;1;t;|)") == ["t"])
        #expect(try offered("y=@int(a*t;|)+y") == ["a", "t", "y"])
        #expect(try offered("u+@diff(|;@sin(v))") == ["v", "u"])
        #expect(try offered("@int(π+ℯ;|)") == ["x"])
    }

    @Test func aSlotThatHoldsAnythingOrHasNoOfferIsOfferedNothing() throws {
        for text in [
            "|", "1+|", "@int(x;x|)", "@int(0|;1;x;x)", "@frac(|;)", "@sum(|;;;)", "@sum(k;|;;)", "@prod(k;1;|;k)",
            "@lim(|;;)", "@lim(x;|;)", "@int(|;x)", "@diff(x;|)", "@mat2x2(|;;;)",
        ] {
            #expect(try offered(text).isEmpty, "\(text)")
        }
    }

    @Test func eachSuggestionTypedAtTheCursorFillsTheSlotWithItsAtom() throws {
        for text in ["@int(|;;;)", "@int(;;;|)", "y=@int(a*t;|)", "@diff(|;)"] {
            let (tree, cursor) = try TreeNotation.place(text)
            for suggestion in tree.suggestions(at: cursor) {
                let edited = try tree.applying(suggestion.edit, at: cursor, ids: IdentitySource(after: tree))
                #expect(edited.tree.slot(cursor.slot)?.nodes.map(\.kind) == [suggestion.atom.kind], "\(text)")
                #expect(edited.cursor == Cursor(slot: cursor.slot, offset: 1))
                #expect(edited.tree.suggestions(at: edited.cursor).isEmpty)
            }
        }
    }
}
