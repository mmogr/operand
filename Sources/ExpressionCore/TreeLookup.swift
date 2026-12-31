/// Where a node is: the slot that holds it and its offset in that slot's row.
public struct NodeLocation: Hashable, Sendable {
    public let slot: SlotReference
    public let offset: Int

    public init(slot: SlotReference, offset: Int) {
        self.slot = slot
        self.offset = offset
    }
}

/// Why an edit was refused.
public enum TreeEditError: Error, Hashable, Sendable {
    /// The tree has no slot of this reference.
    case noSuchSlot(SlotReference)
    /// The result would not be well formed.
    case malformed(Malformation)
    /// The cursor or the selection names no place in the tree.
    case noSuchPlace
    /// The identity source has none left for a new node.
    case identitiesExhausted
    /// The line can hold no system, or the system no more rows
    /// (`Edit.insertSystem`).
    case takesNoSystem
}

extension ExpressionTree {
    /// Where the node with this identity is, or `nil` if no node has it. In
    /// a well-formed tree one node at most has it; this finds the first in
    /// reading order.
    public func location(of id: NodeID) -> NodeLocation? {
        var found: NodeLocation?
        root.walk(in: .root) { node, slot, offset in
            if found == nil, node.id == id { found = NodeLocation(slot: slot, offset: offset) }
        }
        return found
    }

    /// The node at a location, or `nil` if the location names none.
    public func node(at location: NodeLocation) -> Node? {
        guard let nodes = slot(location.slot)?.nodes, nodes.indices.contains(location.offset) else { return nil }
        return nodes[location.offset]
    }

    /// The slot a reference names, or `nil` if no template has that identity
    /// or the template has no slot of that role.
    public func slot(_ reference: SlotReference) -> Slot? {
        guard case .slot(let role, let id) = reference else { return root }
        guard let location = location(of: id), let template = node(at: location) else { return nil }
        return template.kind.slots.first { $0.role == role }?.slot
    }

    /// The tree with the slot a reference names holding `slot` instead, and
    /// every other node as it was; refused if the reference names no slot,
    /// or if the result would not be well formed.
    public func replacing(_ reference: SlotReference, with slot: Slot) throws(TreeEditError) -> ExpressionTree {
        let root: Slot
        if case .slot(let role, let id) = reference {
            guard let replaced = self.root.replacing(role, of: id, with: slot) else { throw .noSuchSlot(reference) }
            root = replaced
        } else {
            root = slot
        }
        let tree = ExpressionTree(unchecked: root)
        if let malformation = tree.malformation { throw .malformed(malformation) }
        return tree
    }
}

extension Slot {
    /// This slot with the slot of `role` in the template `id` holding `slot`,
    /// or `nil` if no template here has that identity and role.
    fileprivate func replacing(_ role: SlotRole, of id: NodeID, with slot: Slot) -> Slot? {
        for (offset, node) in nodes.enumerated() {
            var parts = node.kind.parts
            for (place, entry) in parts.slots.enumerated() {
                let replaced: Slot?
                if node.id == id {
                    replaced = entry.role == role ? slot : nil
                } else {
                    replaced = entry.slot.replacing(role, of: id, with: slot)
                }
                guard let replaced else { continue }
                parts.slots[place].slot = replaced
                guard let kind = try? NodeKind(parts) else { return nil }
                var result = self
                result.nodes[offset].kind = kind
                return result
            }
            if node.id == id { return nil }
        }
        return nil
    }
}
