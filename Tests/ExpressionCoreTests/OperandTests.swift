import TestSupport
import Testing

@testable import ExpressionCore

/// The operand before a cursor, one row for each case of the rule in
/// `Operand.swift`, and a template inserted over it.
struct OperandTests {
    /// The expression with its cursor, and the power key over the operand.
    static let rows: [(start: String, result: String)] = [
        // A run of digits and decimal points ending at the cursor.
        ("12|", "@pow(12;|)"), ("1.5|", "@pow(1.5;|)"), ("x12|", "x@pow(12;|)"), ("12|34", "@pow(12;|)34"),
        (".|", "@pow(.;|)"), (".5|", "@pow(.5;|)"), ("1..2|", "@pow(1..2;|)"),
        // Else the name, constant or template before the cursor.
        ("x|", "@pow(x;|)"), ("2x|", "2@pow(x;|)"), ("π|", "@pow(π;|)"), ("@br(x+1)|", "@pow(@br(x+1);|)"),
        ("@sqrt(2)|", "@pow(@sqrt(2);|)"), ("@sin(x)|", "@pow(@sin(x);|)"),
        ("@pow(x;2)|", "@pow(@pow(x;2);|)"), ("@pow(x;2|)", "@pow(x;@pow(2;|))"), ("@frac(1;2)|", "@pow(@frac(1;2);|)"),
        ("ab|c", "a@pow(b;|)c"),
        // Else a factorial mark with the operand before it.
        ("5!|", "@pow(5!;|)"), ("x!!|", "@pow(x!!;|)"), ("@br(n)!|", "@pow(@br(n)!;|)"), ("+!|", "+!@pow(|;)"),
        ("!|", "!@pow(|;)"),
        // Else nothing, and the template is inserted empty.
        ("|", "@pow(|;)"), ("1+|", "1+@pow(|;)"), ("x=|", "x=@pow(|;)"), ("a:=|", "a:=@pow(|;)"), ("1,|", "1,@pow(|;)"),
        ("-|", "-@pow(|;)"), ("2*|", "2*@pow(|;)"), ("6/|", "6/@pow(|;)"),
        // Inside a slot, the slot's own row: empty, at its start, or not.
        ("@frac(1;x2|)", "@frac(1;x@pow(2;|))"), ("@frac(|;2)", "@frac(@pow(|;);2)"),
        ("@frac(|1;2)", "@frac(@pow(|;)1;2)"),
    ]

    @Test func eachCaseOfTheRuleTakesItsOperand() throws {
        for row in Self.rows {
            let (tree, cursor) = try TreeNotation.place(row.start)
            let edited = try tree.applying(
                .insertTemplateOverOperand(.power), at: cursor, ids: IdentitySource(after: tree))
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == row.result, "\(row.start)")
        }
    }

    @Test func otherTemplatesTakeTheOperandIntoTheirOwnSlot() throws {
        for (start, template, result) in [
            ("12|", Template.fraction, "@frac(12;|)"), ("k|", .sum, "@sum(|;;;k)"), ("x|", .squareRoot, "@sqrt(x)|"),
            ("1+|", .fraction, "1+@frac(|;)"),
        ] {
            let (tree, cursor) = try TreeNotation.place(start)
            let edited = try tree.applying(
                .insertTemplateOverOperand(template), at: cursor, ids: IdentitySource(after: tree))
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == result, "\(start)")
        }
        let (tree, selection) = try TreeNotation.selection("{1+2}3")
        let over = try tree.applying(
            .insertTemplateOverOperand(.power), over: selection, ids: IdentitySource(after: tree))
        #expect(TreeNotation.text(over.tree, cursor: over.cursor) == "@pow(1+2;|)3")
        #expect(tree.operand(before: Cursor(slot: .root, offset: 9)) == nil)
        #expect(throws: TreeEditError.noSuchPlace) {
            try tree.applying(
                .insertTemplateOverOperand(.power), at: Cursor(slot: .root, offset: 9), ids: IdentitySource())
        }
    }

    @Test func theOperandIsARunEndingAtTheCursor() throws {
        for seed in UInt64(1)...200 {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            for place in tree.places {
                let operand = try #require(tree.operand(before: place))
                #expect(operand.slot == place.slot && operand.range.upperBound == place.offset, "seed \(seed)")
                #expect(tree.contains(operand), "seed \(seed)")
            }
        }
    }

    @Test func theOperandOfARowAtTheNodeBoundIsFoundOnASmallStack() throws {
        let marks = (2...ExpressionTree.maximumNodes).map { Node(id: NodeID($0), kind: .factorial) }
        let factorials = try ExpressionTree(root: Slot([Node(id: NodeID(1), kind: .name(Name("x")!))] + marks))
        let digits = try ExpressionTree(
            root: Slot((1...ExpressionTree.maximumNodes).map { Node(id: NodeID($0), kind: .digit(Digit(7)!)) }))
        let end = Cursor(slot: .root, offset: ExpressionTree.maximumNodes)
        #expect(SmallStack.run { factorials.operand(before: end)?.range == 0..<ExpressionTree.maximumNodes })
        #expect(SmallStack.run { digits.operand(before: end)?.range == 0..<ExpressionTree.maximumNodes })
    }
}
