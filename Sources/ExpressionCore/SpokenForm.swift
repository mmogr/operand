/// What VoiceOver reads for an expression, a selection, or where the cursor
/// is. A row that reads is spoken as its structure means it, so `2x²` is
/// "2 x squared", with a minus where it was typed unless the row is too deep
/// for that (`ExpressionTree.structureToSpeak`); a row that does not, such as
/// one half typed, is spoken node by node, each template by its phrase and
/// each of its slots spoken the same way, with "empty" for an empty slot.
/// Every phrase comes from one `SpokenLanguage` table.
extension ExpressionTree {
    /// The whole line, spoken.
    public func spokenForm(in language: SpokenLanguage = .english) -> String {
        Speaker(language: language).speak(root).text
    }

    /// A selection on its own, spoken; "empty" for an empty run, and an
    /// empty string when the tree has no such run.
    public func spokenForm(of selection: Selection, in language: SpokenLanguage = .english) -> String {
        guard contains(selection), let nodes = slot(selection.slot)?.nodes else { return "" }
        return Speaker(language: language).speak(Slot(Array(nodes[selection.range]))).text
    }

    /// Where the cursor is: the slot it is in, when that is not the line's
    /// own row, and what is before it, as "in the numerator, after x"; an
    /// empty string when the cursor names no place.
    public func spokenPlace(of cursor: Cursor, in language: SpokenLanguage = .english) -> String {
        guard contains(cursor), let nodes = slot(cursor.slot)?.nodes else { return "" }
        let speaker = Speaker(language: language)
        let position: String
        if nodes.isEmpty {
            position = language.text(.empty)
        } else if cursor.offset == 0 {
            position = language.text(.atStart)
        } else {
            let operand = operand(before: cursor)?.range ?? cursor.offset..<cursor.offset
            let before = operand.isEmpty ? cursor.offset - 1..<cursor.offset : operand
            position = language.text(.after, speaker.speak(Slot(Array(nodes[before]))).text)
        }
        // Every slot from the cursor's out to the line, so the numerator of
        // a numerator is not heard as the numerator.
        // A row of a system is said by its number, so with no "the".
        var slots: String?
        var isRow = false
        var reference = cursor.slot
        while case .slot(let role, let id) = reference, let place = location(of: id), let node = node(at: place) {
            let name = role.spoken(in: language, of: node.kind.slots.count)
            let isOfRow = if case .row = role { true } else { false }
            if slots == nil { isRow = isOfRow }
            slots = slots.map { language.text(isOfRow ? .ofRow : .ofSlot, $0, name) } ?? name
            reference = place.slot
        }
        guard let slots else { return position }
        return language.text(.place, language.text(isRow ? .inRow : .inSlot, slots), position)
    }
}

/// Speaking a slot: as its `structureToSpeak` when it reads on its own, else
/// node by node.
extension Speaker {
    func speak(_ slot: Slot) -> Spoken {
        guard !slot.nodes.isEmpty else { return Spoken(text: language.text(.empty), isLeaf: true) }
        if let tree = try? ExpressionTree(root: slot), let structure = tree.structureToSpeak { return speak(structure) }
        var words: [String] = []
        var leaf = false
        var index = 0
        while index < slot.nodes.count {
            let kind = slot.nodes[index].kind
            if kind.isPartOfANumber {
                var end = index
                var text = ""
                while end < slot.nodes.count, slot.nodes[end].kind.isPartOfANumber {
                    if case .digit(let digit) = slot.nodes[end].kind {
                        text += String(digit.value)
                    } else {
                        text += "."
                    }
                    end += 1
                }
                words.append(number(text).text)
                leaf = index == 0 && end == slot.nodes.count
                index = end
                continue
            }
            let spoken = node(slot.nodes[index])
            let followed = index + 1 < slot.nodes.count && slot.nodes[index + 1].kind.startsAnOperand
            words.append(followed ? spoken.beforeAFactor : spoken.text)
            leaf = slot.nodes.count == 1 && spoken.isLeaf
            index += 1
        }
        return Spoken(text: words.joined(separator: " "), isLeaf: leaf)
    }

