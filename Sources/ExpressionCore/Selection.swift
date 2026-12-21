/// A run of one row: the nodes of a slot from `range.lowerBound` up to, and
/// not including, `range.upperBound`. A selected template is the run of one
/// that holds it, in the row around it; a whole slot is the run of all its
/// nodes. An empty run is a place, as a cursor is, and an edit over it acts
/// as it would at that cursor.
///
/// The slot is named as a cursor's is, by its template's identity and role,
/// so a selection stays good through an edit elsewhere in the tree.
public struct Selection: Hashable, Sendable {
    public let slot: SlotReference
    public let range: Range<Int>

    public init(slot: SlotReference, range: Range<Int>) {
        self.slot = slot
        self.range = range
    }
}

extension ExpressionTree {
    /// Whether the selection names a run of a row in this tree.
    public func contains(_ selection: Selection) -> Bool {
        guard let slot = slot(selection.slot) else { return false }
        return selection.range.lowerBound >= 0 && selection.range.upperBound <= slot.nodes.count
    }
}
