import TestSupport
import Testing

@testable import ExpressionCore

/// A system is typed with one key and backspace: the key puts one in and adds its
/// rows, and backspace takes blank ones away. The tools add and remove its rows by
/// the rules of a matrix's.
struct SystemEditTests {
    private static let full = "@sys(" + String(repeating: "x=1;", count: 9) + "|)"

    /// Each line with `|` at the cursor, and what `edit` makes of it, or `nil`
    /// where it is refused.
    private func check(_ edit: Edit, _ cases: [(before: String, after: String?)]) throws {
        for (before, after) in cases {
            let (tree, cursor) = try TreeNotation.place(before)
            let edited = try? tree.applying(edit, at: cursor, ids: IdentitySource(after: tree))
            #expect(edited.map { TreeNotation.text($0.tree, cursor: $0.cursor) } == after, "\(before)")
            #expect(edited?.tree.malformation == nil)
        }
    }

    @Test func theKeyPutsInASystemAndAddsARowBelowTheCursors() throws {
        try check(
            .insertSystem,
            [
                ("|", "@sys(|;)"), ("@sys(|;)", "@sys(;|;)"), ("@sys(x=1|;y=2)", "@sys(x=1;|;y=2)"),
                ("@sys(x=1;y|=2)", "@sys(x=1;y=2;|)"), ("@sys(x=1;@frac(1;|2)=y;z)", "@sys(x=1;@frac(1;2)=y;|;z)"),
                // In a matrix in a row, it is still the system that has another.
                ("@sys(@mat1x1(|a)=x;y)", "@sys(@mat1x1(a)=x;|;y)"),
            ])
    }

    /// Of the lines that hold something, one relation or a chain is the first row
    /// of a system, whether or not it is all typed.
    @Test func aLineThatIsOneRelationIsTheFirstRowAndAnyOtherTakesNoSystem() throws {
        try check(
            .insertSystem,
            ["x+y=3", "y<x", "0<x≤3", "3≥x>1", "x+=", "f@br(x)=4"].map { ("|" + $0, "@sys(\($0);|)") })
        try check(
            .insertSystem,
            [
                "x", "x+1", "x=y=3", "1<x>0", "0<x=3", "0<x<y<3", "a:=5", "f@br(x):=@pow(x;2)", "x=1,y=2",
                "@br(x=1,y=2)", "@mat1x1(x=1)", "@sys(x=1;y=2)", "@sys(x=1;y=2)=3",
            ].map { ("|" + $0, nil) })
        try check(.insertSystem, [("@sys(x=1;y=2)|", nil), (Self.full, nil), ("@mat1x1(|)", nil)])
    }

    /// What was in the line keeps its identities, so its marks and the caret do.
    @Test func theRelationIsMovedIntoTheRowAsItIs() throws {
        let (tree, cursor) = try TreeNotation.place("x+@pow(y;2)=3|")
        let edited = try tree.applying(.insertSystem, at: cursor, ids: IdentitySource(after: tree))
        #expect(edited.tree.root.system?.rows.rows == [tree.root, Slot()])
    }

