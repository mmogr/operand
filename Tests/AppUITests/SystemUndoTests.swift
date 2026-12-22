import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// The system's undo, the undo manager a shake, a three-finger swipe and ⌘Z
/// reach, goes through the session's history step by step, as the
/// toolbar's Undo and Redo do, and the two stay together.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SystemUndoTests {
    /// The system undo of `session`, kept to a manager of its own, as the
    /// window's is in the app.
    static func kept(_ session: Session) -> (SystemUndo, UndoManager) {
        let undo = SystemUndo(session)
        let manager = UndoManager()
        manager.groupsByEvent = false
        undo.use(manager)
        return (undo, manager)
    }

    /// Presses the keys named, telling the system undo of each step, as the
    /// view does.
    static func press(_ names: [String], _ session: Session, _ undo: SystemUndo) throws {
        for name in names {
            session.press(try LineTests.key(name))
            undo.follow()
        }
    }

    @Test func theSystemsUndoAndRedoGoThroughTheHistoryStepByStep() throws {
        let session = Session(engine: ScriptedEngine())
        let (undo, manager) = Self.kept(session)
        try Self.press(["1", "plus", "2"], session, undo)
        let typed = session.lines[0].expression
        #expect(manager.canUndo && !manager.canRedo)
        manager.undo()
        #expect(session.lines[0].expression.root.nodes.count == 2 && session.canRedo && manager.canRedo)
        manager.redo()
        #expect(session.lines[0].expression == typed && !session.canRedo && !manager.canRedo)
        while manager.canUndo { manager.undo() }
        #expect(!session.canUndo && session.editor.tree == .empty)
        while manager.canRedo { manager.redo() }
        #expect(session.lines[0].expression == typed && !session.canRedo)
    }

    @Test func theToolbarGoesThroughTheManagerSoTheTwoStayTogether() throws {
        let session = Session(engine: ScriptedEngine())
        let (undo, manager) = Self.kept(session)
        try Self.press(["1", "plus", "2"], session, undo)
        undo.undo()
        #expect(session.canRedo && manager.canRedo)
        manager.redo()
        #expect(!session.canRedo && !manager.canRedo)
        undo.undo()
        try Self.press(["3"], session, undo)
        #expect(!session.canRedo && !manager.canRedo)
        undo.undo()
        undo.redo()
        #expect(session.lines[0].expression == session.editor.tree && !manager.canRedo)
    }

    @Test func anActionLeftFromAStepTheHistoryLetGoUndoesNoOtherStep() throws {
        let session = Session(engine: ScriptedEngine())
        let (undo, manager) = Self.kept(session)
        try Self.press(["1", "section divider"], session, undo)
        let second = session.history.present.sections[1].id
        for title in ["A", ""] {
            session.retitle(second, title)
            undo.follow()
        }
        #expect(session.history.depth == 2)
        manager.undo()
        #expect(session.history.present.sections.count == 2 && session.history.depth == 2)
        undo.undo()
        #expect(session.history.present.sections.count == 1 && session.history.depth == 1)
    }

    @Test func withNoManagerTheToolbarGoesToTheSession() throws {
        let session = Session(engine: ScriptedEngine())
        let undo = SystemUndo(session)
        session.press(try LineTests.key("1"))
        undo.follow()
        undo.undo()
        #expect(session.editor.tree == .empty && session.canRedo)
        undo.redo()
        #expect(!session.canRedo && session.canUndo)
    }

    @Test func pastTheMostStepsKeptEachActionStillUndoesOnlyItsOwnStep() throws {
        let session = Session(engine: ScriptedEngine())
        let (undo, manager) = Self.kept(session)
        try Self.press(Array(repeating: "1", count: History.maximumSteps + 1), session, undo)
        #expect(session.history.depth == History.maximumSteps + 1)
        while manager.canUndo { manager.undo() }
        #expect(!session.canUndo && session.history.depth == 1)
        #expect(session.lines[0].expression.root.nodes.count == 1)
        while manager.canRedo { manager.redo() }
        #expect(session.history.depth == History.maximumSteps + 1 && !session.canRedo)
    }

    @Test func twoStepsMadeBeforeOneFollowAreEachRegistered() throws {
        let session = Session(engine: ScriptedEngine())
        let (undo, manager) = Self.kept(session)
        session.press(try LineTests.key("1"))
        session.press(try LineTests.key("2"))
        undo.follow()
        manager.undo()
        #expect(session.lines[0].expression.root.nodes.count == 1)
        manager.undo()
        #expect(session.editor.tree == .empty && !manager.canUndo)
    }
}
