import ExpressionCore
import Worksheet

/// Where the caret goes as a step is undone or redone. In most lines it stays, or
/// goes to the line's end where its place is gone, and typing goes on from there.
/// After a brace nothing can be typed, so in a line that holds a system it goes
/// back to where it was before the step, or after it for one redone.
extension Session {
    /// Notes where the caret is in the worksheet as it is now: before a key or a
    /// tool changes the edited line, and once it has.
    func keepCaret() {
        guard replacing == nil else { return }
        carets[history.depth] = (editing, editor.cursor)
        let kept = history.depthsKept
        if carets.count > 2 * History.maximumSteps { carets = carets.filter { kept.contains($0.key) } }
    }

    /// Where the caret goes in `line` as the history now has it, once it held `was`.
    func caret(in line: Worksheet::Line, after was: ExpressionTree) -> Cursor {
        guard line.expression.root.system != nil || was.root.system != nil, let kept = carets[history.depth],
            kept.line == line.id, line.expression.contains(kept.cursor)
        else { return editor.cursor }
        return kept.cursor
    }
}
