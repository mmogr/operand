import ExpressionCore
import Testing

@testable import MathLayout

/// A system laid out as rows after one brace: the rows from the left, a baseline
/// each, a box for a blank one, the brace over them all, and every row reached by a
/// tap and given its carets.
struct SystemLayoutTests {
    /// Rows of one number, of a fraction, blank, and with two signs.
    private static func system(_ trees: Trees = Trees()) throws -> (ExpressionTree, Node) {
        let fraction = trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))
        let rows = [
            trees.row("x+y=3"), Slot([fraction, trees.node(.equals)] + trees.row("y").nodes), Slot(),
            Slot(
                trees.row("0").nodes + [trees.node(.comparison(.less))] + trees.row("x").nodes
                    + [trees.node(.comparison(.lessOrEqual))] + trees.row("300").nodes),
        ]
        let system = trees.node(.system(SystemRows(rows)!))
        return (try Trees.tree([system]), system)
    }

    private func boxes(_ count: Int, of system: Node, in layout: Layout) throws -> [LayoutBox] {
        try (0..<count).map { try #require(layout.box(.slot(.row($0), of: system))) }
    }

    @Test func theRowsStartAtOneLeftAndNoneMeetsTheNext() throws {
        let (tree, system) = try Self.system()
        let layout = Layout(tree, metrics: TestFont.metrics)
        let rows = try boxes(4, of: system, in: layout)
        #expect(rows.allSatisfy { near($0.frame.left, rows[0].frame.left) })
        #expect(Set(rows.map(\.frame.width)).count == 4)
        for (above, below) in zip(rows, rows.dropFirst()) {
            #expect(above.baseline < below.baseline)
            #expect(below.frame.top - above.frame.bottom >= NodeLayout.rowGap - 1e-9)
        }
        // The signs of the rows are where their rows put them.
        #expect(layout.pieces(of: .slot(.row(2), of: system)).map(\.kind) == [.emptySlot])
    }

    @Test func oneBraceCoversTheRowsAndStandsBeforeThem() throws {
        let (tree, system) = try Self.system()
        let layout = Layout(tree, metrics: TestFont.metrics)
        let rows = try boxes(4, of: system, in: layout)
        let pieces = layout.pieces(of: .node(system.id))
        #expect(pieces.map(\.kind) == [.delimiter(.openBrace)])
        #expect(pieces[0].frame.top <= rows[0].frame.top + 1e-9)
        #expect(pieces[0].frame.bottom >= rows[3].frame.bottom - 1e-9)
        #expect(near(rows[0].frame.left - pieces[0].frame.right, NodeLayout.braceGap))
        let line = try #require(layout.boxes.first)
        #expect(near(line.frame.right, rows.map(\.frame.right).max()!))
    }

    /// The rows are set as a matrix of one column is, down to the last gap.
    @Test func theRowsAreAsFarApartAsAMatrixsAre() throws {
        let trees = Trees()
        let rows = try Self.system(trees).1.kind.slots.map(\.slot)
        let system = trees.node(.system(SystemRows(rows)!))
        let matrix = trees.node(.matrix(MatrixCells(rows.map { [$0] })!))
        let baselines = try [system, matrix].map { node in
            let layout = Layout(try Trees.tree([node]), metrics: TestFont.metrics)
            return layout.boxes.filter { if case .slot(.slot(_, node.id)) = $0.content { true } else { false } }
                .map(\.baseline)
        }
        #expect(baselines[0].count == 4 && zip(baselines[0], baselines[1]).allSatisfy(near))
    }

    @Test func aTapInARowPutsTheCursorInItAndEveryPlaceHasASpotOfItsOwn() throws {
        let (tree, system) = try Self.system()
        let layout = Layout(tree, metrics: TestFont.metrics)
        for (row, box) in try boxes(4, of: system, in: layout).enumerated() {
            let cursor = layout.cursor(
                nearest: Point(across: box.frame.right - 0.1, down: box.frame.top + box.frame.height / 2))
            #expect(cursor.slot == .slot(.row(row), template: system.id), "row \(row)")
        }
        let spots = Set(tree.places.compactMap { layout.caret(at: $0).map { [$0.across, $0.top] } })
        #expect(spots.count == tree.places.count)
        let brace = try #require(layout.pieces(of: .node(system.id)).first?.frame)
        let before = layout.cursor(nearest: Point(across: brace.left, down: brace.top + brace.height / 2))
        #expect(before == Cursor(slot: .root, offset: 0))
    }

    @Test func aSystemOfTenRowsIsLaidOutWhole() throws {
        let trees = Trees()
        let system = trees.node(.system(SystemRows((0..<10).map { _ in trees.row("x=1") })!))
        let layout = Layout(try Trees.tree([system]), metrics: TestFont.metrics)
        let rows = try boxes(10, of: system, in: layout)
        let strut = NodeLayout.strut.ascent + NodeLayout.strut.descent
        #expect(near(rows[9].baseline - rows[0].baseline, 9 * strut))
        #expect(try #require(layout.pieces(of: .node(system.id)).first).frame.height >= 10 * strut - 1e-9)
    }
}
