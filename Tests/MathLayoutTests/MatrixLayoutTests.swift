import ExpressionCore
import Testing

@testable import MathLayout

/// A matrix laid out as a grid: columns aligned, rows on a baseline each,
/// square brackets grown to cover it, and every cell reached by a tap and
/// given its carets.
struct MatrixLayoutTests {
    /// A 2×3 matrix with a wide entry, a tall entry and an empty cell.
    static func matrix(_ trees: Trees = Trees()) throws -> (ExpressionTree, Node) {
        let fraction = trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))
        let cells = [
            [trees.row("1"), trees.row("12345"), Slot([fraction])],
            [trees.row("x+y"), Slot(), trees.row("3")],
        ]
        let matrix = trees.node(.matrix(MatrixCells(cells)!))
        return (try Trees.tree([trees.node(.name(Name("A")!)), trees.node(.equals), matrix]), matrix)
    }

    private func cell(_ row: Int, _ column: Int, of matrix: Node) -> BoxContent {
        .slot(.cell(row: row, column: column), of: matrix)
    }

    @Test func columnsAreAlignedAndRowsShareABaseline() throws {
        let (tree, matrix) = try Self.matrix()
        let layout = Layout(tree, metrics: TestFont.metrics)
        let boxes = try (0..<2).map { row in try (0..<3).map { try #require(layout.box(cell(row, $0, of: matrix))) } }
        for row in boxes { #expect(row.allSatisfy { near($0.baseline, row[0].baseline) }) }
        #expect(boxes[0][0].baseline < boxes[1][0].baseline)
        #expect(boxes[0].map(\.frame.bottom).max()! <= boxes[1].map(\.frame.top).min()! + 1e-9)
        for column in 0..<3 {
            let centres = boxes.map { $0[column].frame.left + $0[column].frame.width / 2 }
            #expect(near(centres[0], centres[1]), "column \(column)")
        }
        for column in 0..<2 {
            let right = boxes.map { $0[column].frame.right }.max()!
            let left = boxes.map { $0[column + 1].frame.left }.min()!
            #expect(left > right, "column \(column)")
        }
    }

    /// A matrix of `cells` laid out, and each cell's box, row by row.
    private func rows(_ cells: [[Slot]], as matrix: Node) throws -> (layout: Layout, boxes: [[LayoutBox]]) {
        let layout = Layout(try Trees.tree([matrix]), metrics: TestFont.metrics)
        let boxes = try cells.indices.map { row in
            try cells[row].indices.map { try #require(layout.box(cell(row, $0, of: matrix))) }
        }
        return (layout, boxes)
    }

    @Test func rowsOfFractionsAreAGapApartAndTheBracketsCoverThem() throws {
        let trees = Trees()
        let half = { Slot([trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))]) }
        let cells = [[half(), half()], [half(), trees.row("1")], [half(), half()]]
        let matrix = trees.node(.matrix(MatrixCells(cells)!))
        let (layout, boxes) = try rows(cells, as: matrix)
        for (above, below) in zip(boxes, boxes.dropFirst()) {
            let gap = below.map(\.frame.top).min()! - above.map(\.frame.bottom).max()!
            #expect(near(gap, NodeLayout.rowGap))
        }
        for bracket in layout.pieces(of: .node(matrix.id)) {
            #expect(bracket.frame.top <= boxes[0][0].frame.top + 1e-9)
            #expect(bracket.frame.bottom >= boxes[2][0].frame.bottom - 1e-9)
        }
    }

    @Test func rowsOfNumbersAreSetByTheirStrutsAlone() throws {
        let trees = Trees()
        let cells = [[trees.row("1"), trees.row("-2")], [trees.row("3.5"), trees.row("40")]]
        let (_, boxes) = try rows(cells, as: trees.node(.matrix(MatrixCells(cells)!)))
        let strut = NodeLayout.strut.ascent + NodeLayout.strut.descent
        #expect(near(boxes[1][0].baseline - boxes[0][0].baseline, strut))
        #expect(boxes[1][0].frame.top - boxes[0][0].frame.bottom > NodeLayout.rowGap)
    }

    @Test func aTapBetweenTwoRowsOfFractionsIsInTheNearerOne() throws {
        let trees = Trees()
        let half = { Slot([trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))]) }
        let cells = [[half()], [half()]]
        let matrix = trees.node(.matrix(MatrixCells(cells)!))
        let (layout, boxes) = try rows(cells, as: matrix)
        let tree = try Trees.tree([matrix])
        let (above, below) = (boxes[0][0].frame, boxes[1][0].frame)
        for (row, down) in [(0, above.bottom + NodeLayout.rowGap / 4), (1, below.top - NodeLayout.rowGap / 4)] {
            let cursor = layout.cursor(nearest: Point(across: above.left + above.width / 2, down: down))
            #expect(isIn(cursor.slot, cell: .slot(.cell(row: row, column: 0), template: matrix.id), tree), "\(row)")
        }
    }

    @Test func squareBracketsAreGrownToCoverTheGrid() throws {
        let (tree, matrix) = try Self.matrix()
        let layout = Layout(tree, metrics: TestFont.metrics)
        let pieces = layout.pieces(of: .node(matrix.id))
        #expect(pieces.map(\.kind) == [.delimiter(.openSquare), .delimiter(.closeSquare)])
        let cells = layout.boxes.filter { box in
            if case .slot(.slot(.cell, matrix.id)) = box.content { true } else { false }
        }
        #expect(cells.count == 6)
        for bracket in pieces {
            #expect(bracket.frame.top <= cells.map(\.frame.top).min()! + 1e-9)
            #expect(bracket.frame.bottom >= cells.map(\.frame.bottom).max()! - 1e-9)
        }
        #expect(pieces[0].frame.right <= cells.map(\.frame.left).min()! + 1e-9)
        #expect(pieces[1].frame.left >= cells.map(\.frame.right).max()! - 1e-9)
    }

    @Test func aTapInACellPutsTheCursorInItAndEveryPlaceHasACaret() throws {
        let (tree, matrix) = try Self.matrix()
        let layout = Layout(tree, metrics: TestFont.metrics)
        for row in 0..<2 {
            for column in 0..<3 {
                let frame = try #require(layout.box(cell(row, column, of: matrix))?.frame)
                let cursor = layout.cursor(
                    nearest: Point(across: frame.left + frame.width / 2, down: frame.top + frame.height / 2))
                let inCell = SlotReference.slot(.cell(row: row, column: column), template: matrix.id)
                #expect(isIn(cursor.slot, cell: inCell, tree), "\(row) \(column)")
            }
        }
        #expect(tree.places.allSatisfy { layout.caret(at: $0) != nil })
        // Two rows may have a caret at one x; each place has its own spot.
        let spots = Set(tree.places.map { [layout.caret(at: $0)!.across, layout.caret(at: $0)!.top] })
        #expect(spots.count == tree.places.count)
    }

    /// Whether `slot` is `cell` or a slot of a template inside it.
    private func isIn(_ slot: SlotReference, cell: SlotReference, _ tree: ExpressionTree) -> Bool {
        var reference = slot
        while reference != cell {
            guard case .slot(_, let id) = reference, let place = tree.location(of: id) else { return false }
            reference = place.slot
        }
        return true
    }

    @Test func aTapOnABracketPutsTheCursorBesideTheMatrix() throws {
        let (tree, matrix) = try Self.matrix()
        let layout = Layout(tree, metrics: TestFont.metrics)
        let brackets = layout.pieces(of: .node(matrix.id))
        let tapped = brackets.map {
            layout.cursor(
                nearest: Point(across: $0.frame.left + $0.frame.width / 2, down: $0.frame.top + $0.frame.height / 2))
        }
        // The matrix is the third node of `A = [...]`.
        #expect(tapped == [Cursor(slot: .root, offset: 2), Cursor(slot: .root, offset: 3)])
    }

    @Test func aOneByOneMatrixIsDrawnInSquareBrackets() throws {
        let trees = Trees()
        let matrix = trees.node(.matrix(MatrixCells([[trees.row("x")]])!))
        let layout = Layout(try Trees.tree([matrix]), metrics: TestFont.metrics)
        #expect(layout.pieces(of: .node(matrix.id)).map(\.kind) == [.delimiter(.openSquare), .delimiter(.closeSquare)])
    }

    @Test func aMatrixAsAPowersBaseIsDrawnWithNoRoundBrackets() throws {
        let trees = Trees()
        let matrix = trees.node(.matrix(MatrixCells([[trees.row("1"), trees.row("2")]])!))
        let power = trees.node(.power(base: Slot([matrix]), exponent: trees.row("2")))
        let layout = Layout(try Trees.tree([power]), metrics: TestFont.metrics)
        #expect(layout.pieces(of: .slot(.base, of: power)).isEmpty)
        #expect(layout.pieces(of: .node(power.id)).allSatisfy { $0.kind != .delimiter(.open) })
    }

    @Test func matricesOfTheLargestSizeNestedToTheDepthBoundAreLaidOutWhole() throws {
        let trees = Trees()
        let size = MatrixSize(rows: MatrixCells.maximumRows, columns: MatrixCells.maximumColumns)!
        var inner = trees.row("x")
        for _ in 0..<ExpressionTree.maximumDepth {
            var cells = MatrixCells(empty: size).rows
            cells[size.rows - 1][size.columns - 1] = inner
            inner = Slot([trees.node(.matrix(MatrixCells(cells)!))])
        }
        let tree = try ExpressionTree(root: inner)
        let layout = Layout(tree, metrics: TestFont.metrics)
        #expect(layout.boxes.count == contents(of: tree).count)
        #expect(layout.boxes.allSatisfy { $0.frame.width.isFinite && $0.frame.height.isFinite })
        #expect(tree.places.allSatisfy { layout.caret(at: $0) != nil })
    }
}
