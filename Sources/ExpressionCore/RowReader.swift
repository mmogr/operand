/// Reads one row's tokens to a structure by the rules of `ReadingRule`, in
/// one pass with loops, so a long row takes no more stack than a short one.
/// Only templates read their slots by calling back into `TreeReader`, and
/// those nest no deeper than the tree.
struct RowReader {
    let trees: TreeReader
    let slot: SlotReference

    /// The expression `part` holds, which is not empty and holds no `=`,
    /// `:=` or comma.
    func expression(_ part: ArraySlice<RowToken>) throws(ReadingRefusal) -> Built {
        var state = ExpressionState(reader: self)
        var index = part.startIndex
        while index < part.endIndex {
            if try state.takeOperator(part[index]) {
                index += 1
            } else {
                index = try state.takeFactor(part, at: index)
            }
        }
        let built = try state.finish(part)
        trees.record(
            Selection(slot: slot, range: (part.first?.range.lowerBound ?? 0)..<(part.last?.range.upperBound ?? 0)),
            built)
        return built
    }

    func place(_ token: RowToken) -> Selection {
        Selection(slot: slot, range: token.range)
    }
}

/// What has been read of an expression so far: the terms before the last
/// `+` or `−`, and the items of the product being read.
private struct ExpressionState {
    /// What joins the next factor to what came before.
    enum Join {
        case newTerm
        case times
        case divide
        case implied
    }

    let reader: RowReader
    var terms: [Built] = []
    var items: [Built] = []
    var join = Join.newTerm
    /// A `−` between terms, which negates the next term's first operand.
    var subtracting = false
    /// A `−` where an operand is due, which negates the operand after it.
    var negating = false
    var afterDivide = false
    /// The term's first items without the minus typed before them, and how
    /// many items there are with it; only where a term's minus stays before
    /// what a `÷` divides, and until a `÷` takes the minus off.
    var unsigned: (items: [Built], signedCount: Int)?
    /// Whether a `÷` took the minus off, so the term is −1 times its items.
    var isNegated = false
    var previous: RowToken?
    /// Where the term being read starts in the row.
    var termStart: Int?

    var expecting: Bool { join != .implied }

    /// Takes `token` if it is an operator or a sign, and says whether it did.
    /// One minus may follow `+`, `−`, `×` or `÷`; a sign after that minus,
    /// or `+` after any sign, is refused.
    mutating func takeOperator(_ token: RowToken) throws(ReadingRefusal) -> Bool {
        let afterSign = previous?.isSign == true
        if expecting, termStart == nil { termStart = token.range.lowerBound }
        switch token.kind {
        case .plus where !expecting, .minus where !expecting:
            terms.append(try term(at: reader.place(token)))
            reader.trees.record(
                Selection(slot: reader.slot, range: (termStart ?? 0)..<token.range.lowerBound), terms[terms.count - 1])
            termStart = nil
            (items, join, subtracting, negating, afterDivide) = ([], .newTerm, token.isMinus, false, false)
            (unsigned, isNegated) = (nil, false)
        case .minus where negating, .plus where afterSign: throw ReadingRefusal(.signAfterSign, reader.place(token))
        case .minus: negating = true
        case .times where !expecting: join = .times
        case .divide where !expecting: join = .divide
        case .factorial: throw ReadingRefusal(.factorialWithoutOperand, reader.place(token))
        case .degree: throw ReadingRefusal(.degreeNotOnANumber, reader.place(token))
        case .number, .name, .constant, .template: return false
        default: throw ReadingRefusal(.missingOperand, reader.place(token))
        }
        previous = token
        return true
    }

    /// Takes the operand at `index`, a call of a function defined above or
    /// one token, with the degree mark and the factorial
    /// mark after it, and says where the next token is.
    mutating func takeFactor(_ part: ArraySlice<RowToken>, at index: Int) throws(ReadingRefusal) -> Int {
        let token = part[index]
        if !expecting { try checkSideBySide(token, at: reader.place(token)) }
        if termStart == nil { termStart = token.range.lowerBound }
        let call = try reader.trees.call(in: part, at: index, of: reader.slot)
        let place = call?.place ?? reader.place(token)
        let primary = if let call { call.built } else { try reader.trees.primary(token, at: place) }
        let (factor, next) = try marked(primary, of: token, in: part, at: index + (call == nil ? 1 : 2))
        previous = part[next - 1]
        var factorItems = [factor]
        var foldable = next == index + 1 && token.isNumber
        var folded = false
        for negation in [negating, subtracting] where negation {
            let before = factorItems
            if foldable, let negated = factor.folded {
                factorItems = [negated]
                folded = true
            } else {
                factorItems = [.minusOne] + factorItems
            }
            foldable = false
            if join == .newTerm, reader.trees.signsBeforeDivision { unsigned = (before, factorItems.count) }
        }
        (negating, subtracting) = (false, false)
        if !folded {
            // The operand and the operand with its mark: each a part of what
            // the row reads to, unless a sign was folded into it.
            reader.trees.record(place, primary)
            reader.trees.record(
                Selection(slot: reader.slot, range: token.range.lowerBound..<part[next - 1].range.upperBound), factor)
        }
        if join == .divide {
            if let unsigned {
                items.replaceSubrange(..<unsigned.signedCount, with: unsigned.items)
                (self.unsigned, isNegated) = (nil, true)
            }
            let denominator = try product(factorItems, at: place)
            items = [try Built.operation(.div, [try product(items, at: place), denominator], at: place)]
        } else {
            items += factorItems
        }
        afterDivide = join == .divide || (afterDivide && join == .implied)
        join = .implied
        return next
    }

