import ExpressionCore

/// Selecting by touch, as the spec's editor has it: a tap where the cursor
/// already is selects the node there, each further tap there widens the
/// selection by one level (`ExpressionTree.widening(_:)`), and a tap
/// anywhere else clears the selection and puts the cursor at its place.
/// The levels are those `ExpressionTree.path(from:)` gives, from the node
/// first selected out to the line's own row, and a tap on one of their
/// chips selects that level.
extension Line {
    /// The line after a tap whose nearest place is `place`.
    public mutating func tap(_ place: Cursor) {
        guard tree.contains(place) else { return }
        guard place == cursor else {
            clearSelection()
            cursor = place
            return
        }
        if let selection {
            self.selection = tree.widening(selection)
        } else {
            path = tree.path(from: cursor)
            selection = path.first?.selection
        }
    }

    /// Selects `level`, one of the levels of the path.
    public mutating func select(_ level: SelectionLevel) {
        if path.contains(level) { selection = level.selection }
    }

    mutating func clearSelection() {
        selection = nil
        path = []
    }
}
