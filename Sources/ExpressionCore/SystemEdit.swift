/// What the key of the brace does (`Edit.insertSystem`): one key puts in a system
/// and adds its rows, so a system is typed from the top down with it alone. It
/// changes no other line, and takes nothing away.
extension ExpressionTree {
    /// In a row of a system, the tree with a blank row below that one, up to
    /// `SystemRows.maximum`, and the cursor in it (`MatrixEdit.addRow`). On an empty
    /// line, one with a system of two blank rows, and the cursor in the first; and on
    /// a line that is one relation, a system with that as its first row, and the
    /// cursor in the second. Anywhere else it is refused, and the key is dim.
    func addingToASystem(at cursor: Cursor, ids: IdentitySource) throws(TreeEditError) -> Edited {
        guard contains(cursor) else { throw .noSuchPlace }
        if let system = root.system {
            guard let row = row(of: system.node, around: cursor.slot) else { throw .takesNoSystem }
            do {
                return try applying(.addRow, at: Cursor(slot: row, offset: 0))
            } catch {
                throw .takesNoSystem
            }
        }
        guard root.nodes.isEmpty || root.isOneRelation, let rows = SystemRows([root, Slot()]) else {
            throw .takesNoSystem
        }
        let node = Node(id: try Self.make(ids), kind: .system(rows))
        let row = SlotReference.slot(.row(root.nodes.isEmpty ? 0 : 1), template: node.id)
        return Edited(tree: try replacing(.root, with: Slot([node])), cursor: Cursor(slot: row, offset: 0))
    }

    /// The row of `system` that `slot` is, or is in.
    private func row(of system: Node, around slot: SlotReference) -> SlotReference? {
        var slot = slot
        while case .slot(_, let id) = slot, id != system.id {
            guard let location = location(of: id) else { return nil }
            slot = location.slot
        }
        return slot == .root ? nil : slot
    }
}

extension Slot {
    /// Whether this is a line that a system can take as its first row: one `=` or
    /// one inequality's sign, or a chain's two, with whatever stands beside them so
    /// far. A line that defines a name is not, whether its sign was typed as `:=` or
    /// as the `=` of `f(x) = x²`: no row defines, so the lines below would lose what
    /// they use. No system is in another's row.
    fileprivate var isOneRelation: Bool {
        let kinds = nodes.map(\.kind)
        let holdsOther = kinds.contains { if case .system = $0 { true } else { $0 == .comma } }
        guard !holdsOther else { return false }
        let signs = kinds.filter(\.isRelation)
        return isAChain || (signs.count == 1 && signs[0] != .defines)
    }
}
