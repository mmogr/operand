/// Writing products and the operands in them.
extension TreeWriter {
    /// A product's items in a row: side by side where reading takes them
    /// as a product, `×` where it would not (`needsTimes`), and a minus
    /// glued to the item after a leading −1 when that item is not a number.
    func product(_ items: [Item]) throws(WritingRefusal) -> [Node] {
        var written: [Node] = []
        var start = 0
        if items.count > 1, case .part(let first) = items[0], parts[first] == .minusOne, !isNumber(items[1]) {
            written.append(try node(.minus))
            start = 1
        }
        var previous: Item?
        for item in items[start...] {
            if let previous, needsTimes(previous, item) { written.append(try node(.times)) }
            switch item {
            case .part(let index): written += try operand(index)
            case .number(let number): written += try digits(number)
            }
            previous = item
        }
        return written
    }

    private func isNumber(_ item: Item) -> Bool {
        switch item {
        case .part(let index): Self.isNumber(parts[index])
        case .number: true
        }
    }

    /// Whether two items side by side would be refused or read otherwise,
    /// by the rule of `Structure.needsTimes(before:)`.
    private func needsTimes(_ previous: Item, _ next: Item) -> Bool {
        structure(previous).needsTimes(before: structure(next))
    }

    private func structure(_ item: Item) -> Structure {
        switch item {
        case .part(let index): parts[index]
        case .number(let number): number
        }
    }

    // A part as an operand. One case per head, so a new head is written
    // before this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    func writeOperand(_ index: Int) throws(WritingRefusal) -> [Node] {
        let held = children[index]
        switch parts[index] {
        case .whole, .decimal: return try digits(parts[index])
        case .name(let name): return [try node(.name(name))]
        case .constant(let constant): return [try node(.constant(constant))]
        case .matrix(let rows):
            // `held` checked the shape: rows of one width. The bounds are
            // checked here.
            let width = rows[0].count
            var cells: [[Slot]] = []
            for row in rows.indices {
                var entries: [Slot] = []
                for column in 0..<width { entries.append(try slot(held[row * width + column])) }
                cells.append(entries)
            }
            guard let matrix = MatrixCells(cells) else { throw .tooLarge }
            return [try node(.matrix(matrix))]
        case .function(let name, _):
            guard !Head.reserved.contains(name.text) else { throw .functionNameIsAHead }
            return [try node(.function(name, argument: Slot(try list(held, equations: false))))]
        case .operation(let head, _):
            switch head {
            case .add, .mul: return [try node(.brackets(Slot(try row(index))))]
            case .equation, .less, .greater, .lessOrEqual, .greaterOrEqual, .define: throw .relationInsideASlot
            case .system: throw .systemNotWhole
            case .matrixOf, .free, .anyWhole, .holding, .notEqual: throw .onlyInAnAnswer
            case .list: throw .listNotHeld
            case .tuple: return [try node(.brackets(Slot(try list(held, equations: true))))]
            case .div: return [try node(.fraction(numerator: try slot(held[0]), denominator: try slot(held[1])))]
            case .pow: return [try node(.power(base: try slot(held[0]), exponent: try slot(held[1])))]
            case .sqrt: return [try node(.root(index: nil, radicand: try slot(held[0])))]
            case .root: return [try node(.root(index: try slot(held[1]), radicand: try slot(held[0])))]
            case .abs:
                if case .matrix = parts[held[0]] { throw .barsAroundAMatrix }
                return [try node(.absoluteValue(try slot(held[0])))]
            case .factorial:
                if case .operation(.degrees, _) = parts[held[0]] { throw .factorialOfAnAngle }
                let written =
                    parts[index].bracketsItsOperand ? [try node(.brackets(try slot(held[0])))] : try operand(held[0])
                return written + [try node(.factorial)]
            case .degrees:
                guard Self.isNumber(parts[held[0]]), !parts[held[0]].isNegativeNumber else {
                    throw .degreeNotOnANumber
                }
                return try digits(parts[held[0]]) + [try node(.degree)]
            case .integral, .sum, .product, .limit, .limitFromLeft, .limitFromRight, .derivative:
                return [try node(try overVariable(head, held))]
            }
        }
    }

    /// A template over a variable: an integral, a sum, a product, a limit,
    /// from both sides or from one, or a derivative.
    private func overVariable(_ head: Head, _ held: [Int]) throws(WritingRefusal) -> NodeKind {
        guard case .name(let name) = parts[held[1]] else { throw .variableNotAName }
        let variable = Slot([try node(.name(name))])
        switch head {
        case .integral:
            let limits = held.count == 4 ? IntegralLimits(lower: try slot(held[2]), upper: try slot(held[3])) : nil
            return .integral(limits: limits, integrand: try slot(held[0]), variable: variable)
        case .sum, .product:
            let (body, lower, upper) = (try slot(held[0]), try slot(held[2]), try slot(held[3]))
            return head == .sum
                ? .sum(variable: variable, lowerLimit: lower, upperLimit: upper, body: body)
                : .product(variable: variable, lowerLimit: lower, upperLimit: upper, body: body)
        case .limit: return .limit(variable: variable, target: try slot(held[2]), body: try slot(held[0]))
        case .limitFromLeft, .limitFromRight:
            // The side is a sign raised after the target (`LimitSide`).
            let sign = Slot([try node(head == .limitFromLeft ? .minus : .plus)])
            let target = Slot([try node(.power(base: try slot(held[2]), exponent: sign))])
            return .limit(variable: variable, target: target, body: try slot(held[0]))
        default: return .derivative(variable: variable, body: try slot(held[0]))
        }
    }

    /// A slot holding a part.
    private func slot(_ index: Int) throws(WritingRefusal) -> Slot {
        Slot(try row(index))
    }

    /// Parts split by commas: a function's arguments, or a tuple's items,
    /// each of which may be an equation.
    private func list(_ items: [Int], equations: Bool) throws(WritingRefusal) -> [Node] {
        var written: [Node] = []
        for (place, item) in items.enumerated() {
            if place > 0 { written.append(try node(.comma)) }
            if equations, case .operation(.equation, _) = parts[item] {
                written += try row(children[item][0]) + [try node(.equals)] + (try row(children[item][1]))
            } else {
                written += try row(item)
            }
        }
        return written
    }

    /// What a definition defines: a name, or a function template of names.
    func defined(_ index: Int) throws(WritingRefusal) -> [Node] {
        switch parts[index] {
        case .name: return try operand(index)
        case .function:
            guard children[index].allSatisfy({ if case .name = parts[$0] { true } else { false } }) else {
                throw .definitionLeftSide
            }
            return try operand(index)
        default: throw .definitionLeftSide
        }
    }

    /// A number's digits, with a minus before a negative one and a point
    /// `scale` digits from the end of a decimal.
    func digits(_ number: Structure) throws(WritingRefusal) -> [Node] {
        let (whole, scale): (WholeNumber, Int?) =
            switch number {
            case .whole(let whole): (whole, nil)
            case .decimal(let unscaled, let scale): (unscaled, scale)
            default: throw .malformed
            }
        var text = whole.digits
        if let scale {
            if text.count <= scale { text = String(repeating: "0", count: scale - text.count + 1) + text }
            text.insert(".", at: text.index(text.endIndex, offsetBy: -scale))
        }
        var written = whole.isNegative ? [try node(.minus)] : []
        for character in text {
            written.append(try node(character == "." ? .decimalPoint : .digit(Digit(character.wholeNumberValue ?? 0)!)))
        }
        return written
    }
}
