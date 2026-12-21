import ExpressionCore
import MathLayout
import Testing

/// A point maps to the place whose caret is nearest it. Each grid's places
/// were worked out by hand from the carets `CaretTests` pins.
struct HitTestTests {
    /// A grid of points over a tree: for each row's `down`, the label of
    /// the place each column's point maps to.
    struct Grid {
        let name: String
        let tree: ExpressionTree
        let places: [String: Cursor]
        let columns: [Double]
        let rows: [(down: Double, labels: String)]
    }

    /// `x²`, where the place before the power and the place before its `x`
    /// are drawn a band apart.
    static func square() throws -> Grid {
        let trees = Trees()
        let square = trees.node(.power(base: trees.row("x"), exponent: trees.row("2")))
        let base = SlotReference.slot(.base, template: square.id)
        let exponent = SlotReference.slot(.exponent, template: square.id)
        return Grid(
            name: "x²", tree: try Trees.tree([square]),
            places: [
                "A0": Cursor(slot: .root, offset: 0), "A1": Cursor(slot: .root, offset: 1),
                "B0": Cursor(slot: base, offset: 0), "B1": Cursor(slot: base, offset: 1),
                "E0": Cursor(slot: exponent, offset: 0), "E1": Cursor(slot: exponent, offset: 1),
            ],
            columns: [-0.2, 0.02, 0.15, 0.4, 0.6, 0.85, 1.2],
            rows: [(0.2, "A0 A0 A0 E0 E0 E1 A1"), (0.7, "A0 A0 B0 B1 B1 A1 A1")])
    }

