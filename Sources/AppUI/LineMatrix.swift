import ExpressionCore

/// Building a matrix or a system by touch: with nothing selected and the cursor in
/// a matrix or in a row of a system, the button at the line's end shows the matrix edits that can be made
/// there (`ExpressionTree.matrixEdits(at:)`), and a tap makes one. They do not
/// come by themselves, as they would cover a line all the while a matrix is
/// filled in. They go as the cursor moves, but for an edit, which leaves them
/// for the next.
extension Line {
    /// The button at the line's end: shows the edits of the matrix the cursor is
    /// in, or puts them away again, and with it in none selects the line.
    public mutating func openTools() {
        if matrixEdits.isEmpty { selectLine() } else { showsMatrixEdits.toggle() }
    }

    /// The matrix edits for the cursor's place, which are those of its rows in a
    /// system; none with something selected, or outside both.
    public var matrixEdits: [MatrixEdit] {
        selection == nil ? tree.matrixEdits(at: cursor) : []
    }

    /// Makes `edit` at the cursor, if the line offers it.
    public mutating func apply(_ edit: MatrixEdit) {
        guard matrixEdits.contains(edit), let edited = try? tree.applying(edit, at: cursor) else { return }
        tree = edited.tree
        cursor = edited.cursor
        showsMatrixEdits = true
    }
}
