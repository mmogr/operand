import Testing

@testable import ExpressionCore

/// For each kind, the slot a selection goes into and the slots whose end is
/// not drawn.
struct TemplateShapeTests {
    static let selection: [String: SlotRole] = [
        "fraction": .numerator, "power": .base, "root": .radicand, "function": .argument, "absoluteValue": .contents,
        "brackets": .contents, "integral": .integrand, "sum": .body, "product": .body, "limit": .body,
        "derivative": .body, "matrix": .cell(row: 0, column: 0), "system": .row(0),
    ]

    static let undrawn: [String: [SlotRole: UndrawnSide]] = [
        "power": [.base: .start], "sum": [.body: .end], "product": [.body: .end], "limit": [.body: .end],
        "derivative": [.body: .end],
    ]

    @Test func eachKindNamesTheSlotASelectionGoesInto() throws {
        var generator = TreeGenerator(seed: 1)
        for tag in KindTag.allCases {
            let kind = generator.kind(tag, depth: 1)
            #expect(kind.slotForSelection == Self.selection[tag.rawValue], "\(tag)")
            if let role = kind.slotForSelection { #expect(kind.slots.map(\.role).contains(role), "\(tag)") }
        }
        let definite = try TreeNotation.tree("@int(0;1;x;x)").root.nodes[0].kind
        #expect(definite.slots.first?.role == .lowerLimit)
        #expect(definite.slotForSelection == .integrand)
    }

    @Test func eachKindNamesTheSlotsWithASideNotDrawnAndTheSide() {
        var generator = TreeGenerator(seed: 1)
        for tag in KindTag.allCases {
            let kind = generator.kind(tag, depth: 1)
            let sides = Dictionary(uniqueKeysWithValues: kind.undrawnSides.map { ($0.role, $0.side) })
            #expect(sides == Self.undrawn[tag.rawValue, default: [:]], "\(tag)")
            #expect(sides.keys.allSatisfy { role in kind.slots.contains { $0.role == role } }, "\(tag)")
        }
    }

    @Test func twoTreesHaveTheSameContentWhateverTheirIdentities() throws {
        let first = try TreeNotation.tree("@frac(x+1;@root(3;ℯ))")
        let again = try TreeNotation.tree("@frac(x+1;@root(3;ℯ))", ids: IdentitySource(first: 100))
        #expect(first.hasSameContent(as: again))
        #expect(first != again)
        for other in [
            "@frac(x+2;@root(3;ℯ))", "@frac(x+1;@sqrt(ℯ))", "@frac(x+1;@root(3;e))", "@frac(x+1;@root(3;ℯ))1", "",
        ] {
            #expect(!first.hasSameContent(as: try TreeNotation.tree(other)), "\(other)")
        }
    }
}
