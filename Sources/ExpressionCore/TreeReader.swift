/// Reads a tree to its structure: the line's own row, where `=`, `:=` or
/// an inequality's sign may stand, and each template's slots, read again as rows. See `ReadingRule`
/// for the rules and `ReadingRefusal` for every refusal.
///
/// Templates are read from the innermost out, each once, before the row
/// that holds it, so reading never calls itself once for each level of
/// nesting, and a tree at its depth bound reads on a small stack.
extension ExpressionTree {
    /// The structure the tree holds, or the refusal that says why and where
    /// there is none, with `names` for what the definitions above the line
    /// give each name (`NameMeaning`).
    public func read(with names: [Name: NameMeaning] = [:]) throws(ReadingRefusal) -> Structure {
        try TreeReader(tree: self, names: names).line().structure
    }

    /// The structure to speak the tree by: what `read()` gives, except that a
    /// minus typed before a term that a `÷` divides is −1 times the fraction
    /// and not a part of its top. Both are drawn with the minus before what is
    /// divided, so `−3x ÷ 2` is spoken as `−(3x/2)` is; a fraction with `−3x`
    /// typed on its own top reads to the same as `−3x ÷ 2` and keeps the minus
    /// there. `nil` whenever `read()` refuses the tree. At the depth bound,
    /// where the −1 can be a level more than there is room for, it is what
    /// `read()` gives, with the minus on the top.
    var structureToSpeak: Structure? {
        guard let read = try? read() else { return nil }
        let drawn = try? TreeReader(tree: self, names: [:], signsBeforeDivision: true).line()
        return drawn?.structure ?? read
    }

    /// What each run read as a unit reads to, and the runs that are calls
    /// of functions defined above, or `nil` when the tree does not read.
    func readParts(
        with names: [Name: NameMeaning] = [:]
    ) -> (meanings: [Selection: Structure], calls: [Selection])? {
        let reader = TreeReader(tree: self, names: names)
        guard (try? reader.line()) != nil else { return nil }
        return (reader.parts, reader.calls)
    }
}

final class TreeReader {
    let tree: ExpressionTree
    /// What each name means where it stands, straight before brackets.
    let names: NamesInLine
    /// Whether a term's minus stays before what a `÷` divides
    /// (`ExpressionTree.structureToSpeak`).
    let signsBeforeDivision: Bool
    /// Each run read as a call of a function defined above.
    var calls: [Selection] = []
    /// What each pair of brackets holds, an item for each between commas,
    /// and what each power raises to, kept as each is read, so a call after
    /// them takes them and reads no slot again.
    var arguments: [NodeID: [Built]] = [:]
    var exponents: [NodeID: Built] = [:]
    /// What each template reads to, or why it does not.
    private var templates: [NodeID: Result<Built, ReadingRefusal>] = [:]
    /// What each run read as a unit reads to: a template, a slot, a side,
    /// an item, a term and an operand. Each is a part of what the line reads
    /// to, once the line reads.
    private(set) var parts: [Selection: Structure] = [:]
    /// Every slot of the tree by its reference, so finding one does not
    /// walk the tree again.
    private var slots: [SlotReference: Slot] = [:]

    init(tree: ExpressionTree, names: [Name: NameMeaning], signsBeforeDivision: Bool = false) {
        self.tree = tree
        self.signsBeforeDivision = signsBeforeDivision
        self.names = NamesInLine(tree, above: names)
        // Each template, with its place, after the template that holds it.
        var pending: [(Slot, SlotReference)] = [(tree.root, .root)]
        var order: [(Node, Selection)] = []
        while let (slot, reference) = pending.popLast() {
            slots[reference] = slot
            for (offset, node) in slot.nodes.enumerated() where !node.kind.slots.isEmpty {
                order.append((node, Selection(slot: reference, range: offset..<offset + 1)))
                pending += node.kind.slots.map { ($0.slot, SlotReference.slot($0.role, template: node.id)) }
            }
        }
        for (node, place) in order.reversed() {
            do {
                let built = try template(node, at: place)
                templates[node.id] = .success(built)
                record(place, built)
            } catch {
                templates[node.id] = .failure(error)
            }
        }
    }

    func record(_ place: Selection, _ built: Built) { parts[place] = built.structure }

    /// Takes back what was recorded at `places`, which turn out to be no
    /// parts of what the line reads to.
    func forget(_ places: [Selection]) { for place in places { parts[place] = nil } }

    /// Takes back the tuple recorded for the brackets at `place` and what
    /// they hold, when that is `count` arguments or parameters and not one.
    func forget(list contents: SlotReference, of count: Int, in place: Selection) {
        guard count > 1 else { return }
        forget([Selection(slot: contents, range: 0..<(slot(at: contents)?.nodes.count ?? 0)), place])
    }

    /// The slot `reference` names, or `nil` if the tree has none.
    func slot(at reference: SlotReference) -> Slot? { slots[reference] }

