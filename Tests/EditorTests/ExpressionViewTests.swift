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

    /// Blank rows are drawn as outlines, so all the ink is the brace. Its point, by
    /// a line down through its tip, is as tall beside ten rows as beside four.
    @Test func aTallBraceGrowsByItsStemsAndKeepsItsPoint() throws {
        let font = try #require(MathFont.stixTwo)
        let points = try [4, 10].map { rows in
            let system = Expressions().node(.system(try #require(SystemRows(Array(repeating: Slot(), count: rows)))))
            let layout = MathLayout.Layout(try ExpressionTree(root: Slot([system])), metrics: font.metrics)
            let ink = Drawing(layout, font: font, fontSize: 40).ink
            let bounds = ink.boundingRect
            #expect(abs(bounds.height - (layout.pieces[0].frame.height * 40)) < 0.01, "\(rows)")
            let tip = stride(from: bounds.minY, to: bounds.maxY, by: 0.1).filter {
                ink.contains(CGPoint(x: bounds.minX + bounds.width * 0.1, y: $0))
            }
            return (try #require(tip.last)) - (try #require(tip.first))
        }
        #expect(points[0] > 0 && abs(points[0] - points[1]) < 0.3, "\(points)")
    }

    @Test func aTapAtACaretGivesItsPlace() throws {
        let font = try #require(MathFont.stixTwo)
        let tree = try Self.handful()[2]
        let layout = MathLayout.Layout(tree, metrics: font.metrics)
        for place in tree.places {
            let caret = try #require(layout.caret(at: place))
            let rect = try #require(ExpressionView.caret(caret, fontSize: 30))
            #expect(
                abs(rect.midX - caret.across * 30) < 1e-9 && abs(rect.height - (caret.bottom - caret.top) * 30) < 1e-9)
            #expect(ExpressionView.place(at: CGPoint(x: rect.midX, y: rect.midY), in: layout, fontSize: 30) == place)
        }
        #expect(ExpressionView.caret(nil, fontSize: 30) == nil)
    }

    @Test func aSelectionIsDrawnAroundItsNodes() throws {
        let font = try #require(MathFont.stixTwo)
        let tree = try Self.handful()[2]
        let layout = MathLayout.Layout(tree, metrics: font.metrics)
        let run = Selection(slot: .root, range: 0..<2)
        let frame = try #require(ExpressionView.selectionFrame(run, in: tree, layout: layout, fontSize: 24))
        for node in tree.root.nodes {
            let box = try #require(layout.frame(of: node.id))
            #expect(
                frame.contains(
                    CGRect(x: box.left * 24, y: box.top * 24, width: box.width * 24, height: box.height * 24)))
        }
        let empty = try #require(tree.root.nodes.last)
        let slot = Selection(slot: .slot(.integrand, template: empty.id), range: 0..<0)
        let slotFrame = try #require(layout.frame(of: slot.slot))
        let drawn = try #require(ExpressionView.selectionFrame(slot, in: tree, layout: layout, fontSize: 24))
        #expect(abs(drawn.midX - (slotFrame.left + slotFrame.width / 2) * 24) < 1e-9)
        #expect(
            ExpressionView.selectionFrame(Selection(slot: .root, range: 0..<9), in: tree, layout: layout, fontSize: 24)
                == nil)
    }

    @MainActor @Test func eachViewRenders() throws {
        for tree in try Self.handful() {
            let renderer = ImageRenderer(content: ExpressionView(tree, cursor: tree.places.last))
            #expect(renderer.cgImage != nil)
        }
    }
}

/// VoiceOver reads the line's spoken form as the view's value, and the part that
/// does not read with it.
struct ExpressionViewAccessibilityTests {
    @Test func thePartThatDoesNotReadIsSpokenOrWhereItIsIfNothingIsThere() throws {
        let trees = Expressions()
        let fraction = trees.node(
            .fraction(numerator: trees.row([.digit(Digit(2)!)]), denominator: trees.row([.digit(Digit(3)!)])))
        let tree = try ExpressionTree(root: Slot([trees.node(.digit(Digit(1)!)), trees.node(.plus), fraction]))
        #expect(ExpressionView.spoken(Selection(slot: .root, range: 1..<2), in: tree) == "plus")
        let denominator = SlotReference.slot(.denominator, template: fraction.id)
        #expect(
            ExpressionView.spoken(Selection(slot: denominator, range: 1..<1), in: tree) == "in the denominator, after 3"
        )
        #expect(ExpressionView.spoken(Selection(slot: .root, range: 1..<9), in: tree) == nil)
    }
}
