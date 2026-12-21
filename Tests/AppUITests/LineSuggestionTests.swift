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

    /// A chip's text is the atom as the line draws it, which layout keeps
    /// apart from the suggestions.
    @Test func eachSuggestionsTextIsWhatTheLineDraws() throws {
        for keys in [["definite integral"], ["integral", "next slot"], ["derivative"]] {
            let line = try LineTests.typed(keys)
            #expect(!line.suggestions.isEmpty)
            for suggestion in line.suggestions {
                let drawn = try #require(suggestion.atom.kind.atomText)
                #expect(drawn.0 == suggestion.text)
            }
        }
    }
}
