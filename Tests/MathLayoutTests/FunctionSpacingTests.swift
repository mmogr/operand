import ExpressionCore
import MathLayout
import Testing

/// The space before a function's name, as TeX sets an operator's, so
/// `a·sin(x)` is not drawn as `asin(x)`.
struct FunctionSpacingTests {
    static let thin = 3.0 / 18
    static let medium = 4.0 / 18
    static let thick = 5.0 / 18

    /// The space between the last node of `row` and the one before it.
    static func gap(_ row: [Node]) throws -> Double {
        let layout = Layout(try Trees.tree(row), metrics: TestFont.metrics)
        let frames = layout.children(of: 0).map(\.frame)
        return frames[frames.count - 1].left - frames[frames.count - 2].right
    }

    static func sine(_ trees: Trees, named name: String = "sin") -> Node {
        trees.node(.function(Name(name)!, argument: trees.row("x")))
    }

    @Test func aFunctionHasAThinSpaceAfterWhatItMultiplies() throws {
        let trees = Trees()
        let before: [(String, Node)] = [
            ("a letter", trees.node(Trees.kind("a"))),
            ("a digit", trees.node(Trees.kind("3"))),
            ("π", trees.node(.constant(.pi))),
            ("a closing bracket", trees.node(.brackets(trees.row("x+1")))),
            ("a power", trees.node(.power(base: trees.row("x"), exponent: trees.row("2")))),
            ("a fraction", trees.node(.fraction(numerator: trees.row("1"), denominator: trees.row("2")))),
            ("a root", trees.node(.root(index: nil, radicand: trees.row("2")))),
            ("a factorial", trees.node(.factorial)),
            ("another function", Self.sine(trees, named: "cos")),
        ]
        for (name, node) in before {
            #expect(near(try Self.gap([node, Self.sine(trees)]), Self.thin), "after \(name)")
            let square = trees.node(.power(base: Slot([Self.sine(trees)]), exponent: trees.row("2")))
            #expect(near(try Self.gap([node, square]), Self.thin), "its square after \(name)")
        }
    }

    /// A minus that negates has no space of its own, and TeX gives the name its
    /// thin one there.
    @Test func aFunctionHasOnlyTheSpaceOfASignBeforeIt() throws {
        let trees = Trees()
        let gaps: [(String, Double)] = [
            ("a+", Self.medium), ("a-", Self.medium), ("a*", Self.medium), ("a=", Self.thick), ("a<", Self.thick),
            ("a,", Self.thin), ("-", Self.thin),
        ]
        for (row, space) in gaps {
            #expect(near(try Self.gap(trees.row(row).nodes + [Self.sine(trees)]), space), "after \(row)")
        }
    }

    @Test func aFunctionFirstInItsRowOrBracketsHasNoSpace() throws {
        let trees = Trees()
        let sine = Self.sine(trees)
        let layout = Layout(try Trees.tree([sine]), metrics: TestFont.metrics)
        #expect(layout.frame(of: sine.id)?.left == 0)
        let brackets = trees.node(.brackets(Slot([sine])))
        let within = Layout(try Trees.tree([brackets]), metrics: TestFont.metrics)
        #expect(near(within.frame(of: sine.id)?.left ?? 0, TestFont.delimiter.advance))
    }

    /// The name's own brackets are at it, what follows them is as after any
    /// bracket, and a function of one letter is spaced as the letter.
    @Test func nothingElseOfAFunctionIsSpaced() throws {
        let trees = Trees()
        let sine = Self.sine(trees)
        let pieces = Layout(try Trees.tree([sine]), metrics: TestFont.metrics).pieces(of: .node(sine.id))
        #expect(near(pieces[0].frame.right, pieces[1].frame.left))
        #expect(near(try Self.gap([sine] + trees.row("a").nodes), 0))
        #expect(near(try Self.gap([sine] + trees.row("+").nodes + trees.row("a").nodes), Self.medium))
        #expect(near(try Self.gap(trees.row("a").nodes + [Self.sine(trees, named: "f")]), 0))
    }

    /// TeX's space between a letter and an operator is one it keeps in a script,
    /// at the script's size.
    @Test func theSpaceIsKeptInAnExponent() throws {
        let trees = Trees()
        let letter = trees.node(Trees.kind("a"))
        let sine = Self.sine(trees)
        let power = trees.node(.power(base: trees.row("2"), exponent: Slot([letter, sine])))
        let layout = Layout(try Trees.tree([power]), metrics: TestFont.metrics)
        let gap = try #require(layout.frame(of: sine.id)).left - #require(layout.frame(of: letter.id)).right
        #expect(near(gap, Self.thin * TestFont.constants.scriptScale))
    }

    @Test func theCaretAndATouchGoByTheSpace() throws {
        let trees = Trees()
        let letter = trees.node(Trees.kind("a"))
        let sine = Self.sine(trees)
        let layout = Layout(try Trees.tree([letter, sine]), metrics: TestFont.metrics)
        let between = Cursor(slot: .root, offset: 1)
        let caret = try #require(layout.caret(at: between))
        #expect(near(caret.across, 0.5 + Self.thin / 2))
        for across in [0.5, 0.5 + Self.thin] {
            #expect(layout.cursor(nearest: Point(across: across, down: 0.5)) == between)
        }
    }
}
