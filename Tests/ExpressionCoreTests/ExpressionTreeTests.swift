import Foundation
import Testing

@testable import ExpressionCore

/// The encoded form, held to the committed fixture both ways, byte for byte:
/// each case of the fixture reads, with the tree's own reader, as the tree its
/// notation writes, and each tree writes as its case. An encode-then-decode
/// round trip alone would pass any change to the form; these fail on one.
struct ExpressionTreeTests {
    /// Each case of `fixtures/expression-trees.tsv`, by name, and the tree
    /// it holds in `TreeNotation`.
    static let cases: [(name: String, notation: String)] = [
        ("an empty line", ""),
        ("a digit", "7"),
        ("a decimal point", "0.5"),
        ("a name", "x"),
        ("names in capitals and in Greek", "A*θ"),
        ("pi and infinity", "π+∞"),
        ("e and i, which are not the names e and i", "ℯ+ⅈ+e+i"),
        ("a factorial", "5!"),
        ("a comma", "@br(1,2)"),
        ("plus", "1+x"),
        ("minus between two things", "x-1"),
        ("minus with nothing before it", "-x"),
        ("times", "2*y"),
        ("divide", "6/3"),
        ("equals", "x=1"),
        ("defines", "a:=2"),
        ("a fraction", "@frac(x+1;2)"),
        ("a fraction with empty slots", "@frac(;)"),
        ("a power", "@pow(x;2)"),
        ("a square root, with no index", "@sqrt(x)"),
        ("a root with an index", "@root(3;x)"),
        ("a root with an empty index", "@root(;x)"),
        ("a function", "@sin(x)"),
        ("an absolute value", "@abs(x)"),
        ("brackets", "@br(x+1)"),
        ("a definite integral", "@int(0;1;@pow(x;2);x)"),
        ("an indefinite integral", "@int(x;x)"),
        ("a sum", "@sum(k;1;n;k)"),
        ("a product", "@prod(k;1;n;k)"),
        ("a limit", "@lim(x;0;@frac(@sin(x);x))"),
        ("a derivative", "@diff(x;@pow(x;2))"),
        ("templates nested in templates", "@int(0;1;@frac(x+1;2);x)"),
        ("a matrix, with an empty cell", "@mat2x3(1;2;3;x;@frac(1;2);)"),
        ("a 1×1 matrix", "@mat1x1(x)"),
        ("a degree mark", "30°"),
        ("less than", "y<x"),
        ("greater than", "y>x"),
        ("less than or equal to", "y≤x"),
        ("greater than or equal to", "y≥x"),
        ("a chain", "0<x≤3"),
        ("a system", "@sys(x+y=3;x-y=1)"),
        ("a system with a blank row and a chain", "@sys(;0<x≤3;)"),
    ]

