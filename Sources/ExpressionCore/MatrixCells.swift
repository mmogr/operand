/// A matrix's size: from 1×1 up to `MatrixCells.maximumRows` by
/// `MatrixCells.maximumColumns`, so a size out of range cannot be made.
public struct MatrixSize: Hashable, Sendable {
    public let rows: Int
    public let columns: Int

    /// `nil` unless both counts are from 1 to their maximum.
    public init?(rows: Int, columns: Int) {
        guard (1...MatrixCells.maximumRows).contains(rows), (1...MatrixCells.maximumColumns).contains(columns) else {
            return nil
        }
        (self.rows, self.columns) = (rows, columns)
    }
}

/// A matrix's cells: rows of slots, each row as long as the first, within
/// `MatrixSize`'s bounds, so a ragged, empty or oversized matrix cannot be
/// made. A cell's role is `SlotRole.cell(row:column:)`, counting from 0,
/// and its slots are in reading order a row at a time.
///
/// The bounds are 10 rows by 10 columns: more than any matrix typed by hand
/// on a phone, and few enough for a grid to stay on screen. Each cell counts
/// against `ExpressionTree.maximumNodes` as a node, so a tree of matrices
/// stays within `maximumEncodedBytes`.
public struct MatrixCells: Hashable, Sendable {
    public static let maximumRows = 10
    public static let maximumColumns = 10

    public let rows: [[Slot]]

    /// `nil` unless the rows make a matrix within the bounds.
    public init?(_ rows: [[Slot]]) {
        guard let columns = rows.first?.count, MatrixSize(rows: rows.count, columns: columns) != nil,
            rows.allSatisfy({ $0.count == columns })
        else { return nil }
        self.rows = rows
    }

    /// A matrix of `size` with every cell empty.
    public init(empty size: MatrixSize) {
        rows = Array(repeating: Array(repeating: Slot(), count: size.columns), count: size.rows)
    }

    public var size: MatrixSize {
        // Rows and columns are within the bounds by construction.
        MatrixSize(rows: rows.count, columns: rows[0].count)!
    }

    /// The cells in reading order, each with its role.
    var slots: [(role: SlotRole, slot: Slot)] {
        rows.enumerated().flatMap { row, cells in
            cells.enumerated().map { (SlotRole.cell(row: row, column: $0.offset), $0.element) }
        }
    }
}
