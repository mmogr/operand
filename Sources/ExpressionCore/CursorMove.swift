/// A move of the cursor, which leaves the tree as it is.
public enum CursorMove: Hashable, Sendable, CaseIterable {
    /// To the place before, in reading order; at the first place it stays.
    case left
    /// To the place after, in reading order; at the last place it stays.
    case right
    /// To the start of the next slot of the innermost template around the
    /// cursor, or out past that template from its last slot. Outside every
    /// template, in the line's own slot, it stays where it is.
    case nextSlot
}

extension ExpressionTree {
    /// Where `move` takes `cursor`, which is always a place in this tree; or
    /// `nil` if `cursor` names no place in it.
    public func moving(_ cursor: Cursor, _ move: CursorMove) -> Cursor? {
        switch move {
        case .left, .right:
            let places = places
            guard let index = places.firstIndex(of: cursor) else { return nil }
            return places[move == .left ? max(index - 1, 0) : min(index + 1, places.count - 1)]
        case .nextSlot:
            guard contains(cursor) else { return nil }
            guard case .slot(let role, let id) = cursor.slot, let location = location(of: id),
                let roles = node(at: location)?.kind.slots.map(\.role), let index = roles.firstIndex(of: role)
            else { return cursor }
            guard index + 1 < roles.count else { return Cursor(slot: location.slot, offset: location.offset + 1) }
            return Cursor(slot: .slot(roles[index + 1], template: id), offset: 0)
        }
    }
}
