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

    /// Whether two items side by side would be refused or read otherwise:
    /// what is drawn first being a number or a sign after an operand, or a
    /// fraction of two plain numbers after a number (`drawnFirst` follows
    /// powers' bases down), and brackets after a name.
    private func needsTimes(_ previous: Item, _ next: Item) -> Bool {
        guard case .part(let index) = next else { return true }
        let first = drawnFirst(index)
        switch (parts[first], children[first]) {
        case (.whole, _), (.decimal, _): return true
        case (.operation(.div, _), let held) where isNumber(previous):
            if held.allSatisfy({ Self.isNumber(parts[$0]) && Self.unsigned(parts[$0]) == nil }) { return true }
        default: break
        }
        guard case .part(let before) = previous, case .name = parts[before] else { return false }
        return startsWithBrackets(index)
    }

    /// The part drawn first when the part at `start` is written as an
    /// operand: followed down through a factorial's operand, a power's base,
    /// a sum's first term and a product's first item where each is written
    /// with no brackets, and stopping at anything else, brackets included.
    private func drawnFirst(_ start: Int) -> Int {
        // What the part at `index` is written as: an operand, a term of a
        // sum, or a row of its own.
        enum Written {
            case operand
            case term
            case row
        }
        var (index, written) = (start, Written.operand)
        while true {
            switch (parts[index], written) {
            case (.operation(.add, _), .row): (index, written) = (children[index][0], .term)
            case (.operation(.mul, _), .row), (.operation(.mul, _), .term):
                (index, written) = (children[index][0], .operand)
            case (.operation(.factorial, _), _) where !bracketsItsOperand(index):
                (index, written) = (children[index][0], .operand)
            case (.operation(.pow, _), _): (index, written) = (children[index][0], .row)
            default: return index
            }
        }
    }

    /// Whether the part, written as an operand, starts with brackets.
    private func startsWithBrackets(_ index: Int) -> Bool {
        switch parts[index] {
        case .operation(.add, _), .operation(.mul, _), .operation(.tuple, _): true
        case .operation(.factorial, _): bracketsItsOperand(index) || startsWithBrackets(children[index][0])
        default: false
        }
    }

    /// Whether a factorial writes its operand in brackets: anything but a
    /// number with no sign, a name, a constant or a template, and another
    /// factorial, since two marks in a row are refused.
    private func bracketsItsOperand(_ index: Int) -> Bool {
        switch parts[children[index][0]] {
        case .whole(let number), .decimal(let number, _): number.isNegative
        case .name, .constant, .function: false
        case .operation(let head, _): [.add, .mul, .equation, .define, .list, .factorial].contains(head)
        case .matrix: true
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
        case .matrix: throw .matrixNotYetHeld
        case .function(let name, _):
            guard !Head.reserved.contains(name.text) else { throw .functionNameIsAHead }
            return [try node(.function(name, argument: Slot(try list(held, equations: false))))]
        case .operation(let head, _):
            switch head {
            case .add, .mul: return [try node(.brackets(Slot(try row(index))))]
            case .equation, .define: throw .relationInsideASlot
            case .list: throw .listNotHeld
            case .tuple: return [try node(.brackets(Slot(try list(held, equations: true))))]
            case .div: return [try node(.fraction(numerator: try slot(held[0]), denominator: try slot(held[1])))]
            case .pow: return [try node(.power(base: try slot(held[0]), exponent: try slot(held[1])))]
            case .sqrt: return [try node(.root(index: nil, radicand: try slot(held[0])))]
            case .root: return [try node(.root(index: try slot(held[1]), radicand: try slot(held[0])))]
            case .abs: return [try node(.absoluteValue(try slot(held[0])))]
            case .factorial:
                let written =
                    bracketsItsOperand(index) ? [try node(.brackets(try slot(held[0])))] : try operand(held[0])
                return written + [try node(.factorial)]
            case .integral, .sum, .product, .limit, .derivative: return [try node(try overVariable(head, held))]
            }
        }
    }

    /// A template over a variable: an integral, a sum, a product, a limit
    /// or a derivative.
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