    /// What a template already read reads to.
    func read(_ node: Node, at place: Selection) throws(ReadingRefusal) -> Built {
        guard let result = templates[node.id] else { throw ReadingRefusal(.missingOperand, place) }
        return try result.get()
    }

    /// The line's own row, and what each run read as a unit in it reads to.
    func line() throws(ReadingRefusal) -> Built {
        let built = try readLine()
        record(Selection(slot: .root, range: 0..<tree.root.nodes.count), built)
        return built
    }

    private func readLine() throws(ReadingRefusal) -> Built {
        let row = tree.root.nodes
        guard !row.isEmpty else { throw ReadingRefusal(.emptyRow, Selection(slot: .root, range: 0..<0)) }
        let tokens = try RowToken.tokens(of: row, in: .root)
        let reader = RowReader(trees: self, slot: .root)
        if let comma = tokens.first(where: \.isComma) { throw refusal(.commaOutsideAnArgumentList, comma, .root) }
        let relations = tokens.indices.filter { tokens[$0].isRelation }
        if relations.count > 1 { throw refusal(.moreThanOneRelation, tokens[relations[1]], .root) }
        guard let relation = relations.first else { return try reader.expression(tokens[...]) }
        let (left, right) = (tokens[..<relation], tokens[(relation + 1)...])
        guard !right.isEmpty, !left.isEmpty else { throw refusal(.missingOperand, tokens[relation], .root) }
        let place = Selection(slot: .root, range: tokens[relation].range)
        if case .equals = tokens[relation].kind {
            return try Built.operation(
                .equation, [try reader.expression(left), try reader.expression(right)], at: place)
        }
        if case .comparison(let comparison) = tokens[relation].kind {
            return try Built.operation(
                comparison.head, [try reader.expression(left), try reader.expression(right)], at: place)
        }
        let head = try definedHead(left)
        record(
            Selection(slot: .root, range: (left.first?.range.lowerBound ?? 0)..<(left.last?.range.upperBound ?? 0)),
            head)
        return try Built.operation(.define, [head, try reader.expression(right)], at: place)
    }

    /// A template's slot read as a row that holds no relation or comma.
    func slot(_ reference: SlotReference) throws(ReadingRefusal) -> Built {
        let tokens = try tokens(of: reference)
        if let relation = tokens.first(where: \.isRelation) {
            throw refusal(.relationInsideASlot, relation, reference)
        }
        if let comma = tokens.first(where: \.isComma) { throw refusal(.commaOutsideAnArgumentList, comma, reference) }
        return try RowReader(trees: self, slot: reference).expression(tokens[...])
    }

    /// What a limit's target that names a side approaches: the target's row
    /// read with no sign after it (`LimitSide`). The power's base, when it
    /// is one operand, is read in the row as though no power held it, so
    /// `−2⁺` approaches −2 and `2π⁺` 2π; a base that is more is read as one
    /// unit, as brackets are. The row so read is not the row typed, so
    /// nothing in it is kept as a part of the line, and a refusal is of the
    /// whole target.
    func approached(_ sided: SidedTarget, in reference: SlotReference) throws(ReadingRefusal) -> Built {
        let base = SlotReference.slot(.base, template: sided.power.id)
        guard !sided.base.nodes.isEmpty else { throw ReadingRefusal(.emptySlot, Selection(slot: base, range: 0..<0)) }
        guard !sided.before.isEmpty else { return try slot(base) }
        let whole = Selection(slot: reference, range: 0..<sided.before.count + 1)
        let kept = (parts, templates[sided.power.id], calls)
        defer { (parts, templates[sided.power.id], calls) = kept }
        var row = sided.before
        if sided.baseIsOneOperand {
            row += sided.base.nodes
        } else {
            do throws(ReadingRefusal) {
                templates[sided.power.id] = .success(try slot(base))
            } catch {
                throw ReadingRefusal(error.reason, whole)
            }
            row.append(sided.power)
        }
        do throws(ReadingRefusal) {
            let tokens = try RowToken.tokens(of: row, in: reference)
            guard !tokens.contains(where: { $0.isRelation || $0.isComma }) else {
                throw ReadingRefusal(.relationInsideASlot, whole)
            }
            return try RowReader(trees: self, slot: reference).expression(tokens[...])
        } catch {
            throw ReadingRefusal(error.reason, whole)
        }
    }

    /// A slot read as a list of one or more rows split by commas: a
    /// function's arguments, or a definition's parameters.
    func list(_ reference: SlotReference, equations: Bool = false) throws(ReadingRefusal) -> [Built] {
        let tokens = try tokens(of: reference)
        if let relation = tokens.first(where: { $0.isRelation && !(equations && $0.isEquals) }) {
            throw refusal(.relationInsideASlot, relation, reference)
        }
        var items: [Built] = []
        var start = 0
        for index in tokens.indices where tokens[index].isComma {
            guard index > start else { throw refusal(.missingOperand, tokens[index], reference) }
            items.append(try item(tokens[start..<index], in: reference))
            start = index + 1
        }
        guard start < tokens.count else { throw refusal(.missingOperand, tokens[tokens.count - 1], reference) }
        items.append(try item(tokens[start...], in: reference))
        return items
    }

