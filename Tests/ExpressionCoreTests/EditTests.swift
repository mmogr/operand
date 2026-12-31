import Testing

@testable import ExpressionCore

/// The key-by-place table of `Edit`, one row for each cell and for each
/// awkward place: the expression with its cursor marked `|` or its selection
/// marked `{` and `}`, the edit, and the expression and cursor it gives.
struct EditTests {
    struct Row {
        let start: String
        let edit: Edit
        let result: String

        init(_ start: String, _ edit: Edit, _ result: String) {
            self.start = start
            self.edit = edit
            self.result = result
        }
    }

    static let two = Edit.insert(.digit(Digit(2)!))
    static let call = Edit.insertCall(Name("f")!, argument: Name("x")!)
    static let why = Edit.insert(.name(Name("y")!))

    static let rows: [Row] = [
        // Atoms at a cursor, wherever it is.
        Row("1|", two, "12|"), Row("|1", two, "2|1"), Row("x|", two, "x2|"),
        Row("1.5|", .insert(.decimalPoint), "1.5.|"),
        Row("|", .insert(.plus), "+|"), Row("|x", .insert(.minus), "-|x"), Row("@frac(1;|)", why, "@frac(1;y|)"),
        Row("2|", .insert(.constant(.pi)), "2π|"), Row("5|", .insert(.factorial), "5!|"),
        Row("@br(1|)", .insert(.comma), "@br(1,|)"), Row("a|", .insert(.defines), "a:=|"),
        Row("x|1", .insert(.equals), "x=|1"), Row("2|", .insert(.times), "2*|"), Row("6|", .insert(.divide), "6/|"),
        // A template at a cursor: every slot empty, the cursor in the first.
        Row("|", .insertTemplate(.fraction), "@frac(|;)"), Row("12|34", .insertTemplate(.fraction), "12@frac(|;)34"),
        Row("x|", .insertTemplate(.power), "x@pow(|;)"), Row("|", .insertTemplate(.squareRoot), "@sqrt(|)"),
        Row("|", .insertTemplate(.root), "@root(|;)"), Row("|", .insertTemplate(.function(Name("sin")!)), "@sin(|)"),
        Row("|", .insertTemplate(.absoluteValue), "@abs(|)"), Row("|", .insertTemplate(.brackets), "@br(|)"),
        Row("|", .insertTemplate(.integral), "@int(|;)"), Row("|", .insertTemplate(.definiteIntegral), "@int(|;;;)"),
        Row("|", .insertTemplate(.sum), "@sum(|;;;)"), Row("|", .insertTemplate(.product), "@prod(|;;;)"),
        Row("|", .insertTemplate(.limit), "@lim(|;;)"), Row("|", .insertTemplate(.derivative), "@diff(|;)"),
        Row("|", .insertTemplate(.matrix(MatrixSize(rows: 2, columns: 3)!)), "@mat2x3(|;;;;;)"),
        Row("{x}", .insertTemplate(.matrix(MatrixSize(rows: 2, columns: 2)!)), "@mat2x2(x;|;;)"),
        Row("x|", .insertTemplateOverOperand(.matrix(MatrixSize(rows: 1, columns: 1)!)), "@mat1x1(x)|"),
        Row("@frac(1;|)", .insertTemplate(.power), "@frac(1;@pow(|;))"),
        // A template over a selection: the run in the slot its kind names,
        // the cursor in the first empty slot, or past it when none is.
        Row("{x+1}", .insertTemplate(.fraction), "@frac(x+1;|)"), Row("1+{x}", .insertTemplate(.power), "1+@pow(x;|)"),
        Row("{x}", .insertTemplate(.squareRoot), "@sqrt(x)|"), Row("{x}", .insertTemplate(.root), "@root(|;x)"),
        Row("{x}", .insertTemplate(.function(Name("sin")!)), "@sin(x)|"),
        Row("{x}", .insertTemplate(.absoluteValue), "@abs(x)|"), Row("{x}", .insertTemplate(.brackets), "@br(x)|"),
        Row("{x}", .insertTemplate(.integral), "@int(x;|)"),
        Row("{x}", .insertTemplate(.definiteIntegral), "@int(|;;x;)"),
        Row("{k}", .insertTemplate(.sum), "@sum(|;;;k)"), Row("{k}", .insertTemplate(.product), "@prod(|;;;k)"),
        Row("{x}", .insertTemplate(.limit), "@lim(|;;x)"), Row("{x}", .insertTemplate(.derivative), "@diff(|;x)"),
        Row("1+{2*3}+4", .insertTemplate(.fraction), "1+@frac(2*3;|)+4"),
        Row("@frac({x};2)", .insertTemplate(.brackets), "@frac(@br(x)|;2)"),
        Row("1{}2", .insertTemplate(.fraction), "1@frac(|;)2"),
        // The power of e: its exponent empty, or the run.
        Row("2|x", .insertPowerOfE, "2@pow(ℯ;|)x"), Row("1+{x+2}", .insertPowerOfE, "1+@pow(ℯ;x+2)|"),
        // A call: the name and its argument in brackets, or the run in them.
        Row("|", call, "f@br(x)|"), Row("y=|", call, "y=f@br(x)|"), Row("2|+1", call, "2f@br(x)|+1"),
        Row("@int(|;x)", call, "@int(f@br(x)|;x)"), Row("1+{x+2}*3", call, "1+f@br(x+2)|*3"),
        Row("1{}2", call, "1f@br(x)|2"),
        // A limit's side: over the operand, or the run.
        Row("@lim(x;-12|;x)", .nameSide(.right), "@lim(x;-@pow(12;+)|;x)"),
        Row("@lim(x;{y+1};x)", .nameSide(.left), "@lim(x;@pow(y+1;-)|;x)"),
        // An atom over a selection replaces it.
        Row("1+{23}", .insert(.digit(Digit(4)!)), "1+4|"), Row("{@frac(1;2)}", why, "y|"),
    ]

