import EngineInterface
import ExpressionCore
import Operations
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A function defined and called on the keypad, key by key: what the call
/// shows, how it is selected, and what its badges send.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct FunctionSessionTests {
    /// `f(x) := x²`, and then the line below it.
    static let square = [
        "letters", "f", "digits", "brackets", "x", "close brackets", "defined as", "x", "power", "2", "execute",
    ]

    @Test func aFunctionTypedIsCalledOnTheNextLine() async throws {
        let session = try SessionTests.typed(
            Self.square + ["letters", "f", "digits", "brackets", "2", "close brackets"])
        await session.settle()
        #expect(session.lines[0].state == .asTyped)
        #expect(session.shown.form(of: session.lines[1])?.content == (try WorksheetSessionTests.number("4")))
        try session.press(LineTests.key("power"))
        try session.press(LineTests.key("2"))
        await session.settle()
        #expect(session.shown.form(of: session.lines[1])?.content == (try WorksheetSessionTests.number("16")))
    }

    @Test func aNameDefinedAsAValueMultipliesTheBracketsTypedAfterIt() async throws {
        let session = try SessionTests.typed([
            "letters", "a", "digits", "defined as", "3", "execute", "letters", "a", "digits", "brackets", "2", "plus",
            "1", "close brackets",
        ])
        await session.settle()
        #expect(session.shown.form(of: session.lines[1])?.content == (try WorksheetSessionTests.number("9")))
    }

    @Test func theCallIsSelectedByWideningAndItsBadgeSendsWhatItGives() async throws {
        let asked = EngineRequest(
            operation: .factor, expression: try SessionTests.structure(#"["pow",["add","y",1],2]"#), arguments: [])
        let session = try SessionTests.typed(
            Self.square + [
                "letters", "f", "digits", "brackets", "y", "plus", "1", "close brackets", "plus", "2",
            ])
        session.tap(session.editing, at: Cursor(slot: .root, offset: 0))
        session.selectBesideCaret()
        #expect(session.editor.path.map(\.name) == ["name", "f", "line"])
        #expect(session.offers.isEmpty)
        session.select(session.editor.path[1])
        session.run(try #require(session.offers.first { $0.badge == "Factor" }))
        #expect(session.lines[2].state == .waiting(asked))
    }

    @Test func theEditedLineFollowsAChangeAboveIt() async throws {
        let session = try SessionTests.typed(
            Self.square + ["letters", "f", "digits", "brackets", "y", "close brackets"])
        session.tap(session.editing, at: Cursor(slot: .root, offset: 0))
        session.selectBesideCaret()
        session.select(try #require(session.editor.path.last))
        #expect(!session.offers.isEmpty)
        session.apply(.removeLine(session.lines[0].id))
        #expect(session.editor.selection != nil && session.offers.isEmpty)
        #expect(session.lines[0].state.sentence?.contains("define it above") == true)
    }

    @Test func aCallGoesInPlaceOfAName() async throws {
        let session = try SessionTests.typed(Self.square + ["x", "plus", "1"])
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Substitute for x" }))
        for key in ["letters", "f", "digits", "brackets", "3", "close brackets"] {
            session.press(try LineTests.key(key))
        }
        #expect(session.replacementRefusal == nil)
        session.execute()
        guard case .waiting(let request) = session.lines[2].state else {
            Issue.record("the line asks nothing")
            return
        }
        #expect(request.arguments.last == (try SessionTests.structure(#"["pow",3,2]"#)))
    }

    @Test func theVariablesPanelNamesAFunctionWithItsParameters() throws {
        let session = try SessionTests.typed(Self.square)
        let variable = try #require(session.history.present.variables[0].names.first)
        #expect(VariablesPanel.title(variable) == "f(x)")
    }
}
