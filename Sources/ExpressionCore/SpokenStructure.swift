/// Speaking a structure, as reading gives it: the form a row is spoken in
/// when it reads, so `2x²` is "2 x squared" and `x − 1` is "x minus 1".
///
/// Each part is spoken once, from the innermost out, so speaking never
/// calls itself once for each level of nesting, and a structure at the
/// depth bound is spoken on a small stack.
extension Speaker {
    func speak(_ structure: Structure) -> Spoken {
        StructureSpeaker(speaker: self, structure: structure).spoken[0]
    }

    /// A number, "negative" before it when it is below zero.
    func signed(_ number: WholeNumber, scale: Int?) -> Spoken {
        var text = number.digits
        if let scale {
            if text.count <= scale { text = String(repeating: "0", count: scale - text.count + 1) + text }
            text.insert(".", at: text.index(text.endIndex, offsetBy: -scale))
        }
        let spoken = self.number(text)
        guard number.isNegative else { return spoken }
        return Spoken(text: language.text(.negative, spoken.text), isLeaf: true, isNumber: true, isSigned: true)
    }
}

private struct StructureSpeaker {
    let speaker: Speaker
    /// The structure's parts, the whole first, each after the part that
    /// holds it, and the places of each part's children.
    private var parts: [Structure] = []
    private var children: [[Int]] = []
    private(set) var spoken: [Spoken] = []

    init(speaker: Speaker, structure: Structure) {
        self.speaker = speaker
        var pending = [(structure, -1, 0)]
        while let (part, parent, place) = pending.popLast() {
            let index = parts.count
            parts.append(part)
            let held: [Structure] =
                switch part {
                case .operation(_, let items), .function(_, let items): items
                case .matrix(let rows): rows.flatMap { $0 }
                case .whole, .decimal, .name, .constant: []
                }
            children.append(Array(repeating: 0, count: held.count))
            if parent >= 0 { children[parent][place] = index }
            pending += held.enumerated().reversed().map { ($0.element, index, $0.offset) }
        }
        spoken = Array(repeating: Spoken(text: ""), count: parts.count)
        for index in parts.indices.reversed() { spoken[index] = say(index) }
    }

