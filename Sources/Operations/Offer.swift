import ExpressionCore

/// An operation offered on a selection, as a badge: the operation, the
/// arguments it is to be given beside the selection's meaning, one for each
/// of its parameters but a replacement, and the badge's text.
public struct Offer: Hashable, Sendable {
    public let operation: OperationID
    public let arguments: [Structure]
    /// The operation's name, then the variable's for one that takes a
    /// variable, as "Solve for x", or each unknown's, as "Solve for x and y", or
    /// "Solve for matrix X (3 × 2)".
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
    /// for the unknowns `SystemLetters` picks. `known`, the names a line above gives a value,
    /// are not solved for. A level with no meaning is offered none.
    ///
    /// Solve is for a matrix where a letter stands for one of a size that the others fix
    /// (`MatrixLetters`), for the letter as a number beside it where it may be either, and is not
    /// offered for one of no fixed size, nor for a number beside a letter that is sooner a
    /// matrix. `read` is the meaning with
    /// the values above in it, where there is one, as a matrix defined above is only a name in
    /// the level's.
    public static func offers(
        for level: SelectionLevel, besides known: Set<Name> = [], read: Structure? = nil
    ) -> [Offer] {
        guard let meaning = level.meaning else { return [] }
        let names = meaning.freeNames
        let unknown = names.filter { !known.contains($0) }
        let matrices = MatrixLetters(among: unknown, in: read ?? meaning)
        if case .operation(.system, _) = meaning {
            let given = names.flatMap { matrices.arguments[$0] ?? [] }
            let ofMatrices = given.filter(\.holdsMatrix).map(solving)
            guard let letters = SystemLetters(of: meaning, besides: known), matrices.mayAllBeNumbers,
                matrices.unfixed.isEmpty, matrices.leaveNoMatrix(beside: letters.unknowns)
            else { return ofMatrices }
            let ofNumbers = [solving(for: letters.unknowns)]
            return given.first?.holdsMatrix == true ? ofMatrices + ofNumbers : ofNumbers + ofMatrices
        }
        let applying = operations.filter { $0.target.holds(meaning, freeNames: names) }
        let likeliest: [Operation.Target] = meaning.holdsMatrix ? [] : [.closedExpression]
        return (applying.filter { likeliest.contains($0.target) } + applying.filter { !likeliest.contains($0.target) })
            .flatMap { offers(of: $0, names: $0.id == .solve ? unknown : names, matrices: matrices) }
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
        solving(for: names.count == 1 ? .name(names[0]) : .operation(.list, names.map(Structure.name)))
    }

    private static func solving(for unknowns: Structure) -> Offer {
        Offer(operation: .solve, arguments: [unknowns], badge: badge(of: .solve, arguments: [unknowns]) ?? "")
    }

    /// What is said of `level` in place of badges, or `nil` when there is
    /// nothing to say: that an inequality, a chain included, or a system with one is kept as
    /// it is typed, as no operation takes one, that the size of a matrix to find is not fixed,
    /// or that a system has no letter to find, or an equation none without a value above.
    public static func sentence(
        for level: SelectionLevel, besides known: Set<Name> = [], read: Structure? = nil
    ) -> String? {
        guard let meaning = level.meaning, offers(for: level, besides: known, read: read).isEmpty else { return nil }
        let names = meaning.freeNames
        let unknown = names.filter { !known.contains($0) }
        let unfixed = MatrixLetters(among: unknown, in: read ?? meaning).unfixed
        if let name = unknown.first(where: unfixed.contains) { return Said.sizeIsNotFixed(name) }
        switch meaning {
        case .operation(.system, _) where meaning.equationsOfASystem == nil:
            return Said.systemWithAnInequalityIsNotSolved
        case .operation(.system, _) where names.isEmpty: return Said.noLetterToFind
        case .operation(.system, _): return Said.everyLetterHasAValue
        case .operation(.equation, _): return names.isEmpty ? nil : Said.everyLetterHasAValue
        default: return meaning.isInequality ? Said.inequalityIsKept : nil
        }
    }

    /// The badges of an operation that applies, for a meaning in which
    /// `names` are free. A replacement, the last parameter of an operation
    /// that takes one, is left to be asked for.
    private static func offers(of operation: Operation, names: [Name], matrices: MatrixLetters) -> [Offer] {
        var lists: [(arguments: [Structure], variable: Name?)] = [([], nil)]
        for parameter in operation.parameters {
            switch parameter {
            case .variable:
                lists = lists.flatMap { list in names.map { (list.arguments + [.name($0)], $0) } }
            case .unknowns:
                let found = names.filter { !matrices.unfixed.contains($0) }
                lists = lists.flatMap { list in
                    found.flatMap { name in
                        (matrices.arguments[name] ?? [.name(name)])
                            .filter { $0.holdsMatrix || matrices.leaveNoMatrix(beside: [name]) }
                            .map { (list.arguments + [$0], name) }
                    }
                }
            case .significantDigits(let count), .order(let count):
                let number = Structure.whole(WholeNumber(digits: String(count))!)
                lists = lists.map { ($0.arguments + [number], $0.variable) }
            case .replacement: break
            }
        }
        return lists.map { list in
            Offer(
                operation: operation.id, arguments: list.arguments,
                badge: operation.badge(taking: list.arguments),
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
    /// Whether it is a matrix, or one that is asked for, or has one in it, so that it may not come to a
    /// number, though no name is free in it.
    var holdsMatrix: Bool {
        switch self {
        case .matrix, .operation(.matrixOf, _): true
        case .operation(_, let parts), .function(_, let parts): parts.contains(where: \.holdsMatrix)
        case .whole, .decimal, .name, .constant: false
        }
    }
}