    @Test func eachRowOfTheTableGivesItsTreeAndCursor() throws {
        for row in Self.rows {
            let edited: Edited
            if row.start.contains("{") {
                let (tree, selection) = try TreeNotation.selection(row.start)
                edited = try tree.applying(row.edit, over: selection, ids: IdentitySource(after: tree))
            } else {
                let (tree, cursor) = try TreeNotation.place(row.start)
                edited = try tree.applying(row.edit, at: cursor, ids: IdentitySource(after: tree))
            }
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == row.result, "\(row.start) \(row.edit)")
            #expect(edited.tree.contains(edited.cursor), "\(row.start) \(row.edit)")
        }
    }

    @Test func aNewNodeTakesTheSourcesNextIdentityAndNoOtherNodeChanges() throws {
        let (tree, cursor) = try TreeNotation.place("x+@frac(1|;2)")
        let ids = IdentitySource(first: 40)
        let edited = try tree.applying(.insertTemplate(.power), at: cursor, ids: ids)
        #expect(ids.next == 41)
        let inserted = try #require(edited.tree.location(of: NodeID(40)))
        #expect(inserted.offset == 1)
        for id in 1...5 { #expect(edited.tree.location(of: NodeID(id)) == tree.location(of: NodeID(id)), "\(id)") }
    }

    @Test func anEditThatCannotBeMadeIsRefusedByName() throws {
        let (tree, cursor) = try TreeNotation.place("1|")
        let ids = IdentitySource(after: tree)
        #expect(throws: TreeEditError.noSuchPlace) {
            try tree.applying(Self.two, at: Cursor(slot: .root, offset: 2), ids: ids)
        }
        #expect(throws: TreeEditError.noSuchPlace) {
            try tree.applying(Self.two, over: Selection(slot: .root, range: 0..<2), ids: ids)
        }
        #expect(throws: TreeEditError.noSuchPlace) {
            try tree.applying(Self.two, over: Selection(slot: .root, range: -1..<0), ids: ids)
        }
        #expect(throws: TreeEditError.identitiesExhausted) {
            try tree.applying(Self.two, at: cursor, ids: IdentitySource(first: NodeID.maximum + 1))
        }
        let deepest = try ExpressionTree(root: TreeBoundsTests.nested(ExpressionTree.maximumDepth))
        let inner = Cursor(slot: .slot(.contents, template: NodeID(ExpressionTree.maximumDepth)), offset: 0)
        #expect(throws: TreeEditError.malformed(.tooDeep)) {
            try deepest.applying(.insertTemplate(.brackets), at: inner, ids: IdentitySource(after: deepest))
        }
        let longest = try TreeBoundsTests.longest()
        #expect(throws: TreeEditError.malformed(.tooManyNodes)) {
            try longest.applying(Self.two, at: Cursor(slot: .root, offset: 0), ids: IdentitySource(after: longest))
        }
    }
}
