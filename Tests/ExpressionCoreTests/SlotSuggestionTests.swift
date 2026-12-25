import Testing

@testable import ExpressionCore

/// What is offered beside the line for the empty slot the cursor is in, from
/// the table of offers by kind and role, and that a suggestion typed there
/// fills the slot.
struct SlotSuggestionTests {
    /// The text of each suggestion for the cursor `text` marks.
    private func offered(_ text: String) throws -> [String] {
        let (tree, cursor) = try TreeNotation.place(text)
        return tree.suggestions(at: cursor).map(\.text)
    }

    @Test func theTableOffersEachSlotThatHasAConventionalValueAndNoOther() {
        let counted: [SlotRole: SlotOffer] = [
            .variable: .counterName, .lowerLimit: SlotOffer.countedLimits, .upperLimit: SlotOffer.countedLimits,
        ]
        #expect(
            SlotOffer.table == [
                .integral: [.variable: .variableName, .lowerLimit: SlotOffer.limits, .upperLimit: SlotOffer.limits],
                .derivative: [.variable: .variableName], .sum: counted, .product: counted,
                .limit: [.variable: .variableName, .target: SlotOffer.targets],
            ])
    }

    @Test func aSumsAndAProductsVariableIsOfferedTheTemplatesNamesThenKAndN() throws {
        for template in ["sum", "prod"] {
            #expect(try offered("@\(template)(|;;;)") == ["k", "n"])
            #expect(try offered("x+@\(template)(|;;;j*n)") == ["j", "n", "k"])
        }
    }

    @Test func aSumsAndAProductsLimitsAreOfferedZeroOneNAndInfinityLessTheirVariable() throws {
        for template in ["sum", "prod"] {
            #expect(try offered("@\(template)(k;|;;)") == ["0", "1", "n", "∞"])
            #expect(try offered("@\(template)(k;1;|;k)") == ["0", "1", "n", "∞"])
            #expect(try offered("@\(template)(n;1;|;n)") == ["0", "1", "∞"])
        }
    }

    @Test func aLimitsVariableIsOfferedAsAnIntegralsAndItsTargetZeroAndBothInfinities() throws {
        #expect(try offered("@lim(|;;)") == ["x"] && offered("a+@lim(|;;t)") == ["t", "a"])
        #expect(try offered("@lim(x;|;)") == ["0", "∞", "−∞"])
    }

    /// At the end of a target that names no side and is approached from
    /// both.
    @Test func aTargetThatHoldsSomethingIsOfferedItsTwoSides() throws {
        for target in ["0|", "-2|", "y+1|", "2π|", "@frac(π;2)|"] {
            #expect(try offered("@lim(x;\(target);x)") == ["□⁻", "□⁺"], "\(target)")
        }
        for target in ["|0", "y+|", "∞|", "-∞|", "@pow(0;+)|", "@pow(0;-)|", "@frac(1|;2)"] {
            #expect(try offered("@lim(x;\(target);x)").isEmpty, "\(target)")
        }
        #expect(try offered("@lim(x;0;x|)").isEmpty)
    }

    @Test func choosingASideReadsAsTheLimitFromIt() throws {
        for (target, approached) in [("0|", "0"), ("-2|", "-2"), ("y+1|", "y+1")] {
            for (index, head) in [Head.limitFromLeft, .limitFromRight].enumerated() {
                let (tree, cursor) = try TreeNotation.place("@lim(x;\(target);x)")
                let edited = try typed(tree.suggestions(at: cursor)[index], in: tree, at: cursor)
                let approached = try TreeNotation.place(approached + "|").0.read()
                let (variable, end) = (Structure.name(Name("x")!), edited.tree.slot(cursor.slot)?.nodes.count)
                #expect(try edited.tree.read() == .operation(head, [variable, variable, approached]))
                #expect(edited.cursor == Cursor(slot: cursor.slot, offset: try #require(end)))
                #expect(edited.tree.suggestions(at: edited.cursor).isEmpty)
            }
        }
    }

    /// The tree and cursor after `suggestion`'s edits.
    private func typed(_ suggestion: SlotSuggestion, in tree: ExpressionTree, at cursor: Cursor) throws -> Edited {
        let ids = IdentitySource(after: tree)
        var edited = Edited(tree: tree, cursor: cursor)
        for edit in suggestion.edits { edited = try edited.tree.applying(edit, at: edited.cursor, ids: ids) }
        return edited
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
            "|", "1+|", "@int(x;x|)", "@int(0|;1;x;x)", "@frac(|;)", "@sum(k;;;|)", "@prod(k|;1;;k)",
            "@lim(x;;|)", "@int(|;x)", "@diff(x;|)", "@mat2x2(|;;;)",
        ] {
            #expect(try offered(text).isEmpty, "\(text)")
        }
    }

    @Test func eachSuggestionTypedAtTheCursorFillsTheSlotWithWhatItShows() throws {
        let slots = [
            "@int(|;;;)", "@int(;;;|)", "y=@int(a*t;|)", "@diff(|;)", "@sum(|;;;)", "@prod(k;1;|;)", "@lim(|;;)",
            "@lim(x;|;)",
        ]
        for text in slots {
            let (tree, cursor) = try TreeNotation.place(text)
            #expect(!tree.suggestions(at: cursor).isEmpty, "\(text)")
            for suggestion in tree.suggestions(at: cursor) {
                let edited = try typed(suggestion, in: tree, at: cursor)
                let atoms = suggestion.edits.compactMap { if case .insert(let atom) = $0 { atom.kind } else { nil } }
                #expect(atoms.count == suggestion.edits.count && !suggestion.name.isEmpty)
                #expect(edited.tree.slot(cursor.slot)?.nodes.map(\.kind) == atoms, "\(text)")
                #expect(edited.cursor == Cursor(slot: cursor.slot, offset: atoms.count))
            }
        }
    }
}
