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
/// While what goes in place of a name is filled in (`Session.replacing`), the
/// manager holds one action more, on top, which closes that and touches no
/// step, and nothing to redo. Its actions are then laid out afresh from the
/// history, and again once it is closed, so the steps to undo and to redo
/// are there as they were.
///
/// The toolbar's Undo and Redo go through the manager, so the two stay
/// together; where the manager holds nothing for the step, or there is no
/// manager, they go to the session.
@MainActor
final class SystemUndo {
    private let session: Session
    private weak var manager: UndoManager?
    /// The steps made when the manager was last told of one.
    private var told = 0
    /// Whether the manager holds the action that closes what is filled in.
    private var holdsReplacement = false
    /// Whether the manager's undo is only moving actions to its redo.
    private var isLayingOut = false

    /// Reads nothing of `session`: it is made while a view's body runs, which
    /// would run again at each step.
    init(_ session: Session) {
        self.session = session
    }

    /// Keeps to `manager`, the window's, from now on.
    func use(_ manager: UndoManager?) {
        guard manager !== self.manager else { return }
        self.manager = manager
        told = session.history.stepsMade
        holdsReplacement = false
        follow()
    }

    /// Registers each step the history has made since it was last told, in
    /// order, the latest at the history's depth now; or lays the manager's
    /// actions out afresh when a replacement is asked for, or was.
    func follow() {
        if holdsReplacement || session.replacing != nil { return layOut() }
        let made = session.history.stepsMade
        for step in told..<max(told, made) {
            register(at: session.history.depth - (made - 1 - step)) { $0.undo(at: $1) }
        }
        told = made
    }

    /// Undoes the latest step, through the manager if it holds an action
    /// for it, or closes what is filled in.
    func undo() {
        if session.replacing != nil {
            session.undo()
            return follow()
        }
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

    /// Gives the manager one action for each step the history keeps, those
    /// undone to redo; or, while a replacement is filled in, those to undo
    /// and the action that closes it. Actions of others stay.
    private func layOut() {
        told = session.history.stepsMade
        holdsReplacement = session.replacing != nil
        guard let manager else { return }
        manager.removeAllActions(withTarget: self)
        // Each action is a group of its own, though all come in one event.
        let groupsByEvent = manager.groupsByEvent
        manager.groupsByEvent = false
        defer { manager.groupsByEvent = groupsByEvent }
        let (kept, depth) = (session.history.depthsKept, session.history.depth)
        for level in kept where level <= depth || !holdsReplacement { register(at: level) { $0.undo(at: $1) } }
        if holdsReplacement {
            register(at: depth) { system, _ in system.session.cancelReplacement() }
        } else {
            isLayingOut = true
            for _ in (depth + 1)..<kept.upperBound { manager.undo() }
            isLayingOut = false
        }
    }

    /// The undo of the step that left the history at `depth`.
    private func undo(at depth: Int) {
        if isLayingOut { return register(at: depth) { $0.redo(at: $1) } }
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
