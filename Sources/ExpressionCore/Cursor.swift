/// A place in a tree: a slot, and an offset in its row, from 0 before its
/// first node to the row's length after its last.
///
/// The slot is named by its template's identity and role, so a cursor stays
/// good through an edit elsewhere in the tree. A cursor names a place in a
/// tree when the tree has its slot and its offset is in that range;
/// `ExpressionTree.contains(_:)` says whether it does.
public struct Cursor: Hashable, Sendable {
    public var slot: SlotReference
    public var offset: Int

    public init(slot: SlotReference, offset: Int) {
        self.slot = slot
        self.offset = offset
    }
}
