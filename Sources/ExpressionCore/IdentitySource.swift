/// Makes node identities by counting, with no clock and no random draw, so
/// the same edits give the same identities in a test and on a phone.
///
/// It is a class, so the one source a tree's nodes come from cannot be
/// copied into two that hand out the same identities. Whoever owns a tree
/// owns its source for the tree's whole life and passes it to whatever
/// makes nodes. It is not `Sendable`: it stays with the owner of the
/// document, which can save `next` and start a source from it with
/// `init(first:)` when the document is opened again. `init(after:)` is for a tree just read, before any cursor,
/// selection or undo step refers into it: started again later, it could
/// hand out the identity of a node since deleted, which something holding
/// the tree's past still names.
public final class IdentitySource {
    /// The identity the source would make next, as a number, which may be
    /// past `NodeID.maximum` once the source has none left.
    public private(set) var next: Int

    /// A source whose first identity is `first`.
    public init(first: Int = 1) {
        next = first
    }

    /// A source for adding nodes to a tree just read: its first identity is
    /// above every identity the tree holds. A tree that holds
    /// `NodeID.maximum` leaves it none, so every edit that makes a node is
    /// then refused as out of identities.
    public init(after tree: ExpressionTree) {
        var highest = 0
        tree.root.walk(in: .root) { node, _, _ in highest = max(highest, min(node.id.value, NodeID.maximum)) }
        next = highest + 1
    }

    /// An identity this source has not made before, or a refusal once it
    /// has made `NodeID.maximum`.
    public func make() throws(IdentitiesExhausted) -> NodeID {
        guard (1...NodeID.maximum).contains(next) else { throw IdentitiesExhausted() }
        defer { next += 1 }
        return NodeID(next)
    }
}

/// An identity source has no identity left to make.
public struct IdentitiesExhausted: Error, Hashable, Sendable {}
