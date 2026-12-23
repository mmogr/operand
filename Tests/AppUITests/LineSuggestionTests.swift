import Testing

@testable import AppUI
@testable import ExpressionCore
@testable import MathLayout

/// With nothing selected, the context row offers the suggestions for the
/// empty slot the cursor is in, and one tap types a suggestion there.
struct LineSuggestionTests {
    @Test func oneTapOnASuggestionFillsAnIntegralsVariableSlot() throws {
        var line = try LineTests.typed(["integral", "y", "power", "2", "next slot", "next slot"])
        guard case .slot(.variable, let integral) = line.cursor.slot else {
            Issue.record("not in the variable slot")
            return
        }
        #expect(line.suggestions.map(\.text) == ["y"])
        line.choose(try #require(line.suggestions.first))
        guard case .integral(_, _, let variable) = line.tree.root.nodes.first?.kind else {
            Issue.record("no integral")
            return
        }
        #expect(variable.nodes.map(\.kind) == [.name(Name("y")!)])
        #expect(line.cursor == Cursor(slot: .slot(.variable, template: integral), offset: 1))
        #expect(line.suggestions.isEmpty)
    }

    @Test func aLimitOfIntegrationIsOfferedZeroOneAndInfinityAndTakesOne() throws {
        var line = try LineTests.typed(["definite integral", "0", "next slot"])
        #expect(line.suggestions.map(\.text) == ["0", "1", "∞"])
        line.choose(try #require(line.suggestions.last))
        guard case .integral(let limits, _, _) = line.tree.root.nodes.first?.kind else {
            Issue.record("no integral")
            return
        }
        #expect(limits?.upper.nodes.map(\.kind) == [.constant(.infinity)])
    }

    @Test func aSelectionHidesTheSuggestionsAndOneNotOfferedIsNotTyped() throws {
        var line = try LineTests.typed(["definite integral"])
        let offered = try #require(line.suggestions.first)
        line.tap(line.cursor)
        #expect(line.selection != nil && line.suggestions.isEmpty)
        let before = line.tree
        line.choose(offered)
        #expect(line.tree == before)
        var typed = try LineTests.typed(["1"])
        typed.choose(offered)
        #expect(typed.tree.root.nodes.count == 1)
    }

    /// The sum of 1/k² to infinity and the limit of 1/x at 0 from the right,
    /// each slot that has a suggestion filled by one tap.
    @Test func aSumToInfinityAndALimitFromTheRightAreFilledByTaps() throws {
        var sum = try LineTests.typed(["sum"])
        for text in ["k", "1", "∞"] {
            sum.choose(try #require(sum.suggestions.first { $0.text == text }))
            sum.press(.keypad(.nextSlot))
        }
        for key in ["fraction", "1", "next slot", "k", "power", "2"] { sum.press(try LineTests.key(key)) }
        #expect(sum.tree.spokenForm().hasPrefix("the sum from k equals 1 to infinity of"))
        var limit = try LineTests.typed(["limit"])
        limit.choose(try #require(limit.suggestions.first))
        limit.press(.keypad(.nextSlot))
        for text in ["0", "□⁺"] { limit.choose(try #require(limit.suggestions.first { $0.text == text })) }
        limit.press(.keypad(.nextSlot))
        for key in ["fraction", "1", "next slot", "x"] { limit.press(try LineTests.key(key)) }
        #expect(limit.tree.spokenForm().hasPrefix("the limit as x approaches 0 from the right of"))
    }

    /// −∞ is typed by one tap, and one Undo takes all of it away.
    @MainActor @Test func aSuggestionOfTwoAtomsIsOneStepOfUndo() throws {
        let session = try SessionTests.typed(["limit", "x", "next slot"])
        let before = session.lineEditor.tree
        session.choose(try #require(session.editor.suggestions.first { $0.text == "−∞" }))
        let target = try #require(session.lineEditor.tree.slot(session.editor.cursor.slot))
        #expect(target.nodes.map(\.kind) == [.minus, .constant(.infinity)])
        session.undo()
        #expect(session.lineEditor.tree == before)
    }

    /// A chip's text is what it types as the line draws it, which layout keeps
    /// apart from the suggestions.
    @Test func eachSuggestionsTextIsWhatTheLineDraws() throws {
        for keys in [
            ["definite integral"], ["integral", "next slot"], ["derivative"], ["sum"], ["sum", "k", "next slot"],
            ["product"], ["limit"], ["limit", "x", "next slot"],
        ] {
            let line = try LineTests.typed(keys)
            #expect(!line.suggestions.isEmpty)
            for suggestion in line.suggestions {
                var chosen = line
                chosen.choose(suggestion)
                let typed = try #require(chosen.tree.slot(chosen.cursor.slot)).nodes
                #expect(try typed.map { try #require($0.kind.atomText).0 }.joined() == suggestion.text)
            }
        }
    }
}
