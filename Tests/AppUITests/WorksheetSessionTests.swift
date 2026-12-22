import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// The worksheet's lines are each edited in place: a tap on a line makes it
/// the one the keypad edits, `EXE` moves on or starts a new line, a change
/// to one line is worked out down the lines that use it, and Undo and Redo
/// go through the history.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct WorksheetSessionTests {
    /// The session after pressing the keys named, in turn.
    static func pressing(_ names: [String], in session: Session = Session(engine: ScriptedEngine())) throws -> Session {
        for name in names { session.press(try LineTests.key(name)) }
        return session
    }

    /// `x := 2`, `y := x + 1` and `y × 2`, a line each.
    static func threeLines() throws -> Session {
        try pressing([
            "x", "defined as", "2", "execute", "y", "defined as", "x", "plus", "1", "execute", "y", "times", "2",
        ])
    }

    static func shown(_ session: Session, _ index: Int) -> AnswerForm.Content? {
        session.shown.form(of: session.lines[index])?.content
    }

    static func number(_ text: String) throws -> AnswerForm.Content {
        .maths(try SessionTests.tree(text))
    }

    @Test func threeLinesTheFirstEditedAndTheThirdsResultChanges() async throws {
        let session = try Self.threeLines()
        await session.settle()
        #expect(session.lines.count == 3)
        #expect(Self.shown(session, 2) == (try Self.number("6")))
        let first = session.lines[0]
        session.tap(first.id, at: try #require(first.expression.places.last))
        #expect(session.editing == first.id)
        _ = try Self.pressing(["backspace", "5"], in: session)
        await session.settle()
        #expect(Self.shown(session, 1) == (try Self.number("6")))
        #expect(Self.shown(session, 2) == (try Self.number("12")))
    }

    @Test func aTapOnALineMakesItTheOneTheKeypadEditsWithTheCaretWhereItWasTapped() throws {
        let session = try Self.threeLines()
        let second = session.lines[1]
        let start = Cursor(slot: .root, offset: 0)
        session.tap(second.id, at: start)
        #expect(session.editing == second.id && session.editor.cursor == start)
        #expect(session.editor.tree == second.expression && session.editor.selection == nil)
        session.tap(second.id, at: start)
        #expect(session.editor.selection != nil)
        session.tap(LineID(99), at: start)
        #expect(session.editing == second.id)
    }

    @Test func executeMovesToTheLineAfterAndOnTheLastStartsOneButNotFromAnEmptyLine() throws {
        let session = try Self.pressing(["1", "execute", "execute"])
        #expect(session.lines.count == 2 && session.editing == session.lines[1].id)
        #expect(session.editor.tree == .empty)
        session.tap(session.lines[0].id, at: Cursor(slot: .root, offset: 0))
        session.press(try LineTests.key("execute"))
        #expect(session.editing == session.lines[1].id && session.lines.count == 2)
    }

    @Test func undoAndRedoGoThroughTheHistoryAndTheKeypadFollows() async throws {
        let session = try Self.pressing(["1", "plus", "2", "execute"])
        #expect(session.lines.count == 2 && session.canUndo && !session.canRedo)
        session.undo()
        #expect(session.lines.count == 1 && session.editing == session.lines[0].id && session.canRedo)
        #expect(session.editor.tree == session.lines[0].expression)
        session.undo()
        #expect(session.lines[0].expression.root.nodes.count == 2)
        #expect(session.editor.tree == session.lines[0].expression)
        session.redo()
        session.redo()
        await session.settle()
        #expect(session.lines.count == 2 && !session.canRedo)
        #expect(Self.shown(session, 0) == (try Self.number("3")))
        while session.canUndo { session.undo() }
        #expect(session.lines.count == 1 && session.editor.tree == .empty)
        session.undo()
        #expect(session.lines.count == 1)
    }

    @Test func theWorksheetRendersWithItsToolbar() async throws {
        let session = try Self.threeLines()
        await session.settle()
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }
}
