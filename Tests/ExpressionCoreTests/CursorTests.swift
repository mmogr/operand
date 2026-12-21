import Testing

@testable import ExpressionCore

/// One table: an expression with its starting place marked `|`, the moves,
/// and the place they reach.
struct CursorTests {
    struct Row {
        let start: String
        let moves: [CursorMove]
        let reached: String

        init(_ start: String, _ moves: [CursorMove], _ reached: String) {
            self.start = start
            self.moves = moves
            self.reached = reached
        }
    }

    static let rows: [Row] = [
        // An empty line has one place, and both ends are it.
        Row("|", [.right], "|"),
        Row("|", [.left], "|"),
        Row("|", [.nextSlot], "|"),
        // Along a row, and staying at its ends.
        Row("|12", [.right], "1|2"),
        Row("1|+x", [.right, .right], "1+x|"),
        Row("12|", [.right], "12|"),
        Row("|12", [.left], "|12"),
        Row("1+x|", [.left, .left, .left], "|1+x"),
        // Into a template, through its slots, and out past it.
        Row("|@frac(1;2)", [.right], "@frac(|1;2)"),
        Row("@frac(1|;2)", [.right], "@frac(1;|2)"),
        Row("@frac(1;2|)", [.right], "@frac(1;2)|"),
        Row("@frac(1;2)|", [.left], "@frac(1;2|)"),
        Row("@frac(1;|2)", [.left], "@frac(1|;2)"),
        Row("@frac(|1;2)", [.left], "|@frac(1;2)"),
        // Empty slots are places of their own.
        Row("|@frac(;)", [.right], "@frac(|;)"),
        Row("|@frac(;)", [.right, .right], "@frac(;|)"),
        Row("|@frac(;)", [.right, .right, .right], "@frac(;)|"),
        Row("@frac(;)|", [.left, .left, .left], "|@frac(;)"),
        Row("|@br()", [.right, .right], "@br()|"),
        // A slot left out is no place: a square root has only its radicand.
        Row("|@sqrt(x)", [.right], "@sqrt(|x)"),
        Row("@sqrt(x|)", [.right], "@sqrt(x)|"),
        Row("|@root(;x)", [.right, .right], "@root(;|x)"),
        // Nested templates, both ways.
        Row("@int(0;1;@frac(x|+1;2);x)", [.right, .right], "@int(0;1;@frac(x+1|;2);x)"),
        Row("@int(0;1;@frac(x+1|;2);x)", [.right], "@int(0;1;@frac(x+1;|2);x)"),
        Row("@int(0;1;@frac(x+1;2|);x)", [.right], "@int(0;1;@frac(x+1;2)|;x)"),
        Row("@int(0;1;@frac(x+1;2)|;x)", [.right], "@int(0;1;@frac(x+1;2);|x)"),
        Row("@int(0;1;@frac(x+1;2);|x)", [.left, .left], "@int(0;1;@frac(x+1;2|);x)"),
        Row("@int(0;1;|@frac(x+1;2);x)", [.left], "@int(0;1|;@frac(x+1;2);x)"),
        Row("@pow(@br(x+1)|;2)", [.left], "@pow(@br(x+1|);2)"),
        // Next-slot goes to the start of the following slot, and out past
        // the template from its last.
        Row("@frac(1|;2)", [.nextSlot], "@frac(1;|2)"),
        Row("@frac(1;|2)", [.nextSlot], "@frac(1;2)|"),
        Row("@frac(1;2|)", [.nextSlot], "@frac(1;2)|"),
        Row("@int(|0;1;x;x)", [.nextSlot, .nextSlot, .nextSlot], "@int(0;1;x;|x)"),
        Row("@int(|0;1;x;x)", [.nextSlot, .nextSlot, .nextSlot, .nextSlot], "@int(0;1;x;x)|"),
        Row("@int(x|;x)", [.nextSlot], "@int(x;|x)"),
        Row("@sum(|k;1;n;k)", [.nextSlot, .nextSlot], "@sum(k;1;|n;k)"),
        Row("@lim(x;0;|x)", [.nextSlot], "@lim(x;0;x)|"),
        Row("@sqrt(|x)", [.nextSlot], "@sqrt(x)|"),
        // Next-slot acts on the innermost template around the cursor.
        Row("@int(0;1;@frac(x|;2);x)", [.nextSlot], "@int(0;1;@frac(x;|2);x)"),
        Row("@int(0;1;@frac(x;|2);x)", [.nextSlot], "@int(0;1;@frac(x;2)|;x)"),
        Row("@int(0;1;@frac(x;2)|;x)", [.nextSlot], "@int(0;1;@frac(x;2);|x)"),
        // In the line's own slot no template is around the cursor, and
        // next-slot stays put, at either end or between.
        Row("1|+2", [.nextSlot], "1|+2"),
        Row("|1+@frac(2;3)", [.nextSlot], "|1+@frac(2;3)"),
        Row("1+@frac(2;3)|", [.nextSlot], "1+@frac(2;3)|"),
        // Constants, and the kinds not met above, along a row and in and out.
        Row("|π+ℯ*ⅈ-∞", [.right, .right, .right], "π+ℯ|*ⅈ-∞"),
        Row("|@prod(k;1;n;k)", [.right, .nextSlot, .nextSlot, .nextSlot], "@prod(k;1;n;|k)"),
        Row("@prod(k;1;n;k|)", [.right], "@prod(k;1;n;k)|"),
        Row("|@abs(-x)", [.right, .right, .right], "@abs(-x|)"),
        Row("@abs(-x|)", [.nextSlot], "@abs(-x)|"),
        Row("@sin(@cos(x)|)", [.right], "@sin(@cos(x))|"),
        Row("@sin(|@cos(x))", [.right, .left, .left], "|@sin(@cos(x))"),
        // A sequence of keys, as typed.
        Row("|1+@frac(2;3)", [.right, .right, .right, .nextSlot, .right], "1+@frac(2;3|)"),
        Row("@diff(x;@pow(x;2))|", [.left, .left, .left, .left, .nextSlot], "@diff(x;@pow(x;|2))"),
    ]