    /// What a pair of brackets holds: an expression, or, split by commas, a
    /// tuple of two or more, each an expression or an equation.
    func bracketed(_ node: Node, at place: Selection) throws(ReadingRefusal) -> Built {
        let reference = SlotReference.slot(.contents, template: node.id)
        guard slot(at: reference)?.nodes.contains(where: { $0.kind == .comma }) == true else {
            let built = try slot(reference)
            arguments[node.id] = [built]
            return built
        }
        let items = try list(reference, equations: true)
        arguments[node.id] = items
        let tuple = try Built.operation(.tuple, items, at: place)
        record(Selection(slot: reference, range: 0..<(slot(at: reference)?.nodes.count ?? 0)), tuple)
        return tuple
    }

    /// One item of a list: an expression, or an equation with one `=`.
    private func item(_ part: ArraySlice<RowToken>, in reference: SlotReference) throws(ReadingRefusal) -> Built {
        let reader = RowReader(trees: self, slot: reference)
        let equals = part.indices.filter { part[$0].isEquals }
        if equals.count > 1 { throw refusal(.moreThanOneRelation, part[equals[1]], reference) }
        guard let relation = equals.first else { return try reader.expression(part) }
        let (left, right) = (part[..<relation], part[(relation + 1)...])
        guard !left.isEmpty, !right.isEmpty else { throw refusal(.missingOperand, part[relation], reference) }
        let place = Selection(slot: reference, range: part[relation].range)
        let equation = try Built.operation(
            .equation, [try reader.expression(left), try reader.expression(right)], at: place)
        record(
            Selection(slot: reference, range: (part.first?.range.lowerBound ?? 0)..<(part.last?.range.upperBound ?? 0)),
            equation)
        return equation
    }

    /// The tokens of a slot that holds something.
    private func tokens(of reference: SlotReference) throws(ReadingRefusal) -> [RowToken] {
        let row = slot(at: reference)?.nodes ?? []
        guard !row.isEmpty else { throw ReadingRefusal(.emptySlot, Selection(slot: reference, range: 0..<0)) }
        return try RowToken.tokens(of: row, in: reference)
    }

    /// What `:=` defines: a name, or a name and its parameters, each one
    /// name, in brackets after it or as a function template.
    private func definedHead(_ left: ArraySlice<RowToken>) throws(ReadingRefusal) -> Built {
        let place = Selection(
            slot: .root, range: (left.first?.range.lowerBound ?? 0)..<(left.last?.range.upperBound ?? 0))
        let refused = ReadingRefusal(.definitionLeftSide, place)
        switch (left.first?.kind, left.count) {
        case (.name(let name), 1): return Built(.name(name))
        case (.name(let name), 2):
            guard case .template(let node) = left.last?.kind, case .brackets = node.kind else { throw refused }
            let contents = SlotReference.slot(.contents, template: node.id)
            let parameters = try parameters(contents, refused)
            forget(list: contents, of: parameters.count, in: Selection(slot: .root, range: 1..<2))
            return try Built.function(name, parameters, at: place)
        case (.template(let node), 1):
            guard case .function(let name, _) = node.kind else { throw refused }
            return try Built.function(name, try parameters(.slot(.argument, template: node.id), refused), at: place)
        default: throw refused
        }
    }

    /// The parameters a slot lists, each one name.
    private func parameters(_ reference: SlotReference, _ refused: ReadingRefusal) throws(ReadingRefusal) -> [Built] {
        let items = try list(reference)
        guard items.allSatisfy({ if case .name = $0.structure { true } else { false } }) else { throw refused }
        var seen: Set<NodeKind> = []
        for (offset, node) in (slot(at: reference)?.nodes ?? []).enumerated() where node.kind != .comma {
            guard seen.insert(node.kind).inserted else {
                throw ReadingRefusal(.repeatedParameter, Selection(slot: reference, range: offset..<offset + 1))
            }
        }
        return items
    }

    private func refusal(_ reason: ReadingRefusal.Reason, _ token: RowToken, _ slot: SlotReference) -> ReadingRefusal {
        ReadingRefusal(reason, Selection(slot: slot, range: token.range))
    }
}

extension RowToken {
    var isComma: Bool { if case .comma = kind { true } else { false } }
    var isEquals: Bool { if case .equals = kind { true } else { false } }

    var isRelation: Bool {
        switch kind {
        case .equals, .defines, .comparison: true
        default: false
        }
    }
}
