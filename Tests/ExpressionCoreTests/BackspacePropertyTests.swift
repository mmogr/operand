import Testing

@testable import ExpressionCore

/// Backspace over generated trees, which hold every kind, nested, with empty
/// and absent slots.
struct BackspacePropertyTests {
    /// The presses backspace takes to empty a tree from its last place: one
    /// for each place but the first, less the slots of each template whose
    /// every slot is empty, which one press removes whole.
    static func presses(toEmpty tree: ExpressionTree) -> Int {
        var saved = 0
        tree.root.walk(in: .root) { node, _, _ in
            let slots = node.kind.slots
            if !slots.isEmpty, slots.allSatisfy(\.slot.nodes.isEmpty) {
                saved += slots.count
            } else if case .system = node.kind {
                // It goes with its second row, and its first is then the line's.
                saved += 1
            }
        }
        return tree.places.count - 1 - saved
    }

    @Test func backspacingFromTheEndUntilNothingIsBeforeEmptiesTheTree() throws {
        var pressed = 0
        for seed in UInt64(1)...200 {
            var generator = TreeGenerator(seed: seed)
            let tree = generator.tree()
            let ids = IdentitySource(after: tree)
            var edited = Edited(tree: tree, cursor: Cursor(slot: .root, offset: tree.root.nodes.count))
            var count = 0
            while true {
                let next = try edited.tree.applying(.backspace, at: edited.cursor, ids: ids)
                if next.effect == .nothingBefore { break }
                (edited, count) = (next, count + 1)
                try #require(count <= tree.places.count)
            }
            #expect(edited.tree.root.nodes.isEmpty, "seed \(seed)")
            #expect(count == Self.presses(toEmpty: tree), "seed \(seed)")
            pressed += count
        }
        #expect(pressed > 10_000)
    }

    @Test func wrappingTheOperandAndBackspacingAtTheTemplatesFirstSlotGivesBackWhatWasThere() throws {
        var checked = 0
        for seed in UInt64(1)...100 {
            var trees = TreeGenerator(seed: seed)
            var steps = EditGenerator(seed: seed)
            let tree = trees.tree(depth: 2)
            let ids = IdentitySource(after: tree)
            // A matrix holding anything is stepped out of, not unwrapped.
            for template in EditGenerator.templates where !template.isMatrix {
                let place = steps.place(in: tree)
                let operand = try #require(tree.operand(before: place))
                let wrapped = try tree.applying(.insertTemplateOverOperand(template), at: place, ids: ids)
                let made = try #require(
                    wrapped.tree.node(at: NodeLocation(slot: place.slot, offset: operand.range.lowerBound)))
                let first = Cursor(slot: .slot(try #require(made.kind.slots.first).role, template: made.id), offset: 0)
                let unwrapped = try wrapped.tree.applying(.backspace, at: first, ids: ids)
                #expect(unwrapped.tree == tree, "seed \(seed) \(template)")
                checked += 1
            }
        }
        #expect(checked == 1_300)
    }
}
