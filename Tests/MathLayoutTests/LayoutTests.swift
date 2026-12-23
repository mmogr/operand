import ExpressionCore
import Testing

@testable import MathLayout

/// One case per construct, laid out with `TestFont`: the frames of its main
/// boxes and pieces, each worked out by hand from the rules in the source
/// and written as that working, to within a billionth of an em.
struct LayoutTests {
    struct Case {
        let name: String
        let tree: ExpressionTree
        let boxes: [(BoxContent, Rect)]
        var pieces: [(PieceKind, Rect)] = []
    }

    static let thin = 3.0 / 18
    static let medium = 4.0 / 18
    static let thick = 5.0 / 18

    static func rect(_ left: Double, _ top: Double, _ width: Double, _ height: Double) -> Rect {
        Rect(left: left, top: top, width: width, height: height)
    }

    /// A row on one baseline, with TeX's spaces by class.
    static func rows() throws -> [Case] {
        let trees = Trees()
        let sum = trees.row("1+x")
        let negation = trees.row("-x")
        let relation = trees.row("x=1")
        let less = trees.node(.comparison(.lessOrEqual))
        let list = trees.row("1,2")
        let defines = trees.node(.defines)
        return [
            Case(
                name: "1+x", tree: try ExpressionTree(root: sum),
                boxes: [
                    (.slot(.root), rect(0, 0, 1.75 + 2 * medium, 0.75)),
                    (.node(sum.nodes[0].id), rect(0, 0, 0.5, 0.75)),
                    (.node(sum.nodes[1].id), rect(0.5 + medium, 0.25, 0.75, 0.5)),
                    (.node(sum.nodes[2].id), rect(1.25 + 2 * medium, 0.25, 0.5, 0.5)),
                ],
                pieces: [(.text("+", .upright), rect(0.5 + medium, 0.25, 0.75, 0.5))]),
            Case(
                name: "-x, a minus first in its row is not spaced", tree: try ExpressionTree(root: negation),
                boxes: [(.node(negation.nodes[1].id), rect(0.75, 0, 0.5, 0.5))],
                pieces: [(.text("\u{2212}", .upright), rect(0, 0, 0.75, 0.5))]),
            Case(
                name: "x=1", tree: try ExpressionTree(root: relation),
                boxes: [
                    (.node(relation.nodes[1].id), rect(0.5 + thick, 0.25, 0.75, 0.5)),
                    (.node(relation.nodes[2].id), rect(1.25 + 2 * thick, 0, 0.5, 0.75)),
                ]),
            Case(
                name: "x≤1, spaced as = is",
                tree: try Trees.tree([relation.nodes[0], less, relation.nodes[2]]),
                boxes: [
                    (.node(less.id), rect(0.5 + thick, 0.25, 0.75, 0.5)),
                    (.node(relation.nodes[2].id), rect(1.25 + 2 * thick, 0, 0.5, 0.75)),
                ]),
            Case(
                name: "1,2", tree: try ExpressionTree(root: list),
                boxes: [(.node(list.nodes[2].id), rect(0.75 + thin, 0, 0.5, 0.75))]),
            Case(
                name: ":=", tree: try Trees.tree([defines]),
                boxes: [(.node(defines.id), rect(0, 0, 1, 0.5))]),
        ]
    }