    @Test func eachRowOfTheTableReachesItsPlace() throws {
        for row in Self.rows {
            let (tree, first) = try TreeNotation.place(row.start)
            var cursor = first
            for move in row.moves {
                cursor = try #require(tree.moving(cursor, move), "\(row.start) \(row.moves)")
            }
            #expect(TreeNotation.text(tree, cursor: cursor) == row.reached, "\(row.start) \(row.moves)")
        }
    }

    @Test func aCursorKeepsItsPlaceThroughAnEditElsewhere() throws {
        let (tree, cursor) = try TreeNotation.place("@int(0;1;@frac(x+1;2|);x)")
        let integral = tree.root.nodes[0].id
        let edited = try tree.replacing(.slot(.lowerLimit, template: integral), with: Slot())
        #expect(edited.contains(cursor))
        #expect(TreeNotation.text(edited, cursor: cursor) == "@int(;1;@frac(x+1;2|);x)")
        let wrapped = try tree.replacing(.root, with: Slot([Node(id: NodeID(50), kind: .brackets(tree.root))]))
        #expect(TreeNotation.text(wrapped, cursor: cursor) == "@br(@int(0;1;@frac(x+1;2|);x))")
    }

    @Test func aCursorThatNamesNoPlaceIsNotMoved() throws {
        let tree = try TreeNotation.tree("@sqrt(x)+1")
        let root = tree.root.nodes[0].id
        let one = tree.root.nodes[2].id
        let nowhere = [
            Cursor(slot: .root, offset: -1), Cursor(slot: .root, offset: 4),
            Cursor(slot: .slot(.radicand, template: root), offset: 2),
            Cursor(slot: .slot(.index, template: root), offset: 0),
            Cursor(slot: .slot(.contents, template: one), offset: 0),
            Cursor(slot: .slot(.radicand, template: NodeID(99)), offset: 0),
        ]
        for cursor in nowhere {
            #expect(!tree.contains(cursor), "\(cursor)")
            for move in CursorMove.allCases {
                #expect(tree.moving(cursor, move) == nil, "\(cursor) \(move)")
            }
        }
    }
}
