/// Adding and removing a row or a column of the matrix the cursor is in, as the
/// tools beside the line offer them, so a matrix is built by touch
/// (docs/spec.md, Worksheet). The matrix is the innermost one whose cell holds
/// the cursor, however deep in the cell the cursor is.
///
/// A row is added below the cursor's row and a column to the right of its
/// column, each of empty cells, and the cursor goes to the start of the new
/// cell in its own column or row. Removing takes away the cursor's row or
/// column with what its cells hold, and the cursor goes to the start of the
/// cell that takes its place, or of the one before it when it was the last.
/// Every other node keeps its identity.
public enum MatrixEdit: Hashable, Sendable, CaseIterable {
    case addRow
    case addColumn
    case removeRow
    case removeColumn

    /// What the tools beside the line call it.
    public var name: String {
        switch self {
        case .addRow: "Add row"
        case .addColumn: "Add column"
        case .removeRow: "Remove row"
        case .removeColumn: "Remove column"
        }
    }
}

/// Why a matrix edit was refused. A refused edit leaves the tree as it was.
public enum MatrixEditRefusal: Error, Hashable, Sendable {
    /// The cursor is in no cell of a matrix, or names no place.
    case notInAMatrix
    /// The matrix would have more rows or columns than `MatrixCells` holds,
    /// or none.
    case outsideTheSize
    /// The tree would pass its bounds.
    case tooLarge
}

extension ExpressionTree {
    /// The matrix edits that can be made at `cursor`, in the order
    /// `MatrixEdit` lists them; none outside a matrix.
    public func matrixEdits(at cursor: Cursor) -> [MatrixEdit] {
        MatrixEdit.allCases.filter { (try? applying($0, at: cursor)) != nil }
    }

    /// The tree and cursor after `edit` at `cursor`, or the refusal that
    /// says why it cannot be made.
    public func applying(_ edit: MatrixEdit, at cursor: Cursor) throws(MatrixEditRefusal) -> Edited {
        guard contains(cursor), let cell = matrixCell(around: cursor), let location = location(of: cell.matrix),
            let held = slot(location.slot)?.nodes, case .matrix(let cells) = held[location.offset].kind
        else { throw .notInAMatrix }
        let (id, row, column) = (cell.matrix, cell.row, cell.column)
        var rows = cells.rows
        switch edit {
        case .addRow: rows.insert(Array(repeating: Slot(), count: cells.size.columns), at: row + 1)
        case .addColumn: rows = rows.map { $0[...column] + [Slot()] + $0[(column + 1)...] }
        case .removeRow: rows.remove(at: row)
        case .removeColumn:
            rows = rows.map { cells in cells.enumerated().filter { $0.offset != column }.map(\.element) }
        }
        guard let matrix = MatrixCells(rows) else { throw .outsideTheSize }
        var nodes = held
        nodes[location.offset] = Node(id: id, kind: .matrix(matrix))
        let tree: ExpressionTree
        do {
            tree = try replacing(location.slot, with: Slot(nodes))
        } catch {
            throw .tooLarge
        }
        let (toRow, toColumn) =
            switch edit {
            case .addRow: (row + 1, column)
            case .addColumn: (row, column + 1)
            case .removeRow, .removeColumn:
                (min(row, matrix.size.rows - 1), min(column, matrix.size.columns - 1))
            }
        return Edited(
            tree: tree, cursor: Cursor(slot: .slot(.cell(row: toRow, column: toColumn), template: id), offset: 0))
    }

    /// The innermost matrix whose cell holds `cursor`, and that cell's row
    /// and column.
    func matrixCell(around cursor: Cursor) -> MatrixCell? {
        var slot = cursor.slot
        while case .slot(let role, let id) = slot {
            if case .cell(let row, let column) = role { return MatrixCell(matrix: id, row: row, column: column) }
            guard let location = location(of: id) else { return nil }
            slot = location.slot
        }
        return nil
    }
}

/// A cell of a matrix: the matrix's identity, and the cell's row and
/// column.
struct MatrixCell {
    let matrix: NodeID
    let row: Int
    let column: Int
}
