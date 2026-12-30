/// Reading a row that may hold a relation: the line's own, and each row of a
/// system. One sign makes an equation, an inequality or, on a line, a
/// definition, and two make a chain where they may (`Chain`).
extension TreeReader {
    /// The line's own row. A system is the whole of it, or is not read.
    func readLine() throws(ReadingRefusal) -> Built {
        let row = tree.root.nodes
        let whole = Selection(slot: .root, range: 0..<row.count)
        guard !row.isEmpty else { throw ReadingRefusal(.emptyRow, whole) }
        if let system = tree.root.system { return try read(system.node, at: whole) }
        let tokens = try RowToken.tokens(of: row, in: .root)
        if let comma = tokens.first(where: \.isComma) { throw refusal(.commaOutsideAnArgumentList, comma, .root) }
        let signs = tokens.indices.filter { tokens[$0].isRelation }
        guard signs.count == 1, let sign = signs.first, case .defines = tokens[sign].kind else {
            return try relation(tokens, signs, in: .root)
        }
        let (left, right) = (tokens[..<sign], tokens[(sign + 1)...])
        guard !right.isEmpty, !left.isEmpty else { throw refusal(.missingOperand, tokens[sign], .root) }
        let head = try definedHead(left)
        record(Selection(slot: .root, range: 0..<(left.last?.range.upperBound ?? 0)), head)
        return try Built.operation(
            .define, [head, try RowReader(trees: self, slot: .root).expression(right)],
            at: Selection(slot: .root, range: tokens[sign].range))
    }

    /// A system's rows, from the top down. Each says something: an equation, an
    /// inequality or a chain. None defines a name, since a definition is of every
    /// line below and a row is one part of what its line says.
    func system(_ rows: SystemRows, of node: Node, at place: Selection) throws(ReadingRefusal) -> Built {
        var read: [Built] = []
        for (role, slot) in rows.slots {
            let reference = SlotReference.slot(role, template: node.id)
            let row = Selection(slot: reference, range: 0..<slot.nodes.count)
            let tokens = try tokens(of: reference)
            if let comma = tokens.first(where: \.isComma) {
                throw refusal(.commaOutsideAnArgumentList, comma, reference)
            }
            if let sign = tokens.first(where: { if case .defines = $0.kind { true } else { false } }) {
                throw refusal(.definitionInARow, sign, reference)
            }
            let signs = tokens.indices.filter { tokens[$0].isRelation }
            guard !signs.isEmpty else { throw ReadingRefusal(.rowWithoutARelation, row) }
            read.append(try relation(tokens, signs, in: reference))
            record(row, read[read.count - 1])
        }
        return try Built.operation(.system, read, at: place)
    }

    /// The expression, the equation, the inequality or the chain that a row
    /// holds, its signs at `signs`, none of which is a `:=` alone. A chain is the
    /// second inequality with the first as its left side.
    private func relation(
        _ tokens: [RowToken], _ signs: [Int], in reference: SlotReference
    ) throws(ReadingRefusal) -> Built {
        let reader = RowReader(trees: self, slot: reference)
        guard !signs.isEmpty else { return try reader.expression(tokens[...]) }
        let kinds = signs.map { tokens[$0].kind }
        let heads = kinds.compactMap(\.head)
        if signs.count > 1 {
            // The sign that is one too many: the second, or the third after a chain.
            let start = kinds.prefix(2).compactMap(\.comparison)
            let startsAChain = Comparison.makeAChain(start)
            guard signs.count == 2, startsAChain else {
                throw refusal(.moreThanOneRelation, tokens[signs[startsAChain ? 2 : 1]], reference)
            }
        }
        let ends = signs + [tokens.count]
        let starts = [0] + signs.map { $0 + 1 }
        let sides = zip(starts, ends).map { tokens[$0..<$1] }
        if let empty = sides.firstIndex(where: \.isEmpty) {
            throw refusal(.missingOperand, tokens[signs[max(empty - 1, 0)]], reference)
        }
        var read: [Built] = []
        for side in sides { read.append(try reader.expression(side)) }
        var whole = read[0]
        for (offset, head) in heads.enumerated() {
            whole = try Built.operation(
                head, [whole, read[offset + 1]], at: Selection(slot: reference, range: tokens[signs[offset]].range))
        }
        return whole
    }
}

extension RowToken.Kind {
    fileprivate var comparison: Comparison? { if case .comparison(let sign) = self { sign } else { nil } }

    /// The head of what an `=` or an inequality's sign says of its two sides.
    fileprivate var head: Head? { if case .equals = self { .equation } else { comparison?.head } }
}
