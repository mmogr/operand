extension ExpressionTree {
    /// Whether the two trees hold the same thing in the same places, whatever
    /// their identities: two trees read from the same text, or a tree and the
    /// one its structure is written back as, have the same content and, as a
    /// rule, different identities. `==` compares identities too.
    public func hasSameContent(as other: ExpressionTree) -> Bool {
        root.hasSameContent(as: other.root)
    }
}

extension Slot {
    fileprivate func hasSameContent(as other: Slot) -> Bool {
        nodes.count == other.nodes.count
            && zip(nodes, other.nodes).allSatisfy { mine, theirs in
                let (left, right) = (mine.kind.parts, theirs.kind.parts)
                return left.tag == right.tag && left.payload == right.payload
                    && left.slots.map(\.role) == right.slots.map(\.role)
                    && zip(left.slots, right.slots).allSatisfy { $0.slot.hasSameContent(as: $1.slot) }
            }
    }
}
