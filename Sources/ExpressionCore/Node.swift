/// One thing in a slot's row: a digit, a name, an operator, or a template
/// with slots of its own.
public struct Node: Hashable, Sendable {
    /// Given when the node is made, and kept by every edit that keeps the
    /// node.
    public let id: NodeID
    public var kind: NodeKind

    public init(id: NodeID, kind: NodeKind) {
        self.id = id
        self.kind = kind
    }
}
