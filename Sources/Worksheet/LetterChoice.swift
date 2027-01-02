import ExpressionCore
import Operations

/// Which letters of a system it is to be solved for, as they are chosen: those Solve picks
/// itself until one is turned on or off. It is held beside the worksheet and is no part of
/// it, so nothing changes until the system is solved
/// (`Worksheet.operating(_:replacement:on:in:)`).
public struct LetterChoice: Hashable, Sendable {
    /// Every letter that can be found, in the order an answer gives them in.
    public let letters: [Name]
    public private(set) var chosen: Set<Name>
    public let selection: Selection
    public let source: LineID
    private let system: Structure
    private let known: Set<Name>

    /// `nil` where there is nothing to choose: for anything but a system of equations,
    /// for one that is solved for all its letters, as many as its rows or fewer, and for one
    /// with a letter that can only be a matrix.
    public init?(on level: SelectionLevel, in line: Line) {
        guard case .operation(.system, let rows)? = level.meaning,
            let letters = SystemLetters(of: .operation(.system, rows), besides: line.valued),
            letters.unknowns != letters.all || letters.all.count > rows.count,
            line.offers(for: level).contains(where: { $0.arguments.allSatisfy(Self.isOfLetters) })
        else { return nil }
        self.letters = letters.all
        chosen = Set(letters.unknowns)
        selection = level.selection
        source = line.id
        system = .operation(.system, rows)
        known = line.valued
    }

    /// Solve for those chosen, or `nil` while none is.
    public var offer: Offer? { OperationTable.offer(toSolve: system, for: chosen, besides: known) }

    private static func isOfLetters(_ argument: Structure) -> Bool {
        if case .operation(.matrixOf, _) = argument { false } else { true }
    }

    public mutating func toggle(_ name: Name) {
        guard letters.contains(name) else { return }
        chosen.formSymmetricDifference([name])
    }
}

extension Line {
    /// The names a line above gives a value, which are numbers here.
    var valued: Set<Name> { Set(names.filter { $0.value == .value }.keys) }

    /// What is said of `level` in place of badges, where none is offered for a reason worth
    /// saying (`OperationTable.sentence(for:besides:)`).
    public func sentence(for level: SelectionLevel) -> String? {
        OperationTable.sentence(for: level, besides: valued, read: reading(on: level))
    }

    /// What `level` says with the values above in it, where it is the whole of the line, or a
    /// whole row of the brace that is.
    func reading(on level: SelectionLevel) -> Structure? {
        if level.selection == Selection(slot: .root, range: 0..<expression.root.nodes.count) { return reading }
        guard let brace = expression.root.system, case .slot(.row(let row), brace.node.id) = level.selection.slot,
            case .operation(.system, let rows)? = reading, rows.count == brace.rows.rows.count,
            level.selection.range == 0..<brace.rows.rows[row].nodes.count
        else { return nil }
        return rows[row]
    }

    /// Whether `offer` is among the badges on `level`, or solves the system it is for other
    /// letters than its badge does.
    func isOffered(_ offer: Offer, on level: SelectionLevel) -> Bool {
        if offers(for: level).contains(offer) { return true }
        guard let meaning = level.meaning, let argument = offer.arguments.first, offer.operation == .solve else {
            return false
        }
        let names = if case .operation(.list, let items) = argument { items } else { [argument] }
        let chosen = Set(names.compactMap { if case .name(let name) = $0 { name } else { nil } })
        return OperationTable.offer(toSolve: meaning, for: chosen, besides: valued) == offer
    }
}
