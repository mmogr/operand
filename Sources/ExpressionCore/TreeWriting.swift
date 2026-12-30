/// Writing a structure as a tree, such as an engine's result: templates
/// where a kind has one (a quotient as a fraction, a power as a power, a
/// root as a root), brackets exactly where reading would otherwise give
/// another structure, `×` where two operands side by side would be refused
/// or read otherwise, a minus before a fraction and not on its top, and
/// identities from the source. Reading what is written gives back the same
/// structure, with the signs of its fractions before them
/// (`Structure.withSignsBeforeFractions`).
///
/// Each part of the structure is written once, from the innermost out, so
/// writing never calls itself once for each level of nesting, and a
/// structure at its depth bound is written on a small stack.
extension ExpressionTree {
    /// The tree that writes `structure`, or the refusal that says why there
    /// is none.
    public init(writing structure: Structure, ids: IdentitySource) throws(WritingRefusal) {
        do {
            try structure.checkBounds()
        } catch {
            throw .tooLarge
        }
        let writer = try TreeWriter(structure.withSignsBeforeFractions, ids: ids)
        do {
            self = try ExpressionTree(root: Slot(try writer.line()))
        } catch let refusal as WritingRefusal {
            throw refusal
        } catch {
            throw .tooLarge
        }
    }
}

final class TreeWriter {
    let ids: IdentitySource
    /// The structure's parts, the whole first, each after the part that
    /// holds it.
    private(set) var parts: [Structure] = []
    /// The places in `parts` of each part's children, in order.
    private(set) var children: [[Int]] = []
    /// Each part written as a row of its own, as a slot holds it.
    private var rows: [Result<[Node], WritingRefusal>] = []
    /// Each part written as an operand of a product.
    private var operands: [Result<[Node], WritingRefusal>] = []

    init(_ structure: Structure, ids: IdentitySource) throws(WritingRefusal) {
        self.ids = ids
        var pending = [(structure, -1, 0)]
        while let (part, parent, place) = pending.popLast() {
            let index = parts.count
            parts.append(part)
            children.append([])
            if parent >= 0 { children[parent][place] = index }
            let held = try Self.held(part)
            children[index] = Array(repeating: 0, count: held.count)
            pending += held.enumerated().reversed().map { ($0.element, index, $0.offset) }
        }
        rows = Array(repeating: .failure(.malformed), count: parts.count)
        operands = rows
        // A sum or a product is written as a row first, and bracketed as an
        // operand; anything else is an operand first, and a row of one.
        for index in parts.indices.reversed() {
            let rowFirst = Self.isOperation(parts[index], .add) || Self.isOperation(parts[index], .mul)
            if rowFirst { rows[index] = Result { () throws(WritingRefusal) in try writeRow(index) } }
            operands[index] = Result { () throws(WritingRefusal) in try writeOperand(index) }
            if !rowFirst { rows[index] = Result { () throws(WritingRefusal) in try writeRow(index) } }
        }
    }

    /// The parts a part holds, or the refusal of a part the reader never
    /// gives: a head with the wrong number of children, a function of no
    /// arguments, or a decimal with a scale below zero.
    private static func held(_ part: Structure) throws(WritingRefusal) -> [Structure] {
        switch part {
        case .whole, .name, .constant: return []
        case .decimal(_, let scale): return scale < 0 ? try malformed() : []
        case .operation(let head, let items): return head.takes(items.count) ? items : try malformed()
        case .function(_, let arguments): return arguments.isEmpty ? try malformed() : arguments
        case .matrix(let rows):
            guard let width = rows.first?.count, width > 0, rows.allSatisfy({ $0.count == width }) else {
                return try malformed()
            }
            return rows.flatMap { $0 }
        }
    }

    private static func malformed() throws(WritingRefusal) -> [Structure] { throw .malformed }

    static func isOperation(_ structure: Structure, _ head: Head) -> Bool {
        if case .operation(head, _) = structure { true } else { false }
    }

    func node(_ kind: NodeKind) throws(WritingRefusal) -> Node {
        do {
            return Node(id: try ids.make(), kind: kind)
        } catch {
            throw .identitiesExhausted
        }
    }

