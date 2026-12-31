/// What a line that does not read says, for each reason the reading refuses
/// it, worded in `Said`. The line marks the part the refusal is about
/// (`ReadingRefusal.place`), and the sentence says which sign, name or number
/// that is, and which side of a sign has nothing on it.
extension ReadingRefusal {
    /// The refusal with the sentence it has in `tree`, which was read with
    /// `names`.
    func said(in tree: ExpressionTree, with names: [Name: NameMeaning]) -> ReadingRefusal {
        ReadingRefusal(reason, place, says: Marked(reason, place, in: tree, with: names).sentence)
    }
}

/// The part of a tree that a refusal is about, and what is beside it.
private struct Marked {
    let reason: ReadingRefusal.Reason
    let place: Selection
    let tree: ExpressionTree
    let names: [Name: NameMeaning]
    let row: [Node]

    init(
        _ reason: ReadingRefusal.Reason, _ place: Selection, in tree: ExpressionTree, with names: [Name: NameMeaning]
    ) {
        (self.reason, self.place, self.tree, self.names) = (reason, place, tree, names)
        row = tree.slot(place.slot)?.nodes ?? []
    }

    // One case for each reason, with no `default`, so a new one is worded before
    // this compiles.
    var sentence: String {
        switch reason {
        case .emptyRow: Said.emptyLine
        case .emptySlot: Said.emptyBox
        case .missingOperand: missing
        case .malformedNumber: marked.contains { $0.kind.isDigit } ? Said.twoPoints : pointsAlone
        case .signAfterSign: Said.twoSigns
        case .numberAfterFactor: Said.numberAfterFactor(number)
        case .nameBeforeBrackets: Said.notDefinedBeforeBrackets(nameBefore)
        case .functionWithoutArguments: Said.functionAlone(name)
        case .powerInsideACall: Said.powerOfACall
        case .variableSpeltAsAFunction: Said.variableAsAFunction(name ?? nameBefore)
        case .wrongArgumentCount: Said.argumentCount(name ?? nameBefore, parameters)
        case .valueBeforeArguments: Said.valueWithAList(nameBefore)
        case .repeatedParameter: Said.repeatedParameter(name)
        case .impliedProductAfterDivide: Said.productAfterDivide
        case .factorialWithoutOperand: Said.missing(.before, "!")
        case .degreeNotOnANumber: Said.degreeNotOnANumber
        case .factorialOfAnAngle: Said.factorialOfAnAngle
        case .doubleFactorial: Said.twoFactorials
        case .barsAroundAMatrix: Said.barsAroundAMatrix
        case .leadingZero: Said.leadingZero
        case .powerAfterOperand: Said.powerAfterNumber
        case .mixedNumber: Said.mixedNumber
        case .relationInsideASlot: sign.map(Said.relationInside) ?? Said.relationInside
        case .moreThanOneRelation: Said.twoRelations
        case .rowWithoutARelation: Said.rowWithoutARelation
        case .definitionInARow: Said.definitionInARow
        case .systemNotWhole: Said.braceNotAlone
        case .definitionLeftSide: Said.definitionLeftSide
        case .commaOutsideAnArgumentList: Said.commaOutside
        case .variableNotAName: Said.notAName
        case .functionNameIsAHead: Said.reservedName(name)
        case .tooDeep: Said.tooDeep
        }
    }

    private var marked: ArraySlice<Node> { row[place.range.clamped(to: 0..<row.count)] }

    /// The one node marked, or `nil` where more are.
    private var node: Node? { marked.count == 1 ? marked.first : nil }

    /// Points with no digit are one that is alone, or one too many.
    private var pointsAlone: String { marked.count > 1 ? Said.twoPoints : Said.pointAlone }

    /// The name that is marked, or that the call that is marked is of.
    private var name: String? {
        switch node?.kind {
        case .name(let name), .function(let name, _): name.text
        default: nil
        }
    }

    /// The name straight before what is marked.
    private var nameBefore: String? {
        guard place.range.lowerBound > 0, place.range.lowerBound <= row.count,
            case .name(let name) = row[place.range.lowerBound - 1].kind
        else { return nil }
        return name.text
    }

    /// How many values the function marked takes, where a line above defines it.
    private var parameters: Int? {
        guard let name = (name ?? nameBefore).flatMap(Name.init), case .function(let count) = names[name] else {
            return nil
        }
        return count
    }

    /// The number that is marked, or `nil` for one too long to be said again.
    private var number: String? {
        let text = marked.map { if case .digit(let digit) = $0.kind { "\(digit.value)" } else { "." } }.joined()
        return text.count <= 8 ? text : nil
    }

    /// Which side of the sign that is marked has nothing on it.
    private var missing: String {
        guard let sign, let kind = node?.kind else { return Said.somethingMissing }
        let index = place.range.lowerBound
        let before = index == 0 ? nil : row[index - 1].kind
        let after = index + 1 < row.count ? row[index + 1].kind : nil
        // A minus needs nothing before it, and may be the sign of what is after.
        let isAloneBefore = kind != .minus && (before.map { kind.isSplitOff(from: $0) } ?? true)
        let isAloneAfter = after.map { $0 != .minus && kind.isSplitOff(from: $0) } ?? true
        switch (isAloneBefore, isAloneAfter) {
        case (true, true): return Said.missing(.each, sign)
        case (true, false): return Said.missing(.before, sign)
        case (false, true): return Said.missing(.after, sign)
        case (false, false): return Said.somethingMissing
        }
    }

    /// The sign that is marked, as it is drawn: `:=` is drawn `=` after `f(x)`.
    private var sign: String? {
        switch node?.kind {
        case .plus: "+"
        case .minus: "−"
        case .times: "×"
        case .divide: "÷"
        case .comma: "the comma"
        case .equals: "="
        case .defines: tree.definableFunction == nil ? ":=" : "="
        case .comparison(let comparison): comparison.sign
        default: nil
        }
    }
}

extension NodeKind {
    fileprivate var isDigit: Bool { if case .digit = self { true } else { false } }

    /// Whether `other`, beside this sign, leaves it with nothing on that side.
    /// Beside a sign of a relation, or a comma, an operator is a part of what is
    /// there.
    fileprivate func isSplitOff(from other: NodeKind) -> Bool {
        if other.isRelation || other == .comma { return true }
        switch other {
        case .plus, .minus, .times, .divide: return !isRelation && self != .comma
        default: return false
        }
    }
}
