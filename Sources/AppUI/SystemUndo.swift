import SwiftUI
import Worksheet

/// The system's undo, kept to the session's history. The system's undo is
/// the window's undo manager, which a shake, a three-finger swipe and ⌘Z
/// reach.
///
/// Each step the history makes (`History.stepsMade`) is registered with the
/// manager as one action, with the history's depth once it is made: how
/// many steps there are to undo, counting those let go past the most kept.
/// The action undoes only while the history is still at that depth, and
/// registers its redo, which redoes only while it is one shallower.
/// So an action left over from a step the history let go, as when a run of
/// edits to a title ends where it began, does nothing, and none undoes
/// another step than its own.
///
/// The toolbar's Undo and Redo go through the manager, so the two stay
/// together; where the manager holds nothing for the step, or there is no
/// manager, they go to the session.
@MainActor
final class SystemUndo {
    private let session: Session
    private weak var manager: UndoManager?
    /// The steps made when the manager was last told of one.
    private var told: Int

    init(_ session: Session) {
        self.session = session
        told = session.history.stepsMade
    }

    /// Keeps to `manager`, the window's, from now on.
    func use(_ manager: UndoManager?) {
        guard manager !== self.manager else { return }
        self.manager = manager
        told = session.history.stepsMade
    }

    /// Registers each step the history has made since it was last told, in
    /// order, the latest at the history's depth now.
    func follow() {
        let made = session.history.stepsMade
        for step in told..<max(told, made) {
            register(at: session.history.depth - (made - 1 - step)) { $0.undo(at: $1) }
        }
        told = made
    }

    /// Undoes the latest step, through the manager if it holds an action
    /// for it.
    func undo() {
        let before = session.history.depth
        if let manager, manager.canUndo { manager.undo() }
        if session.history.depth == before { session.undo() }
    }

    /// Redoes the latest step undone, through the manager if it holds an
    /// action for it.
    func redo() {
        let before = session.history.depth
        if let manager, manager.canRedo { manager.redo() }
        if session.history.depth == before { session.redo() }
    }

    /// The undo of the step that left the history at `depth`.
    private func undo(at depth: Int) {
        guard session.history.depth == depth, session.canUndo else { return }
        session.undo()
        register(at: depth) { $0.redo(at: $1) }
    }

    /// The redo of the step that left the history at `depth`.
    private func redo(at depth: Int) {
        guard session.history.depth == depth - 1, session.canRedo else { return }
        session.redo()
        register(at: depth) { $0.undo(at: $1) }
    }

    /// Registers `action` with the manager, in a group of its own, to be
    /// given `level`, the depth of the step it undoes or redoes.
    private func register(at level: Int, _ action: @escaping @MainActor (SystemUndo, Int) -> Void) {
        guard let manager else { return }
        manager.beginUndoGrouping()
        manager.registerUndo(withTarget: self) { action($0, level) }
        manager.endUndoGrouping()
    }
}