    static func half() throws -> Grid {
        let trees = Trees()
        let half = trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))
        let numerator = SlotReference.slot(.numerator, template: half.id)
        let denominator = SlotReference.slot(.denominator, template: half.id)
        return Grid(
            name: "1/2", tree: try Trees.tree([half]),
            places: [
                "R0": Cursor(slot: .root, offset: 0), "R1": Cursor(slot: .root, offset: 1),
                "N0": Cursor(slot: numerator, offset: 0), "N1": Cursor(slot: numerator, offset: 1),
                "D0": Cursor(slot: denominator, offset: 0), "D1": Cursor(slot: denominator, offset: 1),
            ],
            columns: [-0.2, 0.1, 0.3, 0.45, 0.66, 1],
            rows: [(0.375, "R0 N0 N0 N1 N1 R1"), (0.95, "R0 R0 N0 N1 R1 R1"), (1.5, "R0 D0 D0 D1 D1 R1")])
    }

    /// The sum from k=1 to n of k, where the place after the sum and the
    /// place after its body are drawn a band apart.
    static func sum() throws -> Grid {
        let trees = Trees()
        let sum = trees.node(
            .sum(variable: trees.row("k"), lowerLimit: trees.row("1"), upperLimit: trees.row("n"), body: trees.row("k"))
        )
        func place(_ role: SlotRole, _ offset: Int) -> Cursor {
            Cursor(slot: .slot(role, template: sum.id), offset: offset)
        }
        return Grid(
            name: "the sum from k=1 to n of k", tree: try Trees.tree([sum]),
            places: [
                "S0": Cursor(slot: .root, offset: 0), "S1": Cursor(slot: .root, offset: 1),
                "U0": place(.upperLimit, 0), "U1": place(.upperLimit, 1), "V0": place(.variable, 0),
                "V1": place(.variable, 1), "L0": place(.lowerLimit, 0), "L1": place(.lowerLimit, 1),
                "K0": place(.body, 0), "K1": place(.body, 1),
            ],
            columns: [-0.2, 0.3, 0.7, 1.3, 1.8, 2.13, 2.5],
            rows: [(0.2, "S0 U0 U0 U1 S1 S1 S1"), (1.4, "S0 S0 S0 K0 K0 K1 S1"), (2.6, "S0 V1 V1 L1 S1 S1 S1")])
    }

    @Test func eachPointOfEachGridMapsToItsPlace() throws {
        for grid in [try Self.square(), try Self.half(), try Self.sum()] {
            let layout = Layout(grid.tree, metrics: TestFont.metrics)
            for (down, labels) in grid.rows {
                let expected = labels.split(separator: " ").map { grid.places[String($0)] }
                #expect(expected.count == grid.columns.count)
                for (across, place) in zip(grid.columns, expected) {
                    let found = layout.cursor(nearest: Point(across: across, down: down))
                    #expect(found == place, "\(grid.name) at (\(across), \(down))")
                }
            }
        }
    }

    @Test func hitTestingACaretGivesBackItsPlace() throws {
        for (tree, layout) in try LayoutPropertyTests.layouts() {
            for place in tree.places {
                guard let caret = layout.caret(at: place) else {
                    Issue.record("no caret for \(place)")
                    continue
                }
                let middle = Point(across: caret.across, down: (caret.top + caret.bottom) / 2)
                #expect(layout.cursor(nearest: middle) == place, "\(place)")
            }
        }
    }

    /// A chain of `depth` sums, or derivatives, each the whole body of the
    /// one around it, the innermost holding `body`: their ends pile up at
    /// one edge.
    static func chain(_ depth: Int, _ body: String, derivatives: Bool) throws -> ExpressionTree {
        let trees = Trees()
        var last = trees.row(body)
        for _ in 0..<depth {
            let kind: NodeKind =
                derivatives
                ? .derivative(variable: trees.row("x"), body: last)
                : .sum(variable: trees.row("k"), lowerLimit: trees.row("1"), upperLimit: trees.row("n"), body: last)
            last = Slot([trees.node(kind)])
        }
        return try ExpressionTree(root: last)
    }

    /// Places piled at one edge: chains as deep as the bounds allow, a short
    /// chain whose innermost row is two narrow nodes, and a sum whose lower
    /// row is wider than its sign, at the left of the line, beside a power
    /// with empty slots.
    static func piles() throws -> [ExpressionTree] {
        let trees = Trees()
        let wide = trees.node(
            .sum(variable: trees.row("kk"), lowerLimit: trees.row("100"), upperLimit: Slot(), body: Slot()))
        let empty = trees.node(.power(base: Slot(), exponent: Slot()))
        return [
            try chain(ExpressionTree.maximumDepth, "k", derivatives: false),
            try chain(ExpressionTree.maximumDepth, "k", derivatives: true), try chain(5, "k!", derivatives: false),
            try chain(6, "x!", derivatives: true), try Trees.tree([wide, empty]),
        ]
    }

    @Test func placesPiledAtOneEdgeAreToldApart() throws {
        for tree in try Self.piles() {
            let layout = Layout(tree, metrics: TestFont.metrics)
            for place in tree.places {
                let caret = layout.caret(at: place)
                let middle = caret.map { Point(across: $0.across, down: ($0.top + $0.bottom) / 2) }
                #expect(middle.map { layout.cursor(nearest: $0) } == place, "\(place)")
                let slot = layout.frame(of: place.slot)
                #expect(caret.map { $0.across >= (slot?.left ?? .infinity) && $0.across <= (slot?.right ?? 0) } == true)
            }
        }
    }

    @Test func everySlotAndNodeReportsItsFrame() throws {
        for (tree, layout) in try LayoutPropertyTests.layouts().prefix(100) {
            for content in contents(of: tree) {
                let frame: Rect? =
                    switch content {
                    case .slot(let slot): layout.frame(of: slot)
                    case .node(let node): layout.frame(of: node)
                    }
                #expect(frame != nil && frame == layout.box(content)?.frame)
            }
            #expect(layout.frame(of: NodeID(NodeID.maximum)) == nil)
            #expect(layout.frame(of: .slot(.body, template: NodeID(NodeID.maximum))) == nil)
        }
    }

    @Test func aPointFarOutsideMapsToTheNearestEnd() throws {
        for (tree, layout) in try LayoutPropertyTests.layouts().prefix(100) {
            let frame = layout.boxes[0].frame
            let middle = (frame.top + frame.bottom) / 2
            #expect(layout.cursor(nearest: Point(across: -100, down: middle)) == tree.places.first)
            #expect(layout.cursor(nearest: Point(across: frame.right + 100, down: middle)) == tree.places.last)
        }
    }
}
