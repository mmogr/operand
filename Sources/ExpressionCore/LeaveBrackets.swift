extension ExpressionTree {
    /// Where the `)` key takes `cursor`: to the place just after the
    /// innermost pair of brackets around it, wherever in them it stands; or
    /// where it is, when no brackets are around it. `nil` if `cursor` names
    /// no place in the tree.
    ///
    /// It walks out through the templates around the cursor with a loop, so
    /// a cursor deep in the tree takes no more stack than one at its top.
    public func leavingBrackets(_ cursor: Cursor) -> Cursor? {
        guard contains(cursor) else { return nil }
        var slot = cursor.slot
        while case .slot(_, let id) = slot, let location = location(of: id) {
            if case .brackets = node(at: location)?.kind {
                return Cursor(slot: location.slot, offset: location.offset + 1)
            }
            slot = location.slot
        }
        return cursor
    }
}
