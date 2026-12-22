import ExpressionCore

/// An operation offered on a selection, as a badge: the operation, the
/// arguments it is to be given beside the selection's meaning, one for each
/// of its parameters, and the badge's text.
public struct Offer: Hashable, Sendable {
    public let operation: OperationID
    public let arguments: [Structure]
    /// The operation's name, then the variable's for one that takes a
    /// variable, as "Solve for x".
    public let badge: String
}

extension OperationTable {
    /// The operations that apply to `level`, as badges. They come in the
    /// table's order, and an operation that takes a variable comes once for
    /// each name free in the level's meaning, in the order the names first
    /// appear in it (`freeNames`). A level with no meaning is offered none.
    public static func offers(for level: SelectionLevel) -> [Offer] {
        guard let meaning = level.meaning else { return [] }
        let names = meaning.freeNames
        return operations.filter { $0.target.holds(meaning, freeNames: names) }.flatMap { offers(of: $0, names: names) }
    }

    /// The badges of an operation that applies, for a meaning in which
    /// `names` are free: none for one that takes a replacement, which no
    /// selection gives.
    private static func offers(of operation: Operation, names: [Name]) -> [Offer] {
        var lists: [(arguments: [Structure], variable: Name?)] = [([], nil)]
        for parameter in operation.parameters {
            switch parameter {
            case .variable:
                lists = lists.flatMap { list in names.map { (list.arguments + [.name($0)], $0) } }
            case .significantDigits(let count), .order(let count):
                let number = Structure.whole(WholeNumber(digits: String(count))!)
                lists = lists.map { ($0.arguments + [number], $0.variable) }
            case .replacement: lists = []
            }
        }
        return lists.map { list in
            Offer(
                operation: operation.id, arguments: list.arguments,
                badge: list.variable.map { "\(operation.name) \($0.text)" } ?? operation.name)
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
        case .operation(.define, _), .operation(.list, _), .operation(.tuple, _): return false
        case .whole, .decimal: return self == .expression
        case .name, .constant: return self == .expression || (self == .closedExpression && freeNames.isEmpty)
        case .operation(let head, _) where self == .head(head): return true
        case .operation, .function:
            return self == .expression || self == .compoundExpression
                || (self == .closedExpression && freeNames.isEmpty)
        }
    }
}
