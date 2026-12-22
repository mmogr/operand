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

    /// A session kept to `manager`, as the window's is, with three steps to
    /// undo and one to redo, and what goes in place of `x` asked for.
    private static func asking(_ manager: UndoManager) throws -> (Session, SystemUndo) {
        let session = Session(engine: ScriptedEngine())
        let undo = SystemUndo(session)
        manager.groupsByEvent = false
        undo.use(manager)
        try press(["x", "plus", "1", "2"], session, undo)
        manager.undo()
        try ask(session)
        undo.follow()
        return (session, undo)
    }

    private static func ask(_ session: Session) throws {
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.replacing != nil }))
    }

    @Test func theSystemsUndoClosesWhatIsFilledInAndLeavesEveryStepToUndoAndRedo() throws {
        for isTheToolbar in [false, true] {
            let manager = UndoManager()
            let (session, undo) = try Self.asking(manager)
            let history = session.history
            manager.groupsByEvent = true
            #expect(manager.canUndo && !manager.canRedo)
            manager.redo()
            undo.redo()
            #expect(session.replacing != nil && session.history == history)
            if isTheToolbar { undo.undo() } else { manager.undo() }
            undo.follow()
            #expect(session.replacing == nil && session.history == history && manager.groupsByEvent)
            #expect(manager.canUndo && manager.canRedo)
            manager.groupsByEvent = false
            manager.redo()
            #expect(session.history.depth == history.depth + 1 && !manager.canRedo)
            var steps = 0
            while manager.canUndo {
                manager.undo()
                steps += 1
            }
            #expect(steps == 4 && session.history.depth == 0)
            while manager.canRedo { manager.redo() }
            #expect(session.history.depth == 4)
        }
    }

    @Test func whatClosesWhatIsFilledInOtherwiseLeavesNoActionOfIt() throws {
        let manager = UndoManager()
        let (cancelled, first) = try Self.asking(manager)
        cancelled.cancelReplacement()
        first.follow()
        manager.redo()
        #expect(cancelled.history.depth == 4)
        manager.undo()
        manager.undo()
        #expect(cancelled.history.depth == 2)
        // A line added is a step of its own, on top of the others.
        let held = UndoManager()
        let (session, undo) = try Self.asking(held)
        try Self.press(["2", "execute"], session, undo)
        #expect(session.lines.count == 2 && session.history.depth == 4 && !held.canRedo)
        held.undo()
        #expect(session.lines.count == 1 && session.history.depth == 3)
        held.redo()
        #expect(session.lines.count == 2)
    }

    @Test func aStepMadeWhileItIsFilledInIsBeneathIt() throws {
        let manager = UndoManager()
        let (session, undo) = try Self.asking(manager)
        session.retitle(session.history.present.sections[0].id, "A")
        undo.follow()
        manager.undo()
        undo.follow()
        #expect(session.replacing == nil && session.history.present.sections[0].title == "A")
        manager.undo()
        #expect(session.history.present.sections[0].title.isEmpty)
    }

    @Test func aWorksheetJustOpenedHasNothingToUndoButWhatIsFilledIn() throws {
        let typed = try SessionTests.typed(["x", "plus", "1"])
        let session = Session(Opening(typed.history.present), engine: ScriptedEngine(), saving: UnsavedWorksheet())
        let (undo, manager) = Self.kept(session)
        try Self.ask(session)
        undo.follow()
        manager.undo()
        undo.follow()
        #expect(session.replacing == nil && !session.canUndo && !manager.canUndo && !manager.canRedo)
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
