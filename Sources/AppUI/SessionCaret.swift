import ExpressionCore
import Worksheet

/// Where the caret goes as a step is undone or redone: to where it was just before
/// the step was made, or just after. So the next key types where the one that was
/// undone did, in the line that did it, whichever is edited since.
extension Session {
    /// A place of the caret: a line, and where in it.
    typealias Caret = (line: LineID, cursor: Cursor)

    /// Does `work`, which can make a step of the history, and keeps where the caret was
    /// before it and is after it. Work within that is part of it. What is typed in
    /// place of a name is no line, so the caret is then where it was in the line acted
    /// on.
    func step(_ work: () -> Void) {
        guard !isStepping else { return work() }
        isStepping = true
        defer { isStepping = false }
        let (made, before) = (history.stepsMade, caret)
        work()
        guard history.stepsMade != made else { return }
        let kept = history.depthsKept
        carets = carets.filter { kept.contains($0.key) }
        carets[history.depth] = (before, caret)
    }

    /// Where the caret is now, or was as a replacement was asked for.
    var caret: Caret { (editing, lineEditor.cursor) }
}
