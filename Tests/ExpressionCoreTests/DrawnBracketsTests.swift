import Testing

@testable import ExpressionCore

/// The reading and the writing agree on which powers are drawn with
/// brackets first.
struct DrawnBracketsTests {
    @Test func aPowerIsReadAsDrawnWithBracketsFirstWhereTheWriterTakesItSo() throws {
        var bracketed = 0
        var bare = 0
        for seed in UInt64(1)...2_000 {
            var generator = StructureGenerator(seed: seed)
            let base = generator.expression(depth: 3)
            let power = Structure.operation(.pow, [base, .whole(WholeNumber(digits: "2")!)])
            guard let tree = try? ExpressionTree(writing: power, ids: IdentitySource()) else { continue }
            let node = try #require(tree.root.nodes.first)
            #expect(node.drawsBracketsFirst == base.isBracketedAsABase, "seed \(seed): \(TreeNotation.text(tree))")
            if node.drawsBracketsFirst { bracketed += 1 } else { bare += 1 }
        }
        #expect(bracketed > 300 && bare > 300)
    }

    @Test(arguments: [
        ("@br(x)", true), ("@pow(@br(x);2)", true), ("@pow(x+1;2)", true), ("@pow(@pow(x;2);3)", true),
        ("@pow(@br(2)!;2)", true), ("@pow(@frac(1;2);2)", true), ("@pow(-3;2)", true), ("@pow(x;2)", false),
        ("@pow(12;2)", false), ("@pow(@sin(x);2)", false), ("@pow(@abs(x);2)", false), ("@pow(;2)", false),
        ("x", false), ("@frac(1;2)", false),
    ])
    func aNodeIsDrawnWithBracketsFirst(_ row: String, _ expected: Bool) throws {
        let node = try #require(try TreeNotation.tree(row).root.nodes.first)
        #expect(node.drawsBracketsFirst == expected)
    }
}