    /// The operand `primary`, read from `token`, with the degree mark and
    /// the factorial mark that follow it from `start`, and where the next
    /// token is.
    private func marked(
        _ primary: Built, of token: RowToken, in part: ArraySlice<RowToken>, at start: Int
    ) throws(ReadingRefusal) -> (Built, Int) {
        var (factor, next) = (primary, start)
        if next < part.endIndex, part[next].isDegree {
            guard token.isNumber else { throw ReadingRefusal(.degreeNotOnANumber, reader.place(part[next])) }
            factor = try Built.operation(.degrees, [factor], at: reader.place(part[next]))
            next += 1
        }
        if next < part.endIndex, part[next].isFactorial {
            if case .operation(.degrees, _) = factor.structure {
                throw ReadingRefusal(.factorialOfAnAngle, reader.place(part[next]))
            }
            factor = try Built.operation(.factorial, [factor], at: reader.place(part[next]))
            next += 1
            if next < part.endIndex, part[next].isFactorial {
                throw ReadingRefusal(.doubleFactorial, reader.place(part[next]))
            }
        }
        return (factor, next)
    }

    /// Refuses an operand straight after another that the two would draw as
    /// something else, or that calculators read differently.
    private func checkSideBySide(_ token: RowToken, at place: Selection) throws(ReadingRefusal) {
        if token.isNumber, previous?.isFactorial != true { throw ReadingRefusal(.numberAfterFactor, place) }
        if case .name(let name) = previous?.kind { try reader.trees.checkBrackets(token, after: name, at: place) }
        if afterDivide { throw ReadingRefusal(.impliedProductAfterDivide, place) }
        guard case .template(let node) = token.kind else { return }
        if case .power = node.kind, node.startsLikeANumber { throw ReadingRefusal(.powerAfterOperand, place) }
        if previous?.isNumber == true, case .fraction(let numerator, let denominator) = node.drawnFirst.kind,
            [numerator, denominator].allSatisfy({ !$0.nodes.isEmpty && $0.nodes.allSatisfy(\.kind.isPartOfANumber) })
        {
            throw ReadingRefusal(.mixedNumber, place)
        }
    }

    /// The expression read, once every token is taken.
    mutating func finish(_ part: ArraySlice<RowToken>) throws(ReadingRefusal) -> Built {
        if let previous, expecting { throw ReadingRefusal(.missingOperand, reader.place(previous)) }
        let range = (part.first?.range.lowerBound ?? 0)..<(part.last?.range.upperBound ?? 0)
        let whole = Selection(slot: reader.slot, range: range)
        terms.append(try term(at: whole))
        reader.trees.record(
            Selection(slot: reader.slot, range: (termStart ?? range.lowerBound)..<range.upperBound),
            terms[terms.count - 1])
        return terms.count == 1 ? terms[0] : try Built.operation(.add, terms, at: whole)
    }

    /// The term read, once every item of it is taken.
    private func term(at place: Selection) throws(ReadingRefusal) -> Built {
        try product(isNegated ? [.minusOne] + items : items, at: place)
    }

    /// The items as one factor, or a product of two or more.
    private func product(_ items: [Built], at place: Selection) throws(ReadingRefusal) -> Built {
        items.count == 1 ? items[0] : try Built.operation(.mul, items, at: place)
    }
}

extension Node {
    /// The node drawn first: this one, or for a power the node its base
    /// starts with, followed down through the powers that start it.
    var drawnFirst: Node {
        var node = self
        while case .power(let base, _) = node.kind, let first = base.nodes.first { node = first }
        return node
    }

    /// Whether the node drawn first is a digit, a point or a sign: it draws
    /// as one number with an operand before it.
    var startsLikeANumber: Bool {
        switch drawnFirst.kind {
        case .digit, .decimalPoint, .plus, .minus: return true
        default: return false
        }
    }
}

extension RowToken {
    var isSign: Bool {
        switch kind {
        case .plus, .minus: true
        default: false
        }
    }

    var isMinus: Bool { if case .minus = kind { true } else { false } }
    var isNumber: Bool { if case .number = kind { true } else { false } }
    var isFactorial: Bool { if case .factorial = kind { true } else { false } }
    var isDegree: Bool { if case .degree = kind { true } else { false } }
}
