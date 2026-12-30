import ExpressionCore
import Keypad
import Testing

@testable import AppUI
@testable import Worksheet

/// The key `f(x)`, and the two that it offers: what each types, at any place of
/// a line, over a selection and in place of a name; against the scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct FunctionKeyTests {
    private static func press(_ names: [String], in session: Session) throws {
        for name in names { session.press(try LineTests.key(name)) }
    }

    @Test func aFunctionIsDefinedByItsKeyAndCalledOnTheNextLine() async throws {
        let session = try SessionTests.typed(["f of x"])
        #expect(session.editor.cursor == Cursor(slot: .root, offset: 2))
        #expect(session.history.depth == 1)
        try Self.press(["equals", "x", "power", "2", "execute"], in: session)
        #expect(try session.lines[0].expression.read() == FunctionExampleView.definition)
        try Self.press(["f", "brackets", "2"], in: session)
        await session.settle()
        #expect(try session.lines[1].expression.read(with: session.lines[1].names) == FunctionExampleView.call)
        #expect(session.shown.form(of: session.lines[1])?.content == (try WorksheetSessionTests.number("4")))
        #expect(try SessionTests.tree("4").read() == FunctionExampleView.answer)
        for _ in 0..<session.history.depth { session.undo() }
        #expect(session.lines[0].expression.root.nodes.isEmpty)
    }

    /// It is what the four keys that spell it type, and one step to undo.
    @Test func itTypesWhatItShowsAnywhereInALineInOneStep() throws {
        for (name, spelt) in [("f of x", "f"), ("g of x", "g"), ("h of x", "h")] {
            for before in [[], ["y", "equals"], ["2"], ["x", "plus", "fraction"], ["definite integral"]] {
                let session = try SessionTests.typed(before)
                let (lines, steps) = (session.lines, session.history.depth)
                try Self.press([name], in: session)
                #expect(session.history.depth == steps + 1, "\(before)")
                let keyed = try SessionTests.typed(before + [spelt, "brackets", "x", "close brackets"])
                #expect(session.editor.tree.hasSameContent(as: keyed.editor.tree), "\(before)")
                #expect(session.editor.cursor.offset == keyed.editor.cursor.offset, "\(before)")
                session.undo()
                #expect(session.lines.map(\.expression) == lines.map(\.expression), "\(before)")
            }
        }
    }

    @Test func overASelectionItPutsFAroundItInOneStep() throws {
        let session = try SessionTests.typed(SessionTests.squareLessOne)
        let (line, steps) = (session.lines[0].expression, session.history.depth)
        try SessionTests.selectAll(session)
        try Self.press(["f of x"], in: session)
        let around = try LineTests.typed(["f", "brackets"] + SessionTests.squareLessOne).tree
        #expect(session.lines[0].expression.hasSameContent(as: around))
        #expect(session.editor.cursor == Cursor(slot: .root, offset: 2) && session.editor.selection == nil)
        #expect(session.history.depth == steps + 1)
        session.undo()
        #expect(session.lines[0].expression == line)
    }

    /// With f defined it still types f, for the equation and for a call.
    @Test func itAlwaysTypesFAndIsNeverDim() throws {
        let session = try SessionTests.typed(["f of x", "equals", "x", "execute", "f of x", "equals", "4"])
        #expect(session.lines.map(\.sentence) == ["defines f", "equation"])
        #expect(Line.carriesOut(try LineTests.key("f of x")))
        let asking = try SessionReplacementTests.asking()
        try Self.press(["f of x"], in: asking)
        #expect(asking.editor.tree.root.nodes.count == 2)
    }
}
