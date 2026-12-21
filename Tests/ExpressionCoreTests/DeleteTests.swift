import Testing

@testable import ExpressionCore

/// Backspace, one row for each place in the table of `Edit`: the expression
/// with its cursor marked `|` or its selection marked `{` and `}`, the
/// expression and cursor backspace gives, and what it did.
struct DeleteTests {
    struct Row {
        let start: String
        let result: String
        let effect: EditEffect

        init(_ start: String, _ result: String, _ effect: EditEffect) {
            self.start = start
            self.result = result
            self.effect = effect
        }
    }

    static let rows: [Row] = [
        // After an atom, or a template with every slot empty, it goes.
        Row("12|", "1|", .changed), Row("1+|x", "1|x", .changed), Row("@frac(1;2|)", "@frac(1;|)", .changed),
        Row("x@frac(;)|", "x|", .changed), Row("@sqrt()|", "|", .changed), Row("@int(;;;)|", "|", .changed),
        // After a template that holds anything, the cursor steps to the end
        // of its last slot, and nothing goes.
        Row("x@frac(1;2)|", "x@frac(1;2|)", .moved), Row("@frac(1;)|", "@frac(1;|)", .moved),
        Row("@int(0;1;@sin(x)|;x)", "@int(0;1;@sin(x|);x)", .moved), Row("@root(3;)|", "@root(3;|)", .moved),
        // At the start of a template's first slot, the template goes and
        // what its slots held stays where it was, in reading order.
        Row("@frac(|1;2)", "|12", .changed), Row("a+@frac(|x;y)+b", "a+|xy+b", .changed),
        Row("@sqrt(|x)", "|x", .changed), Row("@root(|3;x)", "|3x", .changed), Row("@root(|;x)", "|x", .changed),
        Row("@int(|0;1;@sin(x);x)", "|01@sin(x)x", .changed), Row("@int(|x;y)", "|xy", .changed),
        Row("@sum(|k;1;n;k)", "|k1nk", .changed), Row("@pow(|x;2)", "|x2", .changed), Row("@br(|)", "|", .changed),
        Row("@frac(@abs(|y);2)", "@frac(|y;2)", .changed), Row("@sin(|@cos(x))", "|@cos(x)", .changed),
        Row("@mat1x1(|)", "|", .changed), Row("@mat2x2(|;;;)", "|", .changed),
        // A matrix that holds anything is stepped out of, and nothing goes.
        Row("@mat2x2(|1;2;3;4)", "|@mat2x2(1;2;3;4)", .moved),
        Row("x+@mat2x2(|x;y;z;w)", "x+|@mat2x2(x;y;z;w)", .moved),
        Row("@mat2x2(|;;3;)", "|@mat2x2(;;3;)", .moved),
        // At the start of a later slot, the cursor goes to the end of the
        // slot before, and nothing changes.
        Row("@frac(1;|2)", "@frac(1|;2)", .moved), Row("@int(0;1;x;|x)", "@int(0;1;x|;x)", .moved),
        Row("@lim(x;|0;y)", "@lim(x|;0;y)", .moved), Row("@mat2x2(1;|2;3;4)", "@mat2x2(1|;2;3;4)", .moved),
        Row("@mat2x2(1;2;|3;4)", "@mat2x2(1;2|;3;4)", .moved), Row("@mat2x2(1;2;3;4)|", "@mat2x2(1;2;3;4|)", .moved),
        Row("@mat2x2(;;;)|", "|", .changed),
        // At the start of the line, nothing.
        Row("|", "|", .nothingBefore), Row("|1+2", "|1+2", .nothingBefore),
        // A selection goes, and its slot stays.
        Row("1+{2*3}+4", "1|+4", .changed), Row("@frac({x+1};2)", "@frac(|;2)", .changed),
        Row("{@frac(1;2)}", "|", .changed),
        Row("1{}2", "|2", .changed),
    ]

    @Test func eachRowOfTheTableGivesItsTreeCursorAndEffect() throws {
        for row in Self.rows {
            let edited: Edited
            if row.start.contains("{") {
                let (tree, selection) = try TreeNotation.selection(row.start)
                edited = try tree.applying(.backspace, over: selection, ids: IdentitySource(after: tree))
            } else {
                let (tree, cursor) = try TreeNotation.place(row.start)
                edited = try tree.applying(.backspace, at: cursor, ids: IdentitySource(after: tree))
            }
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == row.result, "\(row.start)")
            #expect(edited.effect == row.effect, "\(row.start)")
        }
    }

    @Test func backspaceTakesNoIdentityAndKeepsTheIdentitiesOfWhatItKeeps() throws {
        let (tree, cursor) = try TreeNotation.place("a+@frac(|x;y)")
        let ids = IdentitySource(first: 70)
        let edited = try tree.applying(.backspace, at: cursor, ids: ids)
        #expect(ids.next == 70)
        #expect(edited.tree.location(of: NodeID(4)) == NodeLocation(slot: .root, offset: 2))
        #expect(edited.tree.location(of: NodeID(5)) == NodeLocation(slot: .root, offset: 3))
        #expect(edited.tree.location(of: NodeID(3)) == nil)
        #expect(throws: TreeEditError.noSuchPlace) {
            try tree.applying(.backspace, at: Cursor(slot: .root, offset: 9), ids: ids)
        }
    }

    @Test func typingARowAndBackspacingAsOftenGivesBackWhatWasThere() throws {
        var checked = 0
        for seed in UInt64(1)...100 {
            var trees = TreeGenerator(seed: seed)
            var steps = EditGenerator(seed: seed)
            let tree = trees.tree(depth: 2)
            let ids = IdentitySource(after: tree)
            let start = steps.place(in: tree)
            var edited = Edited(tree: tree, cursor: start)
            let count = (seed % 6) + 1
            for _ in 0..<count { edited = try edited.tree.applying(.insert(steps.atom()), at: edited.cursor, ids: ids) }
            for _ in 0..<count { edited = try edited.tree.applying(.backspace, at: edited.cursor, ids: ids) }
            #expect(edited.tree.hasSameContent(as: tree), "seed \(seed)")
            #expect(edited.tree == tree, "seed \(seed)")
            #expect(edited.cursor == start, "seed \(seed)")
            checked += 1
        }
        #expect(checked == 100)
    }

    @Test func wrappingARunAndBackspacingAtTheTemplatesFirstSlotGivesBackWhatWasThere() throws {
        var checked = 0
        for seed in UInt64(1)...100 {
            var trees = TreeGenerator(seed: seed)
            var steps = EditGenerator(seed: seed)
            let tree = trees.tree(depth: 2)
            let ids = IdentitySource(after: tree)
            // A matrix holding anything is stepped out of, not unwrapped.
            for template in EditGenerator.templates where !template.isMatrix {
                let selection = steps.selection(in: tree)
                let wrapped = try tree.applying(.insertTemplate(template), over: selection, ids: ids)
                let made = try #require(
                    wrapped.tree.node(at: NodeLocation(slot: selection.slot, offset: selection.range.lowerBound)))
                let first = Cursor(slot: .slot(try #require(made.kind.slots.first).role, template: made.id), offset: 0)
                let unwrapped = try wrapped.tree.applying(.backspace, at: first, ids: ids)
                #expect(unwrapped.tree.hasSameContent(as: tree), "seed \(seed) \(template)")
                #expect(unwrapped.tree == tree, "seed \(seed) \(template)")
                #expect(unwrapped.cursor == Cursor(slot: selection.slot, offset: selection.range.lowerBound))
                checked += 1
            }
        }
        #expect(checked == 1_300)
    }
}
