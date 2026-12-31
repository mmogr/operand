import ExpressionCore

/// An operation offered on a selection, as a badge: the operation, the
/// arguments it is to be given beside the selection's meaning, one for each
/// of its parameters but a replacement, and the badge's text.
public struct Offer: Hashable, Sendable {
    public let operation: OperationID
    public let arguments: [Structure]
    /// The operation's name, then the variable's for one that takes a
    /// variable, as "Solve for x".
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
    /// the order the names first appear in it (`freeNames`). A level with no
    /// meaning is offered none.
    public static func offers(for level: SelectionLevel) -> [Offer] {
        guard let meaning = level.meaning else { return [] }
        let names = meaning.freeNames
        let applying = operations.filter { $0.target.holds(meaning, freeNames: names) }
        let likeliest: [Operation.Target] = meaning.holdsMatrix ? [] : [.closedExpression]
        return (applying.filter { likeliest.contains($0.target) } + applying.filter { !likeliest.contains($0.target) })
            .flatMap { offers(of: $0, names: names) }
    }

    /// What is said of `level` in place of badges, or `nil` when there is
    /// nothing to say: that an inequality, a chain included, or a system is kept as
    /// it is typed, as no operation takes one.
    public static func sentence(for level: SelectionLevel) -> String? {
        guard let meaning = level.meaning else { return nil }
        if case .operation(.system, _) = meaning { return Said.systemIsKept }
        return meaning.isInequality ? Said.inequalityIsKept : nil
    }

    /// The badges of an operation that applies, for a meaning in which
    /// `names` are free. A replacement, the last parameter of an operation
    /// that takes one, is left to be asked for.
    private static func offers(of operation: Operation, names: [Name]) -> [Offer] {
        var lists: [(arguments: [Structure], variable: Name?)] = [([], nil)]
        for parameter in operation.parameters {
            switch parameter {
            case .variable:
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
                badge: operation.badge(for: list.variable),
                replacing: operation.parameters.contains(.replacement) ? list.variable : nil)
        }
    }
}

extension Operation.Target {
    /// Whether `meaning`, in which `freeNames` are free, is what the target
    /// names.
    func holds(_ meaning: Structure, freeNames: [Name]) -> Bool {
        switch meaning {
        case .operation(.equation, _): return self == .equation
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
