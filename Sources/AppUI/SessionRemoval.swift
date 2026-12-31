import ExpressionCore
import Worksheet

/// Taking lines away on the session: the line the keypad edits emptied by a
/// press held on backspace, a line removed by backspace on it once it is
/// empty or by Delete, and the worksheet cleared. Each is one step to undo.
extension Session {
    /// Whether backspace removes the line the keypad edits: it is empty and
    /// is not the only one. In place of a name backspace removes no line.
    var removesLine: Bool {
        replacing == nil && editor.tree.root.nodes.isEmpty && history.present.canRemove(editing)
    }

    /// A press held on backspace: what the keypad edits is emptied, a line
    /// or what goes in place of a name. On an empty line it does what a tap
    /// does.
    public func emptyLine() {
        guard !editor.tree.root.nodes.isEmpty else { return press(.edit(.backspace)) }
        step {
            editor = Line(editing: .empty, face: editor.face, names: editor.names)
            commit()
        }
        folding.reveal(editing, in: history.present)
    }

    /// Whether the bubble beside the line shows Delete: the whole of the line
    /// is selected.
    public var offersDelete: Bool {
        guard replacing == nil, let selection = editor.selection else { return false }
        return selection == editor.path.last?.selection
    }

    /// Removes the line `id`. When it is the one the keypad edits, the keypad
    /// goes to the end of the line before it, or to the start of the one after
    /// when it was the first.
    public func delete(_ id: LineID) {
        guard history.present.canRemove(id) else { return }
        cancelReplacement()
        let next = history.present.neighbour(of: id)
        step {
            apply(.removeLine(id))
            guard history.present.line(id) == nil, id == editing else { return }
            if let next {
                edit(next.id, at: next.isBefore ? nil : Cursor(slot: .root, offset: 0))
            } else if let line = lines.last {
                edit(line.id)
            }
            folding.reveal(editing, in: history.present)
        }
    }

    /// Clears the worksheet: one empty line is left, which the keypad edits.
    public func clear() {
        guard history.present.canClear else { return }
        cancelReplacement()
        step {
            apply(.clear)
            if let line = lines.last { edit(line.id) }
        }
    }

    /// What is asked before the worksheet is cleared, as undo does not
    /// outlast the app being closed.
    var clearingQuestion: String {
        let count = history.present.lineCount
        return count == 1 ? "This removes 1 line." : "This removes \(count) lines."
    }
}
