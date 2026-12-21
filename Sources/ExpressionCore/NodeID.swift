/// The identity of a node within its tree: a whole number from 1 to
/// `NodeID.maximum`.
///
/// It is stored in the node, never worked out from where the node sits, so a
/// node keeps it when a sibling is inserted before it, when the slot around
/// it is wrapped in a template, and when any other part of the tree changes.
/// A slot is named by its template's identity, and a node is found by its
/// own.
public struct NodeID: Hashable, Sendable {
    /// The highest identity: 2³¹ - 1. A worksheet makes far fewer nodes
    /// than that in its life, and every identity is a whole number any JSON
    /// reader holds exactly. Kept well below `Int.max`, so no arithmetic on
    /// an identity can overflow.
    public static let maximum = 2_147_483_647

    public let value: Int

    /// An identity with this value. A tree holding one outside 1 to
    /// `maximum` is not well formed.
    public init(_ value: Int) {
        self.value = value
    }

    /// Whether the value is from 1 to `maximum`.
    var isInRange: Bool { (1...Self.maximum).contains(value) }
}
