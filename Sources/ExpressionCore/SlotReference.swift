/// One slot of a tree, named by its template's identity and its role, so the
/// name stays good while the template stays in the tree, wherever it moves.
/// A cell of a grid is named by its row and column, so its name holds only
/// until a row or a column is added or taken away before it.
public enum SlotReference: Hashable, Sendable {
    /// The line's own slot.
    case root
    /// The slot with this role in the template with this identity.
    case slot(SlotRole, template: NodeID)
}
