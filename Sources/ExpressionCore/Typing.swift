/// Inserting and wrapping. Each is a function of the tree, the cursor or the
/// selection, and the edit, apart from the identity it draws from the source
/// for a new node, which a refused edit may still have drawn. Its result is
/// well formed and within the bounds, or it is refused by name.
extension ExpressionTree {
    /// The tree and cursor `edit` gives at `cursor`.
    public func applying(_ edit: Edit, at cursor: Cursor, ids: IdentitySource) throws(TreeEditError) -> Edited {
        if case .backspace = edit { return try backspacing(at: cursor) }
        switch edit {
        case .insertTemplateOverOperand, .nameSide:
            guard let operand = operand(before: cursor) else { throw .noSuchPlace }
            return try applying(edit, over: operand, ids: ids)
        default: break
        }
        return try applying(edit, over: Selection(slot: cursor.slot, range: cursor.offset..<cursor.offset), ids: ids)
    }

    /// The tree and cursor `edit` gives over `selection`.
    public func applying(_ edit: Edit, over selection: Selection, ids: IdentitySource) throws(TreeEditError) -> Edited {
        guard contains(selection), let row = slot(selection.slot)?.nodes else { throw .noSuchPlace }
        let start = selection.range.lowerBound
        switch edit {
        case .insert(let atom):
            let node = Node(id: try Self.make(ids), kind: atom.kind)
            let tree = try replacing(selection.slot, with: Slot(row.replacingRun(selection.range, with: [node])))
            return Edited(tree: tree, cursor: Cursor(slot: selection.slot, offset: start + 1))
        case .insertTemplate(let template), .insertTemplateOverOperand(let template):
            let kind = template.emptyKind
            let node = Node(id: try Self.make(ids), kind: kind)
            var tree = try replacing(selection.slot, with: Slot(row.replacingRun(selection.range, with: [node])))
            if let role = kind.slotForSelection, !selection.range.isEmpty {
                tree = try tree.replacing(.slot(role, template: node.id), with: Slot(Array(row[selection.range])))
            }
            guard
                let empty = tree.node(at: NodeLocation(slot: selection.slot, offset: start))?.kind.slots
                    .first(where: { $0.slot.nodes.isEmpty })
            else { return Edited(tree: tree, cursor: Cursor(slot: selection.slot, offset: start + 1)) }
            return Edited(tree: tree, cursor: Cursor(slot: .slot(empty.role, template: node.id), offset: 0))
        case .insertPowerOfE:
            let base = Slot([Node(id: try Self.make(ids), kind: .constant(.euler))])
            let power = Node(
                id: try Self.make(ids), kind: .power(base: base, exponent: Slot(Array(row[selection.range]))))
            let tree = try replacing(selection.slot, with: Slot(row.replacingRun(selection.range, with: [power])))
            let exponent = Cursor(slot: .slot(.exponent, template: power.id), offset: 0)
            return Edited(
                tree: tree,
                cursor: selection.range.isEmpty ? exponent : Cursor(slot: selection.slot, offset: start + 1))
        case .insertCall(let function, let argument):
            return try inserting(function, before: argument, over: selection, in: row, ids: ids)
        case .nameSide(let side):
            let sign = Slot([Node(id: try Self.make(ids), kind: side.sign)])
            let base = Slot(Array(row[selection.range]))
            let power = Node(id: try Self.make(ids), kind: .power(base: base, exponent: sign))
            let tree = try replacing(selection.slot, with: Slot(row.replacingRun(selection.range, with: [power])))
            return Edited(tree: tree, cursor: Cursor(slot: selection.slot, offset: start + 1))
        case .backspace:
            guard !selection.range.isEmpty else {
                return try backspacing(at: Cursor(slot: selection.slot, offset: start))
            }
            let removed = RowLevels(nodes: row, role: nil).deleted(selection.range)
            let tree = try replacing(selection.slot, with: Slot(row.replacingRun(removed, with: [])))
            return Edited(tree: tree, cursor: Cursor(slot: selection.slot, offset: removed.lowerBound))
        }
    }

    /// The name `function` and brackets after it that hold the run `selection` of
    /// `row`, or `argument` where it is empty, with the cursor past them.
    private func inserting(
        _ function: Name, before argument: Name, over selection: Selection, in row: [Node], ids: IdentitySource
    ) throws(TreeEditError) -> Edited {
        let name = Node(id: try Self.make(ids), kind: .name(function))
        let held =
            selection.range.isEmpty
            ? [Node(id: try Self.make(ids), kind: .name(argument))] : Array(row[selection.range])
        let brackets = Node(id: try Self.make(ids), kind: .brackets(Slot(held)))
        let tree = try replacing(
            selection.slot, with: Slot(row.replacingRun(selection.range, with: [name, brackets])))
        return Edited(tree: tree, cursor: Cursor(slot: selection.slot, offset: selection.range.lowerBound + 2))
    }

    /// A new identity, or the refusal when the source has none left.
    static func make(_ ids: IdentitySource) throws(TreeEditError) -> NodeID {
        do {
            return try ids.make()
        } catch {
            throw .identitiesExhausted
        }
    }
}

extension Array where Element == Node {
    /// The row with `range` replaced by `nodes`.
    func replacingRun(_ range: Range<Int>, with nodes: [Node]) -> [Node] {
        Array(self[..<range.lowerBound]) + nodes + Array(self[range.upperBound...])
    }
}
