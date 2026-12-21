extension ExpressionTree {
    /// Every place a cursor can be in the tree, in the order a person reads
    /// them: along each row, and at a template, into each of its slots in
    /// turn before going on past it. The place before a template and the
    /// place at the start of its first slot are two places, so one move takes
    /// the cursor into a template and one takes it out.
    public var places: [Cursor] {
        var places: [Cursor] = []
        root.collectPlaces(in: .root, into: &places)
        return places
    }

    /// Whether the cursor names a place in this tree.
    public func contains(_ cursor: Cursor) -> Bool {
        guard let slot = slot(cursor.slot) else { return false }
        return (0...slot.nodes.count).contains(cursor.offset)
    }
}

extension Slot {
    fileprivate func collectPlaces(in reference: SlotReference, into places: inout [Cursor]) {
        for (offset, node) in nodes.enumerated() {
            places.append(Cursor(slot: reference, offset: offset))
            for (role, slot) in node.kind.slots {
                slot.collectPlaces(in: .slot(role, template: node.id), into: &places)
            }
        }
        places.append(Cursor(slot: reference, offset: nodes.count))
    }
}