    /// With something selected it does what it does with the cursor at the start of
    /// that, and takes nothing away.
    @Test func overASelectionItTakesNothingAway() throws {
        for (before, after) in [("{x+y}=3", "@sys(x+y=3;|)"), ("@sys(x={1};y=2)", "@sys(x=1;|;y=2)")] {
            let (tree, selection) = try TreeNotation.selection(before)
            let edited = try tree.applying(.insertSystem, over: selection, ids: IdentitySource(after: tree))
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == after, "\(before)")
        }
        let (tree, whole) = try TreeNotation.selection("{@sys(x=1;y=2)}")
        #expect(throws: TreeEditError.takesNoSystem) {
            try tree.applying(.insertSystem, over: whole, ids: IdentitySource(after: tree))
        }
    }

    @Test func backspaceTakesABlankRowAwayAndTheLastButOneTheSystem() throws {
        try check(
            .backspace,
            [
                ("@sys(x=1;|;y=2)", "@sys(x=1|;y=2)"), ("@sys(x=1;y=2;|)", "@sys(x=1;y=2|)"),
                ("@sys(;;|)", "@sys(;|)"), ("@sys(;|;)", "@sys(|;)"),
                // The first has none above it, so what is typed next is in the first still.
                ("@sys(|;x=1;y=2)", "@sys(|x=1;y=2)"), ("@sys(|;;)", "@sys(|;)"),
                ("@sys(0<x≤3;|)", "0<x≤3|"), ("@sys(|;@frac(1;2)=x)", "|@frac(1;2)=x"), ("@sys(;|)", "|"),
                // One that holds anything stays, and so does its row.
                ("@sys(x=1;|y=2)", "@sys(x=1|;y=2)"), ("@sys(|x=1;y=2)", "|@sys(x=1;y=2)"),
                ("@sys(x=1;@frac(|;)=y;z)", "@sys(x=1;|=y;z)"),
            ])
    }

    @Test func theToolsAddAndRemoveARowAsTheyDoAMatrixs() throws {
        func edits(_ line: String) throws -> [MatrixEdit] {
            let (tree, cursor) = try TreeNotation.place(line)
            return tree.matrixEdits(at: cursor)
        }
        #expect(try edits("@sys(x=1|;y=2)") == [.addRow])
        #expect(try edits("@sys(x=1;@frac(1;|2)=x;y=2)") == [.addRow, .removeRow])
        #expect(try edits(Self.full) == [.removeRow])
        #expect(try edits("|@sys(x=1;y=2;)").isEmpty)
        #expect(try edits("@sys(@mat1x2(|a;b)=x;y;)") == [.addRow, .addColumn, .removeColumn])
        for (before, edit, after) in [
            ("@sys(x=1|;y=2)", MatrixEdit.addRow, "@sys(x=1;|;y=2)"), ("@sys(x|=1;y=2;)", .removeRow, "@sys(|y=2;)"),
            ("@sys(x=1;y=2;z|)", .removeRow, "@sys(x=1;|y=2)"),
        ] {
            let (tree, cursor) = try TreeNotation.place(before)
            let edited = try tree.applying(edit, at: cursor)
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == after, "\(before)")
        }
        let (tree, cursor) = try TreeNotation.place("@sys(x=1|;y=2)")
        for edit in [MatrixEdit.removeRow, .addColumn, .removeColumn] {
            #expect(throws: MatrixEditRefusal.outsideTheSize) { try tree.applying(edit, at: cursor) }
        }
    }

    @Test func aRowPastTheTreesBoundsIsRefused() throws {
        let ids = IdentitySource()
        let plus = try (0..<(ExpressionTree.maximumNodes - 3)).map { _ in Node(id: try ids.make(), kind: .plus) }
        let system = Node(id: try ids.make(), kind: .system(SystemRows([Slot(plus), Slot()])!))
        let tree = try ExpressionTree(root: Slot([system]))
        let row = Cursor(slot: .slot(.row(1), template: system.id), offset: 0)
        #expect(throws: TreeEditError.takesNoSystem) { try tree.applying(.insertSystem, at: row, ids: ids) }
        #expect(tree.matrixEdits(at: row).isEmpty)
    }

    /// Drawn keys, tools and moves in a system: each gives a well-formed tree and a
    /// place in it, takes away no row that holds anything but by its tool, and
    /// leaves two to ten.
    @Test func everyDrawnEditGivesAWellFormedTreeAndKeepsWhatTheRowsHold() throws {
        var (rows, most) = (0, 0)
        for seed in UInt64(1)...40 {
            var random = SeededGenerator(seed: seed)
            var (tree, cursor) = try TreeNotation.place("@sys(0<x≤3;|;@frac(1;2)=y)")
            let ids = IdentitySource(after: tree)
            for _ in 0..<150 {
                let before = tree
                switch Int.random(in: 0..<6, using: &random) {
                case 0, 1:
                    guard let edited = try? tree.applying(.insertSystem, at: cursor, ids: ids) else { continue }
                    (tree, cursor) = (edited.tree, edited.cursor)
                    #expect(edited.tree.slot(cursor.slot)?.nodes.isEmpty == true, "seed \(seed)")
                    #expect(edited.tree.nodeCount == before.nodeCount, "seed \(seed)")
                    rows += 1
                case 2:
                    let isBlank = tree.slot(cursor.slot)?.nodes.isEmpty == true
                    let edited = try tree.applying(.backspace, at: cursor, ids: ids)
                    (tree, cursor) = (edited.tree, edited.cursor)
                    if isBlank { #expect(tree.nodeCount >= before.nodeCount - 1, "seed \(seed)") }
                case 3:
                    let edited = try tree.applying(
                        .insert([.name(Name("x")!), .equals, .comparison(.less)].randomElement(using: &random)!),
                        at: cursor, ids: ids)
                    (tree, cursor) = (edited.tree, edited.cursor)
                default: cursor = try #require(tree.places.randomElement(using: &random))
                }
                #expect(tree.malformation == nil && tree.contains(cursor), "seed \(seed)")
                most = max(most, tree.root.system?.rows.rows.count ?? 0)
            }
        }
        #expect(rows > 300 && most == SystemRows.maximum)
    }
}

extension ExpressionTree {
    /// How many nodes it holds, a row of a system being none.
    fileprivate var nodeCount: Int {
        var count = 0
        root.walk(in: .root) { node, _, _ in if case .system = node.kind {} else { count += 1 } }
        return count
    }
}
