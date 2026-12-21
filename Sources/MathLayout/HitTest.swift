import ExpressionCore

/// Hit testing, and the frames of a tree's slots and nodes, for drawing the
/// cursor and the selection and for keeping them off the fold.
extension Layout {
    /// The caret of the place `cursor` names, or `nil` if it names no place
    /// in the tree laid out.
    public func caret(at cursor: Cursor) -> Caret? {
        caretIndex[cursor].map { places[$0].caret }
    }

    /// The place nearest `point`: the place whose caret is nearest it, so
    /// a point in a slot's row maps to a place in that row, and a point in
    /// no box to the nearest place. Of two carets as near, as where one
    /// slot ends and the next starts at one x, the one whose middle is
    /// nearer is taken, and then the one listed first.
    public func cursor(nearest point: Point) -> Cursor {
        var best = places[0]
        var nearest = (best.caret.distanceSquared(to: point), best.caret.middleDistanceSquared(to: point))
        for place in places.dropFirst() {
            let distance = (place.caret.distanceSquared(to: point), place.caret.middleDistanceSquared(to: point))
            if distance.0 < nearest.0 - 1e-12 || (distance.0 <= nearest.0 + 1e-12 && distance.1 < nearest.1 - 1e-12) {
                best = place
                nearest = (min(nearest.0, distance.0), distance.1)
            }
        }
        return best.cursor
    }

    /// The frame of the node with identity `node`, or `nil` if the tree laid
    /// out has none.
    public func frame(of node: NodeID) -> Rect? {
        boxIndex[.node(node)].map { boxes[$0].frame }
    }

    /// The frame of the slot `slot` names, or `nil` if the tree laid out has
    /// none.
    public func frame(of slot: SlotReference) -> Rect? {
        boxIndex[.slot(slot)].map { boxes[$0].frame }
    }
}