    // One case per kind, with no `default`, so a new kind is spoken before
    // this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    private func node(_ node: Node) -> Spoken {
        switch node.kind {
        case .digit(let digit): return number(String(digit.value))
        case .decimalPoint: return number(".")
        case .name(let name): return Spoken(text: name.text, isLeaf: true)
        case .constant(let constant): return Spoken(text: language.text(constant.phrase), isLeaf: true)
        case .plus: return Spoken(text: language.text(.plus))
        case .minus: return Spoken(text: language.text(.minus))
        case .times: return Spoken(text: language.text(.times))
        case .divide: return Spoken(text: language.text(.dividedBy))
        case .equals: return Spoken(text: language.text(.equals))
        case .defines: return Spoken(text: language.text(.defines))
        case .comparison(let comparison): return Spoken(text: language.text(comparison.phrase))
        case .factorial: return Spoken(text: language.text(.factorialMark))
        case .degree: return Spoken(text: language.text(.degreeMark))
        case .comma: return Spoken(text: language.text(.comma))
        case .fraction(let numerator, let denominator): return fraction(speak(numerator), speak(denominator))
        case .power(let base, let exponent): return power(speak(base), speak(exponent))
        case .root(let index, let radicand): return root(index.map(speak), speak(radicand))
        case .function(let name, let argument): return function(name, speak(argument))
        case .absoluteValue(let contents): return absoluteValue(speak(contents))
        case .brackets(let contents): return bracketed(speak(contents))
        case .integral(let limits, let integrand, let variable):
            return integral(limits.map { (speak($0.lower), speak($0.upper)) }, speak(integrand), speak(variable))
        case .sum(let variable, let lower, let upper, let body):
            return sum(.sum, speak(variable), speak(lower), speak(upper), speak(body))
        case .product(let variable, let lower, let upper, let body):
            return sum(.product, speak(variable), speak(lower), speak(upper), speak(body))
        case .limit(let variable, let target, let body):
            // A target that names a side is said as what is approached.
            let sided = target.sidedTarget
            return limit(speak(variable), speak(sided?.approached ?? target), speak(body), from: sided?.side)
        case .derivative(let variable, let body): return derivative(speak(variable), speak(body))
        case .matrix(let cells): return matrix(cells.rows.map { $0.map(speak) })
        case .system(let system):
            let signs = system.rows.flatMap(\.nodes)
            return self.system(
                system.rows.map(speak),
                areEquations: !signs.contains { if case .comparison = $0.kind { true } else { false } })
        }
    }
}

extension NodeKind {
    /// Whether an operand can start with this node, so a factor before it
    /// is side by side with it.
    var startsAnOperand: Bool {
        switch self {
        case .plus, .minus, .times, .divide, .equals, .defines, .comparison, .factorial, .degree, .comma: false
        default: true
        }
    }
}

extension SlotRole {
    // The slot's name, a cell's with its row and column counted from 1,
    // and a row's with its place among the `count` there are. One
    // case per role, with no `default`, so a new role is named before this
    // compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    func spoken(in language: SpokenLanguage, of count: Int) -> String {
        switch self {
        case .numerator: language.text(.numerator)
        case .denominator: language.text(.denominator)
        case .base: language.text(.base)
        case .exponent: language.text(.exponent)
        case .index: language.text(.index)
        case .radicand: language.text(.radicand)
        case .argument: language.text(.argument)
        case .contents: language.text(.contents)
        case .lowerLimit: language.text(.lowerLimit)
        case .upperLimit: language.text(.upperLimit)
        case .integrand: language.text(.integrand)
        case .variable: language.text(.variable)
        case .target: language.text(.target)
        case .body: language.text(.body)
        case .cell(let row, let column): language.text(.cell, String(row + 1), String(column + 1))
        case .row(let row): language.text(.row, String(row + 1), String(count))
        }
    }
}
