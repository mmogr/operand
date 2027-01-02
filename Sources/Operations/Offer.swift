import ExpressionCore

/// An operation offered on a selection, as a badge: the operation, the
/// arguments it is to be given beside the selection's meaning, one for each
/// of its parameters but a replacement, and the badge's text.
public struct Offer: Hashable, Sendable {
    public let operation: OperationID
    public let arguments: [Structure]
    /// The operation's name, then the variable's for one that takes a
    /// variable, as "Solve for x", or each unknown's, as "Solve for x and y".
    public let badge: String
    /// The name the operation puts an expression in place of, when it takes
    /// one. No selection gives that expression, so the arguments are those
    /// before it, and a tap on the badge asks for it.
    public internal(set) var replacing: Name?
}

extension OperationTable {
    /// The operations that apply to `level`, as badges. They come in the
    /// table's order, but for one that is for a number alone, Approximate, which
    /// comes first there, as it is the likeliest to be wanted. An operation that
    /// takes a variable comes once for each name free in the level's meaning, in
    /// the order the names first appear in it (`freeNames`). A system is offered Solve once,
    /// for the unknowns `SystemLetters` picks: `known`, the names a line above gives a value,
    /// are numbers there. A level with no meaning is offered none.
    public static func offers(for level: SelectionLevel, besides known: Set<Name> = []) -> [Offer] {
        guard let meaning = level.meaning else { return [] }
        if case .operation(.system, _) = meaning {
            return SystemLetters(of: meaning, besides: known).map { [solving(for: $0.unknowns)] } ?? []
        }
        let names = meaning.freeNames
        let applying = operations.filter { $0.target.holds(meaning, freeNames: names) }
        let likeliest: [Operation.Target] = meaning.holdsMatrix ? [] : [.closedExpression]
        return (applying.filter { likeliest.contains($0.target) } + applying.filter { !likeliest.contains($0.target) })
            .flatMap { offers(of: $0, names: names) }
    }

    /// The badge that solves `system` for `names`, each a letter of it with no value above, in
    /// the order an answer has them in; `nil` for anything else, and for none.
    public static func offer(
        toSolve system: Structure, for names: Set<Name>, besides known: Set<Name> = []
    ) -> Offer? {
        guard let letters = SystemLetters(of: system, besides: known), !names.isEmpty,
            names.isSubset(of: letters.all)
        else { return nil }
        return solving(for: letters.all.filter(names.contains))
    }

    private static func solving(for names: [Name]) -> Offer {
        let argument = names.count == 1 ? Structure.name(names[0]) : .operation(.list, names.map(Structure.name))
        return Offer(
            operation: .solve, arguments: [argument],
            badge: badge(of: .solve, arguments: [argument]) ?? "")
    }

    /// What is said of `level` in place of badges, or `nil` when there is
    /// nothing to say: that an inequality, a chain included, or a system with one is kept as
    /// it is typed, as no operation takes one, or that a system has no letter to find.
    public static func sentence(for level: SelectionLevel, besides known: Set<Name> = []) -> String? {
        guard let meaning = level.meaning else { return nil }
        guard case .operation(.system, _) = meaning else { return meaning.isInequality ? Said.inequalityIsKept : nil }
        guard meaning.equationsOfASystem != nil else { return Said.systemWithAnInequalityIsNotSolved }
        guard SystemLetters(of: meaning, besides: known) == nil else { return nil }
        return meaning.freeNames.isEmpty ? Said.noLetterToFind : Said.everyLetterHasAValue
    }

    /// The badges of an operation that applies, for a meaning in which
    /// `names` are free. A replacement, the last parameter of an operation
    /// that takes one, is left to be asked for.
    private static func offers(of operation: Operation, names: [Name]) -> [Offer] {
        var lists: [(arguments: [Structure], variable: Name?)] = [([], nil)]
        for parameter in operation.parameters {
            switch parameter {
            case .variable, .unknowns:
                lists = lists.flatMap { list in names.map { (list.arguments + [.name($0)], $0) } }
            case .significantDigits(let count), .order(let count):
                let number = Structure.whole(WholeNumber(digits: String(count))!)
                lists = lists.map { ($0.arguments + [number], $0.variable) }
            case .replacement: break
            }
        }
        return lists.map { list in
            Offer(
                operation: operation.id, arguments: list.arguments,
                badge: operation.badge(for: list.variable.map { [$0] } ?? []),
                replacing: operation.parameters.contains(.replacement) ? list.variable : nil)
        }
    }
}

extension Operation.Target {
    /// Whether `meaning`, in which `freeNames` are free, is what the target
    /// names.
    func holds(_ meaning: Structure, freeNames: [Name]) -> Bool {
        switch meaning {
        case .operation(.equation, _): return self == .equations
        case .matrix(let rows): return self == .matrix || (self == .squareMatrix && rows.count == rows[0].count)
        case _ where meaning.isInequality: return false
        case .operation(.define, _), .operation(.list, _), .operation(.tuple, _), .operation(.system, _): return false
        case .whole, .decimal: return self == .expression
        case .name, .constant: return self == .expression || (self == .closedExpression && freeNames.isEmpty)
        case .operation(let head, _) where self == .head(head) || (self == .limit && head.isLimit): return true
        case .operation, .function:
            return self == .expression || self == .compoundExpression
                || (self == .closedExpression && freeNames.isEmpty)
        }
    }
}

extension Structure {
    /// Whether it is a matrix or has one in it, so that it may not come to a
    /// number, though no name is free in it.
    fileprivate var holdsMatrix: Bool {
        switch self {
        case .matrix: true
        case .operation(_, let parts), .function(_, let parts): parts.contains(where: \.holdsMatrix)
        case .whole, .decimal, .name, .constant: false
        }
    }
}
