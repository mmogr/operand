import TestSupport
import Testing

@testable import ExpressionCore

/// The `)` key leaves the innermost brackets around the cursor, and does
/// nothing outside every pair.
struct LeaveBracketsTests {
    /// Each row: a tree with the cursor marked `|`, and the cursor the key
    /// gives, marked in the same tree.
    static let rows: [(String, String)] = [
        ("@br(x|)", "@br(x)|"),
        ("@br(|x+1)", "@br(x+1)|"),
        ("1+@br(x)|", "1+@br(x)|"),
        ("|", "|"),
        ("@br(@frac(1|;2))", "@br(@frac(1;2))|"),
        ("@br(1+@br(x|))", "@br(1+@br(x)|)"),
        ("@pow(@br(x|);2)", "@pow(@br(x)|;2)"),
        ("@frac(x|;2)", "@frac(x|;2)"),
        ("@abs(x|)", "@abs(x|)"),
    ]

    @Test func eachRowOfTheTableLeavesItsBrackets() throws {
        for (start, end) in Self.rows {
            let (tree, cursor) = try TreeNotation.place(start)
            let (_, expected) = try TreeNotation.place(end)
            #expect(tree.leavingBrackets(cursor) == expected, "\(start)")
        }
    }

    @Test func aCursorNotInTheTreeGoesNowhere() throws {
        let tree = try TreeNotation.tree("@br(x)")
        #expect(tree.leavingBrackets(Cursor(slot: .root, offset: 5)) == nil)
        #expect(tree.leavingBrackets(Cursor(slot: .slot(.body, template: NodeID(1)), offset: 0)) == nil)
    }

    @Test func leavingBracketsFromTheDeepestPlaceFitsASmallStack() throws {
        let tree = try ExpressionTree(root: TreeBoundsTests.nested(ExpressionTree.maximumDepth))
        let innermost = Cursor(slot: .slot(.contents, template: NodeID(ExpressionTree.maximumDepth)), offset: 1)
        let outer = Cursor(slot: .slot(.contents, template: NodeID(ExpressionTree.maximumDepth - 1)), offset: 1)
        #expect(SmallStack.run { tree.leavingBrackets(innermost) == outer })
    }
}
