/// A system's rows, from the top down: from `minimum` to `maximum` of them,
/// so a system of one row or of eleven cannot be made. A row is a slot, its
/// role `SlotRole.row`, counting from 0, and holds what is typed in it: one
/// equation, one inequality or one chain when it reads, and nothing when it
/// is blank. A blank row is a row, held, drawn, saved and read back as any
/// other.
///
/// Ten is as many rows as a matrix has at most, and each row counts against
/// `ExpressionTree.maximumNodes` as a node, as a matrix's cell does.
public struct SystemRows: Hashable, Sendable {
    public static let minimum = 2
    public static let maximum = 10

    public let rows: [Slot]

    /// `nil` for fewer than `minimum` rows or more than `maximum`.
    public init?(_ rows: [Slot]) {
        guard (Self.minimum...Self.maximum).contains(rows.count) else { return nil }
        self.rows = rows
    }

    /// The rows in reading order, each with its role.
    var slots: [(role: SlotRole, slot: Slot)] {
        rows.enumerated().map { (.row($0.offset), $0.element) }
    }
}

extension Slot {
    /// The system that the row is, when it is that alone: where a system may
    /// stand is the whole of a line.
    public var system: (node: Node, rows: SystemRows)? {
        guard nodes.count == 1, case .system(let rows) = nodes[0].kind else { return nil }
        return (nodes[0], rows)
    }
}
