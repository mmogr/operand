import ExpressionCore
import MathLayout
import SwiftUI
import Testing

@testable import Editor

/// A handful of expressions are drawn without trapping, their ink inside
/// the view's frame, at two text sizes.
struct ExpressionViewTests {
    static func handful() throws -> [ExpressionTree] {
        let trees = Expressions()
        let half = trees.node(.fraction(numerator: trees.name("x"), denominator: trees.row([.digit(Digit(2)!)])))
        let root = trees.node(.root(index: trees.name("n"), radicand: Slot([half])))
        let square = trees.node(
            .power(base: trees.row([.name(Name("x")!), .plus, .digit(Digit(1)!)]), exponent: trees.name("n")))
        let sum = trees.node(
            .sum(
                variable: trees.name("k"), lowerLimit: trees.name("a"), upperLimit: trees.name("n"),
                body: Slot([square])))
        let empty = trees.node(
            .integral(limits: IntegralLimits(lower: Slot(), upper: Slot()), integrand: Slot(), variable: Slot()))
        return [
            try ExpressionTree(root: Slot()), try ExpressionTree(root: Slot([root])),
            try ExpressionTree(root: Slot([sum, empty])), try Expressions.everything(),
        ]
    }

    @Test(arguments: [17.0, 40.0])
    func eachDrawingsInkIsInsideItsFrame(fontSize: Double) throws {
        let font = try #require(MathFont.stixTwo)
        for tree in try Self.handful() {
            let drawing = Drawing(MathLayout.Layout(tree, metrics: font.metrics), font: font, fontSize: fontSize)
            let frame = CGRect(origin: .zero, size: drawing.size).insetBy(dx: -1, dy: -1)
            #expect(
                drawing.ink.isEmpty || frame.contains(drawing.ink.boundingRect),
                "\(drawing.ink.boundingRect) \(drawing.size) \(tree.root.nodes.count)")
            #expect(frame.contains(drawing.outlines.boundingRect) || drawing.outlines.isEmpty)
            #expect(!drawing.ink.isEmpty || tree.root.nodes.isEmpty)
        }
    }

    @MainActor @Test func eachViewRenders() throws {
        for tree in try Self.handful() {
            let renderer = ImageRenderer(content: ExpressionView(tree))
            #expect(renderer.cgImage != nil)
        }
    }
}
