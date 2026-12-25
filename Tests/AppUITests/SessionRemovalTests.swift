import ExpressionCore
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// The line edited is emptied by a hold on backspace, a line removed by
/// backspace once it is empty and by Delete, and the worksheet cleared:
/// each one step to undo.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SessionRemovalTests {
    /// `2`, `x + 1` and `7`, a line each, with the last edited.
    private static func threeLines() throws -> Session {
        try WorksheetSessionTests.pressing(["2", "execute", "x", "plus", "1", "execute", "7"])
    }

    private static func press(_ names: [String], in session: Session) throws {
        _ = try WorksheetSessionTests.pressing(names, in: session)
    }

    @Test func aHoldOnBackspaceEmptiesTheLineInOneStepAndLeavesIt() throws {
        let session = try Self.threeLines()
        session.tap(session.lines[1].id, at: Cursor(slot: .root, offset: 1))
        let (before, depth) = (session.history.present.sections, session.history.depth)
        session.emptyLine()
        #expect(session.lines.count == 3 && session.lines[1].expression == .empty && session.editor.tree == .empty)
        #expect(session.editing == session.lines[1].id && session.history.depth == depth + 1)
        try Self.press(["9"], in: session)
        #expect(session.lines[1].expression.spokenForm() == "9")
        session.undo()
        session.undo()
        #expect(session.history.present.sections == before)
    }

    @Test func aHoldOnAnEmptyLineRemovesItAsATapDoes() throws {
        let session = try Self.threeLines()
        session.emptyLine()
        session.emptyLine()
        #expect(session.lines.count == 2 && session.editing == session.lines[1].id)
    }

    @Test func backspaceOnAnEmptyLineRemovesItAndTheCaretIsAtTheEndOfTheLineBefore() throws {
        let session = try Self.threeLines()
        try Self.press(["backspace"], in: session)
        #expect(session.lines.count == 3)
        let (before, depth) = (session.history.present.sections, session.history.depth)
        try Self.press(["backspace"], in: session)
        #expect(session.lines.count == 2 && session.history.depth == depth + 1)
        #expect(session.editing == session.lines[1].id && session.editor.cursor == Cursor(slot: .root, offset: 3))
        session.undo()
        #expect(session.history.present.sections == before)
    }

    @Test func backspaceOnTheFirstLineGoesToTheStartOfTheNextAndOnTheOnlyOneDoesNothing() throws {
        let session = try Self.threeLines()
        session.tap(session.lines[0].id, at: Cursor(slot: .root, offset: 1))
        try Self.press(["backspace", "backspace"], in: session)
        #expect(session.lines.count == 2 && session.editing == session.lines[0].id)
        #expect(session.editor.cursor == Cursor(slot: .root, offset: 0))
        let one = try WorksheetSessionTests.pressing(["2"])
        try Self.press(["backspace"], in: one)
        let depth = one.history.depth
        try Self.press(["backspace"], in: one)
        one.emptyLine()
        #expect(one.lines.count == 1 && one.history.depth == depth)
    }

    @Test func deleteIsOfferedOnAWholeLineAndRemovesIt() throws {
        let session = try Self.threeLines()
        session.tap(session.lines[1].id, at: Cursor(slot: .root, offset: 1))
        #expect(!session.offersDelete)
        session.doubleTap(session.editing, at: Cursor(slot: .root, offset: 1))
        #expect(session.editor.path.count > 1 && !session.offersDelete)
        session.selectLine()
        #expect(session.offersDelete)
        let (before, editing) = (session.history.present.sections, session.editing)
        session.delete(editing)
        #expect(session.lines.map { $0.expression.spokenForm() } == ["2", "7"] && !session.offersDelete)
        session.undo()
        #expect(session.history.present.sections == before)
    }

    /// As VoiceOver's action on a line does.
    @Test func aLineThatIsNotEditedIsDeletedAndTheKeypadStaysWhereItWas() throws {
        let session = try Self.threeLines()
        session.tap(session.lines[2].id, at: Cursor(slot: .root, offset: 0))
        let editing = session.editing
        session.delete(session.lines[0].id)
        #expect(session.lines.count == 2 && session.editing == editing)
        #expect(session.editor.cursor == Cursor(slot: .root, offset: 0))
    }

    @Test func theOnlyLineUnderADividerTakesItAndTheKeypadGoesAbove() throws {
        let session = try SectionsSessionTests.divided()
        session.emptyLine()
        #expect(session.history.present.sections.count == 2)
        try Self.press(["backspace"], in: session)
        #expect(session.history.present.sections.count == 1 && session.editing == session.lines[0].id)
        session.undo()
        #expect(session.history.present.sections.count == 2)
    }

    /// The slot is emptied, and no line is removed while it is.
    @Test func inPlaceOfANameAHoldEmptiesWhatIsTypedAndNoLineGoes() throws {
        let session = try Self.threeLines()
        session.tap(session.lines[1].id, at: Cursor(slot: .root, offset: 1))
        session.openTools()
        session.select(try #require(session.editor.path.last))
        session.run(try #require(session.offers.first { $0.badge == "Substitute for x" }))
        let before = session.history
        try Self.press(["4", "plus"], in: session)
        #expect(!session.offersDelete)
        session.emptyLine()
        #expect(session.editor.tree == .empty && session.replacing != nil)
        try Self.press(["backspace"], in: session)
        session.emptyLine()
        #expect(session.history == before && session.replacing != nil)
    }

    @Test func theWorksheetClearedIsSavedAsOneEmptyLineAndAnUndoSavesItAsItWas() async throws {
        let store = MemoryStore()
        let session = Session(.started, engine: ScriptedEngine(), saving: store)
        try Self.press(["2", "execute", "section divider", "7", "execute", "8"], in: session)
        await session.settle()
        let (before, depth) = (session.history.present.sections, session.history.depth)
        #expect(session.clearingQuestion == "This removes 3 lines.")
        session.clear()
        #expect(session.lines.map(\.expression) == [.empty] && session.editing == session.lines[0].id)
        #expect(session.history.depth == depth + 1 && session.editor.tree == .empty)
        session.clear()
        #expect(session.history.depth == depth + 1 && session.clearingQuestion == "This removes 1 line.")
        await session.settle()
        let opened = try await store.opening().worksheet
        #expect(opened.sections.count == 1 && opened.sections[0].lines.map(\.expression) == [.empty])
        session.undo()
        #expect(session.history.present.sections == before)
        await session.settle()
        #expect(try await store.opening().worksheet.sections.map(\.lines.count) == [1, 2])
    }
}
