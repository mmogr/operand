import ExpressionCore

/// Selecting by touch. A double tap, or a long press, on a part of the line
/// selects the node there; a drag across the line selects the run from where it
/// began to where it is (`ExpressionTree.span(from:to:)`); and the button at
/// the line's end selects the whole line. With a selection, each further tap
/// inside it widens it by one level (`ExpressionTree.widening(_:)`) until it is
/// the line's own row, where a tap where the caret is leaves it; any other tap
/// clears it and puts the cursor at its place. A tap where the cursor already
/// is selects the node there too, as a second tap in the same place, but not
/// when Plot put it there (`endSelection()`). The levels are those
/// `ExpressionTree.path(from:)` gives, from the node first selected out to the
/// line's own row, and a tap on one of their names selects that level.
extension Line {
    /// The line after a tap whose nearest place is `place`.
    public mutating func tap(_ place: Cursor) {
        guard tree.contains(place) else { return }
        if selection == nil, nextTapPlacesCaret {
            cursor = place
        } else if let selection, tree.holds(selection, place), tree.widening(selection, with: names) != selection {
            self.selection = tree.widening(selection, with: names)
        } else if selection != nil, place == cursor {
            return
        } else if selection == nil, place == cursor {
            selectBesideCaret()
        } else {
            clearSelection()
            cursor = place
        }
    }

    /// The line after a double tap, or a long press, whose nearest place is
    /// `place`: the caret goes there, and the node beside it is selected.
    public mutating func doubleTap(_ place: Cursor) {
        guard tree.contains(place) else { return }
        cursor = place
        selectBesideCaret()
    }

    /// The line while a drag runs from the place nearest where it began,
    /// `start`, to the place nearest where it is, `end`: the run between
    /// them is selected, and the caret is at `end`. A drag that spans
    /// nothing selects nothing.
    public mutating func drag(from start: Cursor, to end: Cursor) {
        guard tree.contains(end) else { return }
        cursor = end
        guard let span = tree.span(from: start, to: end) else { return clearSelection() }
        path = tree.path(from: span, with: names)
        selection = path.first?.selection
    }

    /// Whether the line has the button at its end: with nothing selected, in a
    /// line that holds something.
    public var offersTools: Bool {
        selection == nil && !tree.root.nodes.isEmpty
    }

    /// Selects the node beside the caret: the one before it, or else the
    /// one after it.
    mutating func selectBesideCaret() {
        path = tree.path(from: cursor, with: names)
        selection = path.first?.selection
    }

    /// Selects the whole line. The levels are those from the node beside the
    /// caret, so that a tap on one narrows the selection to it.
    public mutating func selectLine() {
        path = tree.path(from: cursor, with: names)
        selection = path.last?.selection
    }

    /// Selects `level`, one of the levels of the path.
    public mutating func select(_ level: SelectionLevel) {
        if path.contains(level) { selection = level.selection }
    }

    /// Takes `names` as what the definitions above the line give each name,
    /// and finds the levels of the selection again with them.
    mutating func take(names: [Name: NameMeaning]) {
        guard names != self.names else { return }
        self.names = names
        if let narrowest = path.first { path = tree.path(from: narrowest.selection, with: names) }
        if let selection, !path.contains(where: { $0.selection == selection }) {
            self.selection = path.first?.selection
        }
    }

    /// Ends the selection, with the caret at the line's end. The next tap
    /// places the caret, so no key after it replaces what was selected.
    mutating func endSelection() {
        clearSelection()
        cursor = tree.places.last ?? cursor
        nextTapPlacesCaret = true
    }

    mutating func clearSelection() {
        selection = nil
        path = []
    }
}
