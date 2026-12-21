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

/// VoiceOver reads the line's spoken form as the view's value, and where the
/// cursor is after it.
struct ExpressionViewAccessibilityTests {
    @Test func theValueIsTheSpokenFormAndThePlaceFollows() throws {
        let trees = Expressions()
        let fraction = trees.node(
            .fraction(numerator: trees.row([.digit(Digit(2)!)]), denominator: trees.row([.digit(Digit(3)!)])))
        let tree = try ExpressionTree(root: Slot([trees.node(.digit(Digit(1)!)), trees.node(.plus), fraction]))
        let denominator = Cursor(slot: .slot(.denominator, template: fraction.id), offset: 1)
        let spoken = ExpressionView.spoken(tree, cursor: denominator)
        #expect(spoken.form == "1 plus 2 over 3")
        #expect(spoken.place == "in the denominator, after 3")
        #expect(ExpressionView.spoken(tree, cursor: nil).place == nil)
        #expect(ExpressionView.spoken(.empty, cursor: Cursor(slot: .root, offset: 0)).form == "empty")
    }
}