    // One case per kind and head, so a new one is spoken before this
    // compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    private func say(_ index: Int) -> Spoken {
        let held = children[index].map { spoken[$0] }
        switch parts[index] {
        case .whole(let number): return speaker.signed(number, scale: nil)
        case .decimal(let number, let scale): return speaker.signed(number, scale: scale)
        case .name(let name): return Spoken(text: name.text, isLeaf: true)
        case .constant(let constant): return Spoken(text: speaker.language.text(constant.phrase), isLeaf: true)
        case .function(let name, _): return speaker.function(name, speaker.list(held))
        case .matrix(let rows):
            // The cells in reading order, a row at a time.
            var cells = held[...]
            return speaker.matrix(
                rows.map { row in
                    defer { cells = cells.dropFirst(row.count) }
                    return Array(cells.prefix(row.count))
                })
        case .operation(let head, let items):
            if let chain = parts[index].chain {
                // Its first two sides are said as the inequality they are.
                let sign = Spoken(text: speaker.language.text(chain.signs[1].phrase))
                return speaker.say(.chain, held[0], sign, held[1])
            }
            switch head {
            case .add: return terms(children[index])
            case .mul: return product(children[index])
            case .div: return speaker.fraction(held[0], held[1])
            case .pow: return speaker.power(held[0], held[1])
            case .sqrt: return speaker.root(nil, held[0])
            case .root: return speaker.root(held[1], held[0])
            case .abs: return speaker.absoluteValue(held[0])
            case .factorial: return speaker.factorial(held[0])
            case .degrees:
                // A number typed with a point and no places, as `5.°`, is
                // the whole number, so it is spoken "5 degrees".
                if case .decimal(let number, 0) = parts[children[index][0]] {
                    return speaker.degrees(speaker.signed(number, scale: nil))
                }
                return speaker.degrees(held[0])
            case .equation: return speaker.say(.equation, held[0], held[1])
            case .less: return speaker.say(.lessThan, held[0], held[1])
            case .greater: return speaker.say(.greaterThan, held[0], held[1])
            case .lessOrEqual: return speaker.say(.atMost, held[0], held[1])
            case .greaterOrEqual: return speaker.say(.atLeast, held[0], held[1])
            case .define: return speaker.say(.definition, held[0], held[1])
            case .system:
                return speaker.system(held, areEquations: items.allSatisfy { !$0.isInequality })
            case .list: return speaker.say(.list, speaker.list(held))
            // The rest only an answer has, and none of it is spoken as it stands: its
            // letters are put in first (`Structure.naming(wholeNumber:)`).
            case .tuple, .matrixOf, .free, .anyWhole, .holding, .notEqual: return speaker.bracketed(speaker.list(held))
            case .integral: return speaker.integral(held.count == 4 ? (held[2], held[3]) : nil, held[0], held[1])
            case .sum, .product: return speaker.sum(head, held[1], held[2], held[3], held[0])
            case .limit, .limitFromLeft, .limitFromRight:
                return speaker.limit(held[1], held[2], held[0], from: head.limitSide)
            case .derivative: return speaker.derivative(held[1], held[0])
            }
        }
    }

    /// A sum: a term with a sign said with "minus" in place of "plus".
    private func terms(_ terms: [Int]) -> Spoken {
        var words = [term(terms[0])]
        for item in terms.dropFirst() {
            if let unsigned = withoutSign(item) {
                words += [speaker.language.text(.minus), unsigned.text]
            } else {
                words += [speaker.language.text(.plus), term(item)]
            }
        }
        return Spoken(text: words.joined(separator: " "))
    }

    private func term(_ index: Int) -> String {
        if case .operation(.add, _) = parts[index] { return speaker.bracketed(spoken[index]).text }
        return spoken[index].text
    }

    /// The term with its sign taken off, or `nil` when it has none.
    private func withoutSign(_ index: Int) -> Spoken? {
        if let unsigned = unsigned(index) { return unsigned }
        guard case .operation(.mul, _) = parts[index], children[index].count > 1 else { return nil }
        let items = children[index]
        let rest = items.dropFirst().map { (spoken[$0], parts[$0]) }
        if parts[items[0]] == .minusOne, !parts[items[1]].isUnsignedNumber { return factors(rest) }
        guard let first = unsigned(items[0]) else { return nil }
        return factors([(first, parts[items[0]])] + rest)
    }

    /// A negative number spoken with its sign taken off, or `nil`.
    private func unsigned(_ index: Int) -> Spoken? {
        switch parts[index] {
        case .whole(let number) where number.isNegative: speaker.signed(number.negated, scale: nil)
        case .decimal(let number, let scale) where number.isNegative: speaker.signed(number.negated, scale: scale)
        default: nil
        }
    }

    /// A product: "negative" for a leading −1, except before a number with
    /// no sign, where "negative 1 times 3" is not heard as −3.
    private func product(_ items: [Int]) -> Spoken {
        let all = items.map { (spoken[$0], parts[$0]) }
        guard parts[items[0]] == .minusOne, items.count > 1, !parts[items[1]].isUnsignedNumber else {
            return factors(all)
        }
        return Spoken(text: speaker.language.text(.negative, factors(Array(all.dropFirst())).text))
    }

    /// Factors side by side, "times" where the writer puts `×`
    /// (`Structure.needsTimes(before:)`), a sum or a product among them in
    /// brackets, and a short phrase closed before another.
    private func factors(_ items: [(Spoken, Structure)]) -> Spoken {
        var words: [String] = []
        for (place, (part, item)) in items.enumerated() {
            if place > 0, items[place - 1].1.needsTimes(before: item) { words.append(speaker.language.text(.times)) }
            switch item {
            case .operation(.add, _), .operation(.mul, _): words.append(speaker.bracketed(part).text)
            default: words.append(place < items.count - 1 ? part.beforeAFactor : part.text)
            }
        }
        return Spoken(text: words.joined(separator: " "))
    }
}

extension Structure {
    fileprivate var isUnsignedNumber: Bool { isNumber && !isNegativeNumber }
}

extension Constant {
    var phrase: Phrase {
        switch self {
        case .pi: .piConstant
        case .euler: .euler
        case .imaginaryUnit: .imaginaryUnit
        case .infinity: .infinity
        case .wholeNumber: .wholeNumber
        }
    }
}
