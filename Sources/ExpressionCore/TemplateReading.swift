/// Reading an operand: a number, a name or a constant as it is, and a
/// template by reading each of its slots as a row.
extension TreeReader {
    func primary(_ token: RowToken, at place: Selection) throws(ReadingRefusal) -> Built {
        switch token.kind {
        case .number(let number): return Built(number)
        case .name(let name): return Built(.name(name))
        case .constant(let constant): return Built(.constant(constant))
        case .template(let node): return try read(node, at: place)
        case .plus, .minus, .times, .divide, .equals, .defines, .comparison, .factorial, .degree, .comma:
            throw ReadingRefusal(.missingOperand, place)
        }
    }

    // One case per kind, with no `default`, so a new kind is read before
    // this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    func template(_ node: Node, at place: Selection) throws(ReadingRefusal) -> Built {
        func slot(_ role: SlotRole) throws(ReadingRefusal) -> Built { try self.slot(.slot(role, template: node.id)) }
        func variable() throws(ReadingRefusal) -> Built { try self.variable(of: node) }
        switch node.kind {
        case .fraction: return try Built.operation(.div, [try slot(.numerator), try slot(.denominator)], at: place)
        case .power:
            let parts = [try slot(.base), try slot(.exponent)]
            exponents[node.id] = parts[1]
            return try Built.operation(.pow, parts, at: place)
        case .root(let index, _):
            if index == nil { return try Built.operation(.sqrt, [try slot(.radicand)], at: place) }
            return try Built.operation(.root, [try slot(.radicand), try slot(.index)], at: place)
        case .function(let name, _):
            guard !Head.reserved.contains(name.text) else { throw ReadingRefusal(.functionNameIsAHead, place) }
            let arguments = try list(.slot(.argument, template: node.id))
            try checkCall(name, arguments: arguments.count, at: place)
            return try Built.function(name, arguments, at: place)
        case .absoluteValue(let contents):
            if contents.nodes.count == 1, case .matrix = contents.nodes[0].kind {
                throw ReadingRefusal(.barsAroundAMatrix, place)
            }
            return try Built.operation(.abs, [try slot(.contents)], at: place)
        case .brackets: return try bracketed(node, at: place)
        case .integral(let limits, _, _):
            let integrand = try slot(.integrand)
            let bounds = limits == nil ? [] : [try slot(.lowerLimit), try slot(.upperLimit)]
            return try Built.operation(.integral, [integrand, try variable()] + bounds, at: place)
        case .sum, .product:
            let head: Head = if case .sum = node.kind { .sum } else { .product }
            let parts = [try slot(.body), try variable(), try slot(.lowerLimit), try slot(.upperLimit)]
            return try Built.operation(head, parts, at: place)
        case .limit(_, let target, _):
            // A target that names a side is read as what is approached,
            // though the power that holds the sign reads as nothing.
            guard let sided = target.sidedTarget else {
                return try Built.operation(.limit, [try slot(.body), try variable(), try slot(.target)], at: place)
            }
            let approached = try approached(sided, in: .slot(.target, template: node.id))
            return try Built.operation(sided.side.head, [try slot(.body), try variable(), approached], at: place)
        case .derivative: return try Built.operation(.derivative, [try slot(.body), try variable()], at: place)
        case .matrix(let cells):
            let rows = try cells.rows.indices.map { row throws(ReadingRefusal) in
                try cells.rows[row].indices.map { column throws(ReadingRefusal) in
                    try slot(.cell(row: row, column: column))
                }
            }
            return try Built.matrix(rows, at: place)
        case .system(let rows): return try system(rows, of: node, at: place)
        case .digit, .decimalPoint, .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .comparison,
            .factorial,
            .degree, .comma:
            throw ReadingRefusal(.missingOperand, place)
        }
    }

    /// The variable of an integral, a sum, a product, a limit or a
    /// derivative: its slot holds one name.
    private func variable(of node: Node) throws(ReadingRefusal) -> Built {
        let reference = SlotReference.slot(.variable, template: node.id)
        let row = slot(at: reference)?.nodes ?? []
        guard !row.isEmpty else { throw ReadingRefusal(.emptySlot, Selection(slot: reference, range: 0..<0)) }
        guard row.count == 1, case .name(let name) = row[0].kind else {
            throw ReadingRefusal(.variableNotAName, Selection(slot: reference, range: 0..<row.count))
        }
        record(Selection(slot: reference, range: 0..<1), Built(.name(name)))
        return Built(.name(name))
    }
}