    /// A part of a product: a part of the structure, or a number made by
    /// taking a sign off one.
    enum Item {
        case part(Int)
        case number(Structure)
    }

    /// A part already written as a row.
    func row(_ index: Int) throws(WritingRefusal) -> [Node] { try rows[index].get() }

    /// A part already written as an operand.
    func operand(_ index: Int) throws(WritingRefusal) -> [Node] { try operands[index].get() }

    /// The line's row: an equation, an inequality, a chain, a definition or a
    /// system may stand here.
    func line() throws(WritingRefusal) -> [Node] {
        switch parts[0] {
        case .operation(.define, _):
            return try defined(children[0][0]) + [try node(.defines)] + (try row(children[0][1]))
        case .operation(.system, _):
            var rows: [Slot] = []
            for part in children[0] {
                guard let row = try relation(part) else { throw .rowWithoutARelation }
                rows.append(Slot(row))
            }
            guard let system = SystemRows(rows) else { throw .tooLarge }
            return [try node(.system(system))]
        default:
            if let relation = try relation(0) { return relation }
            return try row(0)
        }
    }

    /// A part as a row with its signs in it: an equation, an inequality or a
    /// chain. `nil` for anything else.
    private func relation(_ index: Int) throws(WritingRefusal) -> [Node]? {
        let sign: NodeKind
        switch parts[index] {
        case .operation(.equation, _): sign = .equals
        case .operation(let head, _):
            guard let comparison = head.comparison else { return nil }
            sign = .comparison(comparison)
        default: return nil
        }
        let (left, right) = (children[index][0], children[index][1])
        guard let chain = parts[index].chain else { return try row(left) + [try node(sign)] + (try row(right)) }
        let first = children[left]
        return try row(first[0]) + [try node(.comparison(chain.signs[0]))] + (try row(first[1])) + [try node(sign)]
            + (try row(right))
    }

    /// A part as a row: a sum's terms joined by `+` and `−`, or a term.
    private func writeRow(_ index: Int) throws(WritingRefusal) -> [Node] {
        guard case .operation(.add, _) = parts[index] else { return try term(index) }
        let terms = children[index]
        var written = try term(terms[0])
        for term in terms.dropFirst() {
            if let rest = withoutLeadingSign(term) {
                written += [try node(.minus)] + (try product(rest))
            } else {
                written += [try node(.plus)] + (try self.term(term))
            }
        }
        return written
    }

    /// A term of a sum: a sum inside a sum is bracketed.
    private func term(_ index: Int) throws(WritingRefusal) -> [Node] {
        switch parts[index] {
        case .operation(.add, _): try operand(index)
        case .operation(.mul, _): try product(children[index].map(Item.part))
        default: try product([.part(index)])
        }
    }

    /// The items of a product that `a − items` reads back as the part:
    /// the part with the sign of its first operand taken off, or `nil` when
    /// it has none to take.
    private func withoutLeadingSign(_ index: Int) -> [Item]? {
        if let unsigned = Self.unsigned(parts[index]) { return [.number(unsigned)] }
        guard case .operation(.mul, _) = parts[index] else { return nil }
        let items = children[index]
        if parts[items[0]] == .minusOne, !Self.isNumber(parts[items[1]]) { return items.dropFirst().map(Item.part) }
        guard let unsigned = Self.unsigned(parts[items[0]]) else { return nil }
        return [.number(unsigned)] + items.dropFirst().map(Item.part)
    }

    /// A negative number with its sign taken off, or `nil`.
    static func unsigned(_ structure: Structure) -> Structure? {
        switch structure {
        case .whole(let number) where number.isNegative: .whole(number.negated)
        case .decimal(let number, let scale) where number.isNegative: .decimal(number.negated, scale: scale)
        default: nil
        }
    }

    static func isNumber(_ structure: Structure) -> Bool {
        switch structure {
        case .whole, .decimal: true
        default: false
        }
    }
}

extension Structure {
    static let minusOne = Structure.whole(WholeNumber(digits: "1", isNegative: true)!)
}
