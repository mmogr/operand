import EngineInterface
import ExpressionCore
import Operations

/// What the graph gave for a line that holds a marked point: its two
/// coordinates, and which are rounded. The line keeps it as it is edited,
/// until it is emptied, so a rounded coordinate has ≈ before it for as long
/// as it is the number the graph gave, and has it again when a key that
/// changed it is taken back.
public struct PointMark: Hashable, Sendable {
    public let across: Coordinate
    public let height: Coordinate

    public struct Coordinate: Hashable, Sendable {
        public let value: Structure
        public let isRounded: Bool

        public init(_ value: Structure, isRounded: Bool) {
            self.value = value
            self.isRounded = isRounded
        }
    }

    public init(across: Coordinate, height: Coordinate) {
        self.across = across
        self.height = height
    }
}

extension Line {
    /// Whether the line is still what the graph gave: the pair as it was, or
    /// one, or `p :=` before one, with a rounded coordinate as it was.
    public var isFromTheGraph: Bool {
        !roundedCoordinates.isEmpty
            || (point != nil && expression.root.nodes.count == 1 && coordinates.count == 2
                && coordinates.allSatisfy { $0.given.isStill($0.nodes) })
    }

    /// The first node of each coordinate that is rounded, before which ≈ is
    /// drawn and "approximately" said.
    public var rounded: Set<NodeID> { Set(roundedCoordinates.compactMap { $0.first?.id }) }

    /// The badges offered on `level` of a selection in the line: those of the
    /// operation table, and none on what holds any of a rounded coordinate,
    /// as the line a badge makes would show its digits as exact.
    public func offers(for level: SelectionLevel) -> [Offer] {
        let digits = roundedCoordinates.joined().map(\.id)
        guard !digits.isEmpty, let brackets = expression.brackets,
            let selected = expression.slot(level.selection.slot)?.nodes[level.selection.range].map(\.id)
        else { return OperationTable.offers(for: level, besides: valued, read: reading(on: level)) }
        return Set(selected).isDisjoint(with: digits + [brackets.id]) ? OperationTable.offers(for: level) : []
    }

    /// Whether the line is saved with what the graph gave: while it shows any
    /// of it, and while a rounded coordinate might come back.
    var savesPoint: Bool {
        isFromTheGraph || point.map { $0.across.isRounded || $0.height.isRounded } == true
    }

    private var roundedCoordinates: [ArraySlice<Node>] {
        coordinates.filter { $0.given.isRounded && $0.given.isStill($0.nodes) }.map(\.nodes)
    }

    /// Each coordinate of a line that is a pair, or defines a name as one,
    /// with what the graph gave for it; none for any other line.
    private var coordinates: [(nodes: ArraySlice<Node>, given: PointMark.Coordinate)] {
        guard let point else { return [] }
        let items = expression.bracketedItems
        return items.count == 2 ? Array(zip(items, [point.across, point.height])) : []
    }
}

extension PointMark.Coordinate {
    /// Whether `nodes` are the coordinate as it was given: the same number
    /// for one that is rounded, however its last zeros are typed, and
    /// otherwise the same expression.
    fileprivate func isStill(_ nodes: ArraySlice<Node>) -> Bool {
        guard let typed = Self.reading(nodes) else { return false }
        if typed == value { return true }
        guard isRounded, typed.isANumber, value.isANumber, let number = try? typed.exactValue() else { return false }
        return number == (try? value.exactValue())
    }

    fileprivate static func reading(_ nodes: ArraySlice<Node>) -> Structure? {
        guard let tree = try? ExpressionTree(root: Slot(Array(nodes))) else { return nil }
        return try? tree.read()
    }
}

extension Structure {
    fileprivate var isANumber: Bool {
        switch self {
        case .whole, .decimal: true
        default: false
        }
    }
}

extension Worksheet {
    /// Adds a line straight below `source` that holds the pair of `across`
    /// and `height`, each as it is or, if it is approximate, to the digits a
    /// decimal is shown with (`DecimalForm`).
    mutating func insertPoint(
        across: EngineResult.Form, height: EngineResult.Form, below source: LineID
    ) throws(ChangeRefusal) {
        guard let (section, index) = place(of: source) else { throw .noSuchLine(source) }
        guard lineCount < Self.maximumLines else { throw .tooManyLines }
        let pair = Structure.operation(.tuple, [across, height].map(\.shown)).withPowersOfE
        let tree: ExpressionTree
        do {
            tree = try ExpressionTree(writing: pair, ids: IdentitySource())
        } catch {
            throw .notWritten(error)
        }
        // What is kept is read from the line, so it is compared with what the
        // line is read as later.
        let values = tree.bracketedItems.compactMap(PointMark.Coordinate.reading)
        guard values.count == 2 else { throw .notWritten(.malformed) }
        var line = Line(id: LineID(try makeIdentity()), expression: tree, origin: nil)
        line.point = PointMark(
            across: .init(values[0], isRounded: across.isApproximate),
            height: .init(values[1], isRounded: height.isApproximate))
        sections[section].lines.insert(line, at: index + 1)
    }
}

extension EngineResult.Form {
    /// The form as a line holds it. One that is approximate is rounded
    /// though it is a whole number or a fraction, as each is on a curve that
    /// uses a rounded value.
    fileprivate var shown: Structure {
        guard isApproximate else { return expression }
        return (try? expression.exactValue()).map { .rounded($0) } ?? expression.roundingDecimals()
    }
}
