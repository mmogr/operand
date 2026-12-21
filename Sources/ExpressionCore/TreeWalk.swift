extension Slot {
    /// Visits every node in and under this slot in reading order, a template
    /// before what its slots hold, with the slot it is in and its offset
    /// there. `reference` names this slot.
    func walk(in reference: SlotReference, _ visit: (Node, SlotReference, Int) -> Void) {
        for (offset, node) in nodes.enumerated() {
            visit(node, reference, offset)
            for (role, slot) in node.kind.slots {
                slot.walk(in: .slot(role, template: node.id), visit)
            }
        }
    }
}
