import ExpressionCore
import MathLayout
import Testing

/// A tree at the model's bounds, 32 templates deep or 10,000 nodes long, is
/// laid out whole.
struct LayoutBoundsTests {
    /// A template of the `level`th kind in turn, with `inner` in its last
    /// slot in reading order and every other slot empty. The lint counts
    /// each kind as a branch.
    static func wrap(_ inner: Slot, _ level: Int) -> NodeKind {  // swiftlint:disable:this cyclomatic_complexity
        switch level % 13 {
        case 0: .fraction(numerator: Slot(), denominator: inner)
        case 1: .power(base: Slot(), exponent: inner)
        case 2: .root(index: Slot(), radicand: inner)
        case 3: .function(Name("f")!, argument: inner)
        case 4: .absoluteValue(inner)
        case 5: .brackets(inner)
        case 6: .integral(limits: IntegralLimits(lower: Slot(), upper: Slot()), integrand: Slot(), variable: inner)
        case 7: .sum(variable: Slot(), lowerLimit: Slot(), upperLimit: Slot(), body: inner)
        case 8: .product(variable: Slot(), lowerLimit: Slot(), upperLimit: Slot(), body: inner)
        case 9: .limit(variable: Slot(), target: Slot(), body: inner)
        case 10: .derivative(variable: Slot(), body: inner)
        case 11: .root(index: nil, radicand: inner)
        default: .integral(limits: nil, integrand: inner, variable: Slot())
        }
    }

    /// Templates of every kind nested `ExpressionTree.maximumDepth` deep,
    /// with a digit beside each.
    static func deepest() throws -> ExpressionTree {
        let trees = Trees()
        var slot = trees.row("x")
        for level in 0..<ExpressionTree.maximumDepth {
            slot = Slot([trees.node(wrap(slot, level)), trees.node(.digit(Digit(level % 10)!))])
        }
        return try ExpressionTree(root: slot)
    }

    /// A number of `ExpressionTree.maximumNodes` digits.
    static func longest() throws -> ExpressionTree {
        let trees = Trees()
        return try ExpressionTree(
            root: Slot((1...ExpressionTree.maximumNodes).map { trees.node(.digit(Digit($0 % 10)!)) }))
    }

    @Test func aTreeAtEachBoundIsLaidOutWhole() throws {
        for tree in [try Self.deepest(), try Self.longest()] {
            let layout = Layout(tree, metrics: TestFont.metrics)
            #expect(layout.boxes.count == contents(of: tree).count)
            #expect(layout.boxes.allSatisfy { $0.frame.width.isFinite && $0.frame.height.isFinite })
        }
        let long = Layout(try Self.longest(), metrics: TestFont.metrics)
        #expect(long.boxes[0].frame.width == 0.5 * Double(ExpressionTree.maximumNodes))
    }
}
