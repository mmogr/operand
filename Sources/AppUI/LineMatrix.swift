import ExpressionCore

/// Building a matrix by touch: with nothing selected and the cursor in a
/// matrix, the context row offers the matrix edits that can be made there
/// (`ExpressionTree.matrixEdits(at:)`), and a tap makes one.
extension Line {
    /// The matrix edits for the cursor's place; none while a selection's
    /// path fills the context row, or outside a matrix.
    public var matrixEdits: [MatrixEdit] {
        selection == nil ? tree.matrixEdits(at: cursor) : []
    }

    /// Makes `edit` at the cursor, if the line offers it.
    public mutating func apply(_ edit: MatrixEdit) {
        guard matrixEdits.contains(edit), let edited = try? tree.applying(edit, at: cursor) else { return }
        tree = edited.tree
        cursor = edited.cursor
    }
}
