import ExpressionCore
import Testing

@testable import MathLayout

/// What holds of every layout, over 300 generated trees.
struct LayoutPropertyTests {
    static let seeds: [UInt64] = Array(1...300)

    static func layouts() throws -> [(tree: ExpressionTree, layout: Layout)] {
        try seeds.map { seed in
            var generator = TreeGenerator(seed: seed)
            let tree = try generator.tree()
            return (tree, Layout(tree, metrics: TestFont.metrics))
        }
    }

    /// Whether two frames share more than an edge.
    static func overlap(_ left: Rect, _ right: Rect) -> Bool {
        left.left < right.right - 1e-9 && right.left < left.right - 1e-9 && left.top < right.bottom - 1e-9
            && right.top < left.bottom - 1e-9
    }

    static func inside(_ inner: Rect, _ outer: Rect) -> Bool {
        inner.left >= outer.left - 1e-9 && inner.top >= outer.top - 1e-9 && inner.right <= outer.right + 1e-9
            && inner.bottom <= outer.bottom + 1e-9
    }

    @Test func everySlotAndNodeHasOneBox() throws {
        for (tree, layout) in try Self.layouts() {
            let expected = contents(of: tree)
            #expect(layout.boxes.count == expected.count)
            #expect(Set(layout.boxes.map(\.content)) == Set(expected))
        }
    }

    @Test func aRowsNodesRunLeftToRightWithoutOverlapping() throws {
        for (_, layout) in try Self.layouts() {
            for (index, box) in layout.boxes.enumerated() {
                guard case .slot = box.content else { continue }
                let nodes = layout.children(of: index)
                #expect(zip(nodes, nodes.dropFirst()).allSatisfy { $0.frame.right <= $1.frame.left + 1e-9 })
                #expect(nodes.allSatisfy { near($0.baseline, box.baseline) })
            }
        }
    }

    @Test func aTemplatesSlotsDoNotOverlap() throws {
        for (_, layout) in try Self.layouts() {
            for (index, box) in layout.boxes.enumerated() {
                guard case .node = box.content else { continue }
                let slots = layout.children(of: index).map(\.frame)
                for (first, one) in slots.enumerated() {
                    #expect(slots.dropFirst(first + 1).allSatisfy { !Self.overlap(one, $0) })
                }
            }
        }
    }

    @Test func everyBoxIsInsideItsParentAndEveryPieceInsideItsBox() throws {
        for (_, layout) in try Self.layouts() {
            for box in layout.boxes {
                guard let parent = box.parent else { continue }
                #expect(Self.inside(box.frame, layout.boxes[parent].frame))
            }
            #expect(layout.pieces.allSatisfy { Self.inside($0.frame, layout.boxes[$0.box].frame) })
            #expect(layout.boxes[0].frame.left == 0 && layout.boxes[0].frame.top == 0)
        }
    }

    @Test func nothingIsSetBelowTheFloor() throws {
        let floor = TestFont.constants.scriptScriptScale
        for (_, layout) in try Self.layouts() {
            #expect(layout.boxes.allSatisfy { $0.size >= floor })
            #expect(layout.pieces.allSatisfy { $0.size >= floor })
        }
    }

    @Test func nestedScriptsAndFractionsStepDownToTheFloor() throws {
        let trees = Trees()
        let innermost = trees.node(.power(base: trees.row("x"), exponent: trees.row("2")))
        let inner = trees.node(.power(base: trees.row("x"), exponent: Slot([innermost])))
        let outer = trees.node(.power(base: trees.row("x"), exponent: Slot([inner])))
        let half = trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))
        let nested = trees.node(.fraction(numerator: trees.row("1"), denominator: Slot([half])))
        let layout = Layout(try Trees.tree([outer, nested]), metrics: TestFont.metrics)
        let sizes = [outer, inner, innermost].map { layout.box(.slot(.exponent, of: $0))?.size }
        #expect(sizes == [0.75, 0.5, 0.5])
        #expect(layout.box(.slot(.numerator, of: nested))?.size == 1)
        #expect(layout.box(.slot(.numerator, of: half))?.size == 0.75)
    }

    @Test func theSameTreeGivesTheSameLayoutWhateverItsIdentities() throws {
        for seed in Self.seeds.prefix(50) {
            var first = TreeGenerator(seed: seed)
            var second = TreeGenerator(seed: seed)
            let tree = try first.tree()
            let renumbered = try second.tree(Trees(first: 5_000))
            let layout = Layout(tree, metrics: TestFont.metrics)
            #expect(layout == Layout(tree, metrics: TestFont.metrics))
            let again = Layout(renumbered, metrics: TestFont.metrics)
            #expect(layout.boxes.map(\.frame) == again.boxes.map(\.frame))
            #expect(layout.pieces.map(\.frame) == again.pieces.map(\.frame))
        }
    }
}