    static func fractions() throws -> [Case] {
        let trees = Trees()
        let half = trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))
        let empty = trees.node(.fraction(numerator: Slot(), denominator: Slot()))
        return [
            Case(
                name: "1/2", tree: try Trees.tree([half]),
                boxes: [
                    (.node(half.id), rect(0, 0, 0.74, 1.25 + 0.65625)),
                    (.slot(.numerator, of: half), rect(0.12, 0, 0.5, 0.75)),
                    (.slot(.denominator, of: half), rect(0.12, 1.25 + 0.65625 - 0.75, 0.5, 0.75)),
                ],
                pieces: [(.rule, rect(0.12, 1.25 - 0.25 - 0.03125, 0.5, 0.0625))]),
            Case(
                name: "an empty fraction", tree: try Trees.tree([empty]),
                boxes: [
                    (.slot(.numerator, of: empty), rect(0.12, 0, 0.5, 0.625)),
                    (.slot(.denominator, of: empty), rect(0.12, 1.125 + 0.53125 - 0.625, 0.5, 0.625)),
                ],
                pieces: [(.emptySlot, rect(0.12, 0, 0.5, 0.625))]),
        ]
    }

    static func powers() throws -> [Case] {
        let trees = Trees()
        let square = trees.node(.power(base: trees.row("x"), exponent: trees.row("2")))
        let bracketed = trees.node(.power(base: trees.row("x+1"), exponent: trees.row("2")))
        let sum = trees.node(.power(base: trees.row("x"), exponent: trees.row("a+b")))
        return [
            Case(
                name: "x²", tree: try Trees.tree([square]),
                boxes: [
                    (.node(square.id), rect(0, 0, 0.9375, 0.9375)),
                    (.slot(.base, of: square), rect(0, 0.4375, 0.5, 0.5)),
                    (.slot(.exponent, of: square), rect(0.5, 0, 0.375, 0.5625)),
                ]),
            Case(
                name: "(x+1)², a base of more than one operand is bracketed", tree: try Trees.tree([bracketed]),
                boxes: [
                    (.node(bracketed.id), rect(0, 0, 2.5 + 2 * medium + 0.375 + 0.0625, 1.3125)),
                    (.slot(.base, of: bracketed), rect(0.375, 0.3125, 1.75 + 2 * medium, 0.75)),
                    (.slot(.exponent, of: bracketed), rect(2.5 + 2 * medium, 0, 0.375, 0.5625)),
                ],
                pieces: [
                    (.delimiter(.open), rect(0, 0.3125, 0.375, 1)),
                    (.delimiter(.close), rect(2.125 + 2 * medium, 0.3125, 0.375, 1)),
                ]),
            Case(
                name: "x to the a+b, unspaced in a script", tree: try Trees.tree([sum]),
                boxes: [(.slot(.exponent, of: sum), rect(0.5, 0, 1.3125, 0.375))]),
        ]
    }

    static func roots() throws -> [Case] {
        let trees = Trees()
        let squareRoot = trees.node(.root(index: nil, radicand: trees.row("x")))
        let tenth = trees.node(.root(index: trees.row("10"), radicand: trees.row("x")))
        return [
            Case(
                name: "√x", tree: try Trees.tree([squareRoot]),
                boxes: [
                    (.node(squareRoot.id), rect(0, 0, 1.25, 1.0625)),
                    (.slot(.radicand, of: squareRoot), rect(0.75, 0.25, 0.5, 0.5)),
                ],
                pieces: [(.radicalSign, rect(0, 0.0625, 0.75, 1)), (.rule, rect(0.75, 0.0625, 0.5, 0.0625))]),
            Case(
                name: "the tenth root of x", tree: try Trees.tree([tenth]),
                boxes: [
                    (.node(tenth.id), rect(0, 0, 1.5, 1.0625)),
                    (.slot(.index, of: tenth), rect(0.25, 0.1875, 0.5, 0.375)),
                    (.slot(.radicand, of: tenth), rect(1, 0.25, 0.5, 0.5)),
                ],
                pieces: [(.radicalSign, rect(0.25, 0.0625, 0.75, 1))]),
        ]
    }

    /// Functions, absolute values and brackets.
    static func enclosures() throws -> [Case] {
        let trees = Trees()
        let sine = trees.node(.function(Name("sin")!, argument: trees.row("x")))
        let absolute = trees.node(.absoluteValue(trees.row("x")))
        let inner = trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))
        let grown = trees.node(.brackets(Slot([inner])))
        return [
            Case(
                name: "sin(x)", tree: try Trees.tree([sine]),
                boxes: [
                    (.node(sine.id), rect(0, 0, 2.75, 1)),
                    (.slot(.argument, of: sine), rect(1.875, 0.25, 0.5, 0.5)),
                ],
                pieces: [(.text("sin", .upright), rect(0, 0.25, 1.5, 0.5))]),
            Case(
                name: "|x|", tree: try Trees.tree([absolute]),
                boxes: [(.slot(.contents, of: absolute), rect(0.375, 0.25, 0.5, 0.5))],
                pieces: [(.delimiter(.bar), rect(0.875, 0, 0.375, 1))]),
            Case(
                name: "brackets grow to a fraction", tree: try Trees.tree([grown]),
                boxes: [
                    (.node(grown.id), rect(0, 0, 1.49, 2)),
                    (.slot(.contents, of: grown), rect(0.375, 0, 0.74, 1.90625)),
                ],
                pieces: [(.delimiter(.open), rect(0, 0, 0.375, 2)), (.delimiter(.close), rect(1.115, 0, 0.375, 2))]),
        ]
    }

    @Test func eachConstructHasTheFramesWorkedOutForIt() throws {
        let cases = try Self.rows() + Self.fractions() + Self.powers() + Self.roots() + Self.enclosures()
        for item in try cases + Self.integrals() + Self.bigOperators() + Self.afterABigOperator() {
            let layout = Layout(item.tree, metrics: TestFont.metrics)
            for (content, frame) in item.boxes {
                let found = layout.box(content)?.frame
                #expect(near(found, frame), "\(item.name): \(content) is \(String(describing: found)), not \(frame)")
            }
            for (kind, frame) in item.pieces {
                #expect(
                    layout.pieces.contains { $0.kind == kind && near($0.frame, frame) },
                    "\(item.name): no \(kind) at \(frame)")
            }
        }
    }

    @Test func anExponentIsSetSmallerOnARaisedBaseline() throws {
        let trees = Trees()
        let square = trees.node(.power(base: trees.row("x"), exponent: trees.row("2")))
        let layout = Layout(try Trees.tree([square]), metrics: TestFont.metrics)
        let two = layout.pieces.first { $0.kind == .text("2", .upright) }
        #expect(two?.size == 0.75)
        #expect(two.map { near($0.baseline, 0.5625) } == true)
        #expect(layout.box(.slot(.exponent, of: square))?.size == 0.75)
        #expect(layout.box(.slot(.root))?.baseline == 0.9375)
        #expect(layout.box(.slot(.root))?.parent == nil)
    }

    /// ≈ is part of the node's box, so a caret before the number is before
    /// it, and what comes after moves along by its width and a thick space.
    @Test func aRoundedNumberHasItsMarkInItsFirstNodesBox() throws {
        let trees = Trees()
        let tree = try Trees.tree(trees.row("12").nodes)
        let (first, last) = (tree.root.nodes[0].id, tree.root.nodes[1].id)
        let plain = Layout(tree, metrics: TestFont.metrics)
        let marked = Layout(tree, metrics: TestFont.metrics, rounded: [first])
        #expect(marked.pieces.map(\.kind) == [.text("≈", .upright)] + plain.pieces.map(\.kind))
        let shift = TestFont.metrics.measure("≈", .upright).advance + Row.thick
        let (before, after) = (try #require(plain.frame(of: first)), try #require(marked.frame(of: first)))
        #expect(after.left == before.left && near(after.width, before.width + shift))
        let moved = try #require(marked.frame(of: last)).left - (try #require(plain.frame(of: last))).left
        #expect(near(moved, shift))
    }

    @Test func anEmptyLineIsOneEmptyBox() throws {
        let layout = Layout(try ExpressionTree(root: Slot()), metrics: TestFont.metrics)
        #expect(layout.boxes.map(\.frame) == [Self.rect(0, 0, 0.5, 0.625)])
        #expect(layout.pieces.map(\.kind) == [.emptySlot])
    }
}
