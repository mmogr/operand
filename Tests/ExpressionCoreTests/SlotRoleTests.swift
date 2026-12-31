import Testing

@testable import ExpressionCore

/// A slot's role, and its key in the encoded form. A cell of a grid is
/// nameable now, so a kind with cells can be added without changing how
/// any named slot is written.
struct SlotRoleTests {
    /// The keys version 1 writes for the named roles. A change here is a
    /// change to the encoded form.
    static let keys: [(role: SlotRole, key: String)] = [
        (.numerator, "numerator"), (.denominator, "denominator"), (.base, "base"), (.exponent, "exponent"),
        (.index, "index"), (.radicand, "radicand"), (.argument, "argument"), (.contents, "contents"),
        (.lowerLimit, "lowerLimit"), (.upperLimit, "upperLimit"), (.integrand, "integrand"),
        (.variable, "variable"), (.target, "target"), (.body, "body"),
    ]

    @Test func eachNamedRoleKeepsItsKey() {
        #expect(SlotRole.named == Self.keys.map(\.role))
        for (role, key) in Self.keys {
            #expect(role.key == key)
            #expect(SlotRole(key: key) == role)
        }
    }

    @Test func aCellIsNamedByItsRowAndColumn() {
        for (row, column) in [(0, 0), (0, 1), (1, 0), (2, 10), (12, 3)] {
            let cell = SlotRole.cell(row: row, column: column)
            #expect(cell.key == "cell.\(row).\(column)")
            #expect(SlotRole(key: cell.key) == cell)
            #expect(!Self.keys.map(\.key).contains(cell.key))
        }
        #expect(SlotRole.cell(row: 0, column: 1) != SlotRole.cell(row: 1, column: 0))
        let template = NodeID(1)
        #expect(
            Set([
                SlotReference.slot(.cell(row: 0, column: 1), template: template),
                .slot(.cell(row: 1, column: 0), template: template),
            ])
            .count == 2)
    }

    @Test func aRowIsNamedByItsPlaceAndWrittenOneWayOnly() {
        for row in [0, 1, 9, 12] {
            #expect(SlotRole.row(row).key == "row.\(row)")
            #expect(SlotRole(key: "row.\(row)") == .row(row))
        }
        for key in ["row", "row.", "row.01", "row.-1", "row.+1", "row.a", "row.0.0", "Row.0", "cell.0", "row.٣"] {
            #expect(SlotRole(key: key) == nil, "\(key)")
        }
    }

    @Test func aCellIsWrittenOneWayOnly() {
        for key in [
            "cell", "cell.0", "cell.0.0.0", "cell.-1.0", "cell.01.0", "cell.0.", "cell..0", "cell.a.0",
            "cell.+1.0", "cell.٣.0", "Cell.0.0", "cell.99999999999999999999.0", "numerator.0.0", "",
        ] {
            #expect(SlotRole(key: key) == nil, "\(key)")
        }
    }

    @Test func noKindButTheMatrixTakesACell() throws {
        var generator = TreeGenerator(seed: 1)
        for tag in KindTag.allCases where tag != .matrix {
            let tree = try ExpressionTree(root: Slot([Node(id: NodeID(1_000), kind: generator.kind(tag, depth: 0))]))
            let bytes = tree.encoded.dropLast(3) + Array(#","cell.0.0":[]}]}"#.utf8)
            #expect(throws: TreeDecodingError.unexpectedKey("cell.0.0", place: tag.rawValue)) {
                try ExpressionTree(encoded: Array(bytes))
            }
        }
        let parts = NodeParts(tag: .brackets, payload: .nothing, slots: [(.cell(row: 0, column: 0), Slot())])
        #expect(throws: TreeDecodingError.missingSlot("contents", kind: "brackets")) { try NodeKind(parts) }
    }
}
