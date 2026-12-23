import ExpressionCore
import Worksheet

/// Filling in what goes in place of a name, for a badge that asks for it,
/// as "Substitute for x". While it is asked for, the keypad edits it, in the
/// editor every line is edited in, and the line acted on is set aside as it
/// was, its selection with it. It is the session's and not the worksheet's:
/// what is typed is no step to undo and is not saved.
///
/// `EXE` adds the line, as any badge does, once what is typed can go there
/// (`Replacement.read(_:)`). Cancel, a touch on any line and an undo each
/// close it and add nothing, and that undo takes no step of the worksheet
/// back. A redo does nothing while it is open. Folding a section, a title
/// edited, an answer turned and an answer that comes leave it open.
extension Session {
    /// What is asked for, and the editor of the line acted on, set aside.
    public struct Replacing {
        public let replacement: Replacement
        public let line: Line
    }

    /// The editor of the line `editing`, whether the keypad edits it or it
    /// is set aside.
    public var lineEditor: Line { replacing?.line ?? editor }

    /// Why what is typed cannot go in place of the name, or `nil` when it
    /// can, when nothing is typed, and when nothing is asked for.
    public var replacementRefusal: LineError? {
        guard replacing != nil else { return nil }
        do throws(LineError) {
            _ = try Replacement.read(editor.tree, with: editor.names)
            return nil
        } catch {
            return error
        }
    }

    /// Asks for `replacement`: the keypad edits an empty slot. A drag of a
    /// slider ends, as it would type into the line set aside.
    func ask(for replacement: Replacement) {
        endSliding()
        replacing = Replacing(replacement: replacement, line: editor)
        editor = Line(editing: .empty, face: editor.face, names: editor.names)
    }

    /// Closes what is asked for, if anything is, and adds nothing: the
    /// keypad edits the line acted on, as it was.
    public func cancelReplacement() {
        guard let line = replacing?.line else { return }
        replacing = nil
        editor = line
        editor.take(names: namesAbove)
    }

    /// Adds the line the operation makes with what is typed, and closes
    /// what was asked for; nothing while what is typed is empty or cannot
    /// go in place of the name.
    func fillReplacement() {
        guard let asked = replacing?.replacement, let typed = try? Replacement.read(editor.tree, with: editor.names),
            let change = try? history.present.operating(
                asked.offer, replacement: typed, on: asked.selection, in: asked.source)
        else { return }
        cancelReplacement()
        apply(change)
    }

    /// A tap in the slot being filled, nearest `place`.
    public func tapReplacement(at place: Cursor) { editor.tap(place) }

    /// A double tap, or a long press, in the slot being filled.
    public func doubleTapReplacement(at place: Cursor) { editor.doubleTap(place) }

    /// A drag across the slot being filled.
    public func dragReplacement(from start: Cursor, to end: Cursor) { editor.drag(from: start, to: end) }
}