    /// The fingerprint of each case's bytes. Until the app's first release,
    /// version 1 may gain a kind, a constant or a slot that no case here
    /// uses, and the fixture gains cases for it, each with a pin of its own;
    /// the pin of a case already here never changes, and no case is taken
    /// away, without a new version. After the first release every change to
    /// the form is a new version.
    static let pinned: [String: UInt64] = [
        "an empty line": 0xB578_C981_8BDB_B680,
        "a digit": 0x0A24_12B2_D553_AE9D,
        "a decimal point": 0x68CE_2584_672A_E75D,
        "a name": 0xDF38_44EE_557B_453C,
        "names in capitals and in Greek": 0x2C24_E626_6D87_7E22,
        "pi and infinity": 0x87A4_5A33_556C_B37A,
        "e and i, which are not the names e and i": 0x7A91_1730_48C5_140D,
        "a factorial": 0x85AA_7C84_1B84_18D9,
        "a comma": 0x35C2_DBFA_93C7_5A65,
        "plus": 0x2C7D_2BE7_BC35_1CE6,
        "minus between two things": 0xB4C5_2F6B_4FE4_35DC,
        "minus with nothing before it": 0x08B0_46E7_2695_7981,
        "times": 0xD790_4090_3A26_80CA,
        "divide": 0x424E_7918_2CA6_21AB,
        "equals": 0x4B4F_4946_C44C_B129,
        "defines": 0x96FF_2E43_FFEC_3BF8,
        "a fraction": 0x880B_356A_B840_00E2,
        "a fraction with empty slots": 0x0DF3_1507_F53A_ACDF,
        "a power": 0xAFD3_1D37_F4B4_2670,
        "a square root, with no index": 0xB970_89B7_C753_244D,
        "a root with an index": 0x9C92_EFF9_2F2B_E9F6,
        "a root with an empty index": 0x507B_1D17_F2FC_9BE9,
        "a function": 0xB725_F9DA_9212_F5F1,
        "an absolute value": 0x459F_9779_9295_5F47,
        "brackets": 0x41AD_2BBB_7016_90B4,
        "a definite integral": 0x10A8_482D_AECB_9790,
        "an indefinite integral": 0xA625_E974_860E_21C3,
        "a sum": 0xCD7F_BA94_8A38_CC6D,
        "a product": 0x6011_4503_F8DB_5FA9,
        "a limit": 0x9BA0_D504_E0F2_0AE4,
        "a derivative": 0xA57F_EF08_E68C_3CDA,
        "templates nested in templates": 0x3128_8C9F_8FDC_7270,
        "a matrix, with an empty cell": 0x74F4_F0EB_CB3C_CBDA,
        "a 1×1 matrix": 0xD6E6_EB27_104F_F8EA,
        "a degree mark": 0x57A1_97AB_BEE6_2C02,
        "less than": 0xB238_D0E9_7657_692F,
        "greater than": 0x1F0D_4B20_3FDF_06C2,
        "less than or equal to": 0x798B_433C_335E_EAFC,
        "greater than or equal to": 0xC6A6_6D09_B845_E52B,
        "a chain": 0xFDBF_E2C0_0FF8_DDB2,
        "a system": 0xC7A6_8396_8E0B_AD21,
        "a system with a blank row and a chain": 0x43A2_D0A8_54FC_BC97,
    ]

    @Test func everyCaseOfTheFixtureReadsAsItsTree() throws {
        let fixture = try TreeFixture.cases()
        #expect(fixture.map(\.name) == Self.cases.map(\.name))
        for (written, expected) in zip(fixture, Self.cases) {
            #expect(
                try ExpressionTree(encoded: written.bytes) == TreeNotation.tree(expected.notation), "\(expected.name)")
        }
    }

    @Test func everyTreeWritesAsItsCaseOfTheFixture() throws {
        let fixture = try TreeFixture.cases()
        #expect(fixture.map(\.name) == Self.cases.map(\.name))
        for (written, expected) in zip(fixture, Self.cases) {
            #expect(try TreeNotation.tree(expected.notation).encoded == written.bytes, "\(expected.name)")
        }
    }

    @Test func theFixtureHoldsEveryKindOfNode() throws {
        var tags: Set<String> = []
        for (_, notation) in Self.cases {
            try TreeNotation.tree(notation).root.walk(in: .root) { node, _, _ in
                tags.insert(node.kind.parts.tag.rawValue)
            }
        }
        #expect(Set(KindTag.allCases.map(\.rawValue)).subtracting(tags).isEmpty)
    }

    @Test func noCaseOfTheFixtureChangesWithinItsVersion() throws {
        let fixture = try TreeFixture.cases()
        #expect(Set(fixture.map(\.name)).count == fixture.count)
        #expect(Set(fixture.map(\.name)) == Set(Self.pinned.keys))
        for written in fixture {
            #expect(Self.pinned[written.name] == TreeFixture.fingerprint(written.bytes), "\(written.name)")
            #expect(written.bytes.starts(with: Array(#"{"version":1,"root":"#.utf8)), "\(written.name)")
        }
    }

    @Test func generatedTreesReadBackAsTheyWereWritten() throws {
        for seed in UInt64(1)...200 {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            #expect(try ExpressionTree(encoded: tree.encoded) == tree, "seed \(seed)")
        }
    }

    @Test func aTreeInADocumentIsItsEncodedFormAsOneString() throws {
        let tree = try TreeNotation.tree("@frac(x+1;2)")
        let document = try JSONEncoder().encode([tree])
        let strings = try JSONDecoder().decode([String].self, from: document)
        #expect(strings.map { Array($0.utf8) } == [tree.encoded])
        #expect(try JSONDecoder().decode([ExpressionTree].self, from: document) == [tree])
        let spaced = try JSONEncoder().encode([#"{"version": 1, "root": []}"#])
        #expect(throws: TreeDecodingError.notCanonical) {
            try JSONDecoder().decode([ExpressionTree].self, from: spaced)
        }
    }
}
