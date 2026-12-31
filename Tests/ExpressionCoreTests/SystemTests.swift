import Foundation
import Testing

@testable import ExpressionCore

/// A system: its bounds, how the encoded form refuses one written wrongly, its
/// places, its levels, and an edit in it. `ReadingTests` holds what its rows read
/// to and each refusal, and `ChainTests` that a system drawn at random is read
/// back as it was.
struct SystemTests {
    @Test func aSystemHoldsTwoToTenRowsBlankOrNot() throws {
        for count in 0...12 {
            let rows = SystemRows(Array(repeating: Slot(), count: count))
            #expect((rows != nil) == (2...10).contains(count), "\(count)")
            #expect(rows == nil || rows?.rows.count == count)
        }
        let tree = try TreeNotation.tree("@sys(x=1;)")
        #expect(tree.root.system?.rows.rows.map(\.nodes.count) == [3, 0])
        #expect(tree.root.system?.node.kind.slots.map(\.role) == [.row(0), .row(1)])
        for other in ["", "x=1", "@sys(x=1;)x", "2@sys(x=1;)", "@br(@sys(x=1;))"] {
            #expect(try TreeNotation.tree(other).root.system == nil, "\(other)")
        }
    }

    /// The bytes of a tree whose line is one system with these rows, each empty,
    /// in this order.
    private func bytes(rows keys: [String]) -> [UInt8] {
        let rows = keys.map { ",\"\($0)\":[]" }.joined()
        return Array(#"{"version":1,"root":[{"id":1,"kind":"system"\#(rows)}]}"#.utf8)
    }

    private func refusal(_ keys: [String]) -> TreeDecodingError? {
        do throws(TreeDecodingError) {
            _ = try ExpressionTree(encoded: bytes(rows: keys))
            return nil
        } catch {
            return error
        }
    }

    @Test func aSystemWrittenWronglyIsRefusedByName() {
        #expect(refusal(["row.0", "row.1"]) == nil)
        #expect(refusal((0..<10).map { "row.\($0)" }) == nil)
        #expect(refusal([]) == .missingSlot("row.0", kind: "system"))
        #expect(refusal(["row.0"]) == .missingSlot("row.1", kind: "system"))
        #expect(refusal(["row.0", "row.2"]) == .missingSlot("row.1", kind: "system"))
        #expect(refusal((0..<11).map { "row.\($0)" }) == .tooManyRows)
        #expect(refusal(["row.0", "row.999999"]) == .tooManyRows)
        #expect(refusal(["row.1", "row.0"]) == .notCanonical)
        #expect(refusal(["row.0", "row.1", "cell.0.0"]) == .unexpectedKey("cell.0.0", place: "system"))
        #expect(refusal(["row.0", "row.1", "row.01"]) == .unexpectedKey("row.01", place: "system"))
    }

    @Test func noKindButTheSystemTakesARow() throws {
        var generator = TreeGenerator(seed: 1)
        for tag in KindTag.allCases where tag != .system {
            let tree = try ExpressionTree(root: Slot([Node(id: NodeID(1_000), kind: generator.kind(tag, depth: 0))]))
            let bytes = tree.encoded.dropLast(3) + Array(#","row.0":[]}]}"#.utf8)
            #expect(throws: TreeDecodingError.unexpectedKey("row.0", place: tag.rawValue)) {
                try ExpressionTree(encoded: Array(bytes))
            }
        }
    }

    @Test func eachRowCountsAsANode() throws {
        let blank = SystemRows(Array(repeating: Slot(), count: SystemRows.maximum))!
        func tree(_ count: Int, beside others: Int) -> Slot {
            let ids = 1...(count + others)
            return Slot(ids.map { Node(id: NodeID($0), kind: $0 <= count ? .system(blank) : .plus) })
        }
        let most = ExpressionTree.maximumNodes / 11
        let left = ExpressionTree.maximumNodes - most * 11
        #expect(try ExpressionTree(root: tree(most, beside: left)).root.nodes.count == most + left)
        #expect(throws: Malformation.tooManyNodes) { try ExpressionTree(root: tree(most, beside: left + 1)) }
    }

    @Test func theCursorGoesThroughTheRowsFromTheTopDown() throws {
        let tree = try TreeNotation.tree("@sys(x=1;;y)")
        let id = tree.root.nodes[0].id
        let places: [(SlotReference, Int)] =
            [(.root, 0)] + (0...3).map { (.slot(.row(0), template: id), $0) } + [(.slot(.row(1), template: id), 0)]
            + (0...1).map { (.slot(.row(2), template: id), $0) } + [(.root, 1)]
        #expect(tree.places == places.map { Cursor(slot: $0.0, offset: $0.1) })
    }

    /// Each row is said by its place, in a sentence of its own, the same whether the
    /// others are filled or not; and they are rows, not equations, where one has an
    /// inequality's sign.
    @Test func aSystemAndAChainAreSpokenSignBySignAndRowByRow() throws {
        let cases = [
            ("3≥x>-1", "3 is greater than or equal to x, which is greater than negative 1"),
            ("1<x<", "1 is less than x is less than"),
            (
                "@sys(x+y=3;2x-y=0)",
                "System of 2 equations. Row 1 of 2: x plus y equals 3. Row 2 of 2: 2 x minus y equals 0"
            ),
            (
                "@sys(y=x;;0<x≤3)",
                "System of 3 rows. Row 1 of 3: y equals x. Row 2 of 3: empty. "
                    + "Row 3 of 3: 0 is less than x, which is less than or equal to 3"
            ),
            ("@sys(y=x;y<1)", "System of 2 rows. Row 1 of 2: y equals x. Row 2 of 2: y is less than 1"),
        ]
        for (row, spoken) in cases { #expect(try TreeNotation.tree(row).spokenForm() == spoken, "\(row)") }
        for (text, spoken) in [
            ("@sys(x|=1;y=2)", "in the row 1, after x"), ("@sys(x=1;|)", "in the row 2, empty"),
            ("@sys(x=1;@frac(|;2)=x)", "in the numerator of the row 2, empty"),
        ] {
            let (tree, cursor) = try TreeNotation.place(text)
            #expect(tree.spokenPlace(of: cursor) == spoken, "\(text)")
        }
    }

    @Test func backspaceLeavesASystemWithAnythingInItAndTakesABlankOne() throws {
        let cases = [
            ("@sys(|;)", "|"), ("@sys(;)|", "|"), ("@sys(|x=1;)", "|@sys(x=1;)"), ("@sys(x=1;|)", "@sys(x=1|;)"),
            ("@sys(x=1;)|", "@sys(x=1;|)"), ("@sys(x=1;y|)", "@sys(x=1;|)"),
        ]
        for (before, after) in cases {
            let (tree, cursor) = try TreeNotation.place(before)
            let edited = try tree.applying(.backspace, at: cursor, ids: IdentitySource(first: 100))
            #expect(TreeNotation.text(edited.tree, cursor: edited.cursor) == after, "\(before)")
        }
    }

    /// Each level's name, and what it means, which is what an operation on it is
    /// given.
    @Test func aSelectionInARowWidensToItsSideTheRowAndTheSystem() throws {
        let equation = #"["eq",["add","x","y"],3]"#
        let chain = #"["le",["lt",0,"x"],3]"#
        let wide = #"["le",["lt",0,["mul",2,"x"]],3]"#
        let cases: [(row: String, levels: [String])] = [
            (
                "@sys({x}+y=3;0<x≤3)",
                [
                    #"name "x""#, #"left side ["add","x","y"]"#, "row \(equation)",
                    #"system ["system",\#(equation),\#(chain)]"#,
                ]
            ),
            (
                "@sys(x+y=3;0<{x}≤3)",
                [#"name "x""#, "row \(chain)", #"system ["system",\#(equation),\#(chain)]"#]
            ),
            ("0<2{x}≤3", [#"name "x""#, #"middle ["mul",2,"x"]"#, "line \(wide)"]),
            ("{-0}<2x≤3", [#"left side ["mul",-1,0]"#, "line \(wide)".replacing(",0,", with: #",["mul",-1,0],"#)]),
            (
                "0<2x≤{3a}",
                [#"right side ["mul",3,"a"]"#, "line \(wide)".replacing("],3]", with: #"],["mul",3,"a"]]"#)]
            ),
        ]
        for (row, levels) in cases {
            let (tree, selection) = try TreeNotation.selection(row)
            let path = try tree.path(from: selection).map { level in
                let meaning = try level.meaning?.encodedExpression() ?? []
                return "\(level.name) " + (String(bytes: meaning, encoding: .utf8) ?? "")
            }
            #expect(path == levels, "\(row)")
        }
    }
}
