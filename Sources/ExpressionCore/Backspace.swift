/// Backspace at a cursor, as the table in `Edit` says. It makes no node, so
/// it takes no identity source.
extension ExpressionTree {
    func backspacing(at cursor: Cursor) throws(TreeEditError) -> Edited {
        guard contains(cursor), let row = slot(cursor.slot)?.nodes else { throw .noSuchPlace }
        if cursor.offset > 0 {
            let before = cursor.offset - 1
            let slots = row[before].kind.slots
            if let last = slots.last, slots.contains(where: { !$0.slot.nodes.isEmpty }) {
                let end = Cursor(slot: .slot(last.role, template: row[before].id), offset: last.slot.nodes.count)
                return Edited(tree: self, cursor: end, effect: .moved)
            }
            let tree = try replacing(cursor.slot, with: Slot(row.replacingRun(before..<cursor.offset, with: [])))
            return Edited(tree: tree, cursor: Cursor(slot: cursor.slot, offset: before))
        }
        guard case .slot(let role, let id) = cursor.slot, let place = location(of: id),
            let slots = node(at: place)?.kind.slots, let index = slots.firstIndex(where: { $0.role == role })
        else { return Edited(tree: self, cursor: cursor, effect: .nothingBefore) }
        guard index == 0 else {
            let previous = slots[index - 1]
            let end = Cursor(slot: .slot(previous.role, template: id), offset: previous.slot.nodes.count)
            return Edited(tree: self, cursor: end, effect: .moved)
        }
        guard let around = slot(place.slot)?.nodes else { throw .noSuchPlace }
        let held = slots.flatMap(\.slot.nodes)
        // A matrix's cells, or a system's rows, joined in a row would read as
        // something else, so one that holds anything is stepped out of, not
        // unwrapped.
        if node(at: place)?.kind.isOfCells == true, !held.isEmpty {
            return Edited(tree: self, cursor: Cursor(slot: place.slot, offset: place.offset), effect: .moved)
        }
        let tree = try replacing(
            place.slot, with: Slot(around.replacingRun(place.offset..<place.offset + 1, with: held)))
        return Edited(tree: tree, cursor: Cursor(slot: place.slot, offset: place.offset))
    }
}

extension NodeKind {
    /// Whether its slots are cells or rows, as many as are typed: a matrix or a
    /// system.
    fileprivate var isOfCells: Bool {
        switch self {
        case .matrix, .system: true
        default: false
        }
    }
}
