import Testing

@testable import ExpressionCore

/// A matrix is built by touch: the template is a 2×2 of empty cells, rows
/// and columns are added and removed at the cursor within the bounds, and
/// next-slot moves across a row and then to the next.
struct MatrixEditTests {
    /// A line of `1 +` and a 2×2 matrix typed after it, the cursor in its
    /// first cell.
    static func matrix() throws -> (edited: Edited, ids: IdentitySource) {
        let ids = IdentitySource()
        var edited = try ExpressionTree.empty.applying(
            .insert(.digit(Digit(1)!)), at: .init(slot: .root, offset: 0), ids: ids)
        edited = try edited.tree.applying(.insert(.plus), at: edited.cursor, ids: ids)
        edited = try edited.tree.applying(
            .insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!)), at: edited.cursor, ids: ids)
        return (edited, ids)
    }

    static func cells(_ tree: ExpressionTree) -> MatrixCells? {
        for node in tree.root.nodes { if case .matrix(let cells) = node.kind { return cells } }
        return nil
    }

    static func cell(_ cursor: Cursor) -> (row: Int, column: Int)? {
        if case .slot(.cell(let row, let column), _) = cursor.slot { (row, column) } else { nil }
    }

    @Test func nextSlotMovesAcrossARowThenToTheNextAndOutAfterTheLast() throws {
        let (edited, _) = try Self.matrix()
        var cursor = edited.cursor
        var visited: [String] = []
        while let cell = Self.cell(cursor) {
            visited.append("\(cell.row)\(cell.column)")
            cursor = try #require(edited.tree.moving(cursor, .nextSlot))
        }
        #expect(visited == ["00", "01", "10", "11"])
        #expect(cursor == Cursor(slot: .root, offset: 3))
    }

    @Test func aRowIsAddedBelowAndAColumnToTheRightAndTheCursorGoesToTheNewCell() throws {
        let (start, ids) = try Self.matrix()
        let typed = try start.tree.applying(.insert(.digit(Digit(7)!)), at: start.cursor, ids: ids)
        let row = try typed.tree.applying(.addRow, at: typed.cursor)
        #expect(Self.cells(row.tree)?.size == MatrixSize(rows: 3, columns: 2))
        #expect(Self.cell(row.cursor)! == (1, 0) && row.cursor.offset == 0)
        let column = try row.tree.applying(.addColumn, at: row.cursor)
        #expect(Self.cells(column.tree)?.size == MatrixSize(rows: 3, columns: 3))
        #expect(Self.cell(column.cursor)! == (1, 1))
        let cells = try #require(Self.cells(column.tree))
        #expect(cells.rows[0][0].nodes.map(\.kind) == [.digit(Digit(7)!)])
        #expect(cells.rows.joined().filter { !$0.nodes.isEmpty }.count == 1)
        #expect(column.tree.root.nodes.map(\.id) == start.tree.root.nodes.map(\.id))
    }

    @Test func theCursorsRowOrColumnIsRemovedAndTheCursorGoesToTheCellInItsPlace() throws {
        let (start, _) = try Self.matrix()
        let matrix = try #require(start.tree.root.nodes.last).id
        let lastRow = Cursor(slot: .slot(.cell(row: 1, column: 1), template: matrix), offset: 0)
        let row = try start.tree.applying(.removeRow, at: lastRow)
        #expect(Self.cells(row.tree)?.size == MatrixSize(rows: 1, columns: 2))
        #expect(Self.cell(row.cursor)! == (0, 1))
        let column = try row.tree.applying(.removeColumn, at: row.cursor)
        #expect(Self.cells(column.tree)?.size == MatrixSize(rows: 1, columns: 1))
        #expect(Self.cell(column.cursor)! == (0, 0))
        #expect(column.tree.matrixEdits(at: column.cursor) == [.addRow, .addColumn])
        #expect(throws: MatrixEditRefusal.outsideTheSize) { try column.tree.applying(.removeRow, at: column.cursor) }
        #expect(throws: MatrixEditRefusal.outsideTheSize) { try column.tree.applying(.removeColumn, at: column.cursor) }
    }

    @Test func aMatrixAtTheLargestSizeTakesNoMoreRowsOrColumns() throws {
        var (edited, _) = try Self.matrix()
        while Self.cells(edited.tree)!.size.rows < MatrixCells.maximumRows {
            edited = try edited.tree.applying(.addRow, at: edited.cursor)
        }
        while Self.cells(edited.tree)!.size.columns < MatrixCells.maximumColumns {
            edited = try edited.tree.applying(.addColumn, at: edited.cursor)
        }
        #expect(edited.tree.matrixEdits(at: edited.cursor) == [.removeRow, .removeColumn])
        #expect(throws: MatrixEditRefusal.outsideTheSize) { try edited.tree.applying(.addRow, at: edited.cursor) }
    }

    @Test func outsideAMatrixNothingIsOfferedAndInsideATemplateInACellItsMatrixIs() throws {
        let (start, ids) = try Self.matrix()
        #expect(start.tree.matrixEdits(at: Cursor(slot: .root, offset: 0)).isEmpty)
        #expect(throws: MatrixEditRefusal.notInAMatrix) {
            try start.tree.applying(.addRow, at: Cursor(slot: .root, offset: 99))
        }
        let fraction = try start.tree.applying(.insertTemplate(.fraction), at: start.cursor, ids: ids)
        guard case .slot(.numerator, _) = fraction.cursor.slot else {
            Issue.record("the cursor is not in the fraction")
            return
        }
        let added = try fraction.tree.applying(.addColumn, at: fraction.cursor)
        #expect(Self.cells(added.tree)?.size == MatrixSize(rows: 2, columns: 3))
    }

    @Test func aRowPastTheTreesBoundsIsRefused() throws {
        let ids = IdentitySource()
        var digits: [Node] = []
        for _ in 0..<(ExpressionTree.maximumNodes - 5) {
            digits.append(Node(id: try ids.make(), kind: .digit(Digit(1)!)))
        }
        let matrix = Node(id: try ids.make(), kind: .matrix(MatrixCells(empty: MatrixSize(rows: 2, columns: 2)!)))
        let tree = try ExpressionTree(root: Slot(digits + [matrix]))
        let cell = Cursor(slot: .slot(.cell(row: 0, column: 0), template: matrix.id), offset: 0)
        #expect(throws: MatrixEditRefusal.tooLarge) { try tree.applying(.addRow, at: cell) }
        #expect(tree.matrixEdits(at: cell) == [.removeRow, .removeColumn])
    }

    /// Random matrix edits, among moves, from seeded draws: each gives a
    /// well-formed tree and a cursor in a cell of it, or is refused and
    /// leaves the tree as it was.
    @Test func everyMatrixEditGivesAWellFormedTreeAndACursorInACell() throws {
        for seed in UInt64(1)...20 {
            var random = SeededGenerator(seed: seed)
            var (edited, _) = try Self.matrix()
            var (tree, cursor) = (edited.tree, edited.cursor)
            for _ in 0..<200 {
                if Bool.random(using: &random) {
                    cursor = tree.moving(cursor, .nextSlot) ?? cursor
                    if Self.cell(cursor) == nil { cursor = tree.places.first { Self.cell($0) != nil }! }
                    continue
                }
                let edit = MatrixEdit.allCases.randomElement(using: &random)!
                guard let next = try? tree.applying(edit, at: cursor) else { continue }
                edited = next
                #expect(edited.tree.malformation == nil && edited.tree.contains(edited.cursor), "seed \(seed)")
                #expect(Self.cell(edited.cursor) != nil, "seed \(seed)")
                (tree, cursor) = (edited.tree, edited.cursor)
            }
        }
    }
}
