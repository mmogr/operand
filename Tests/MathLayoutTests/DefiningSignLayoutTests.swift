import ExpressionCore
import MathLayout
import Testing

/// The sign that defines, drawn `=` after `f(x)` and `:=` anywhere else.
struct DefiningSignLayoutTests {
    /// A line laid out with its sign as `defines` and as `equals`, and what the
    /// first is drawn as.
    private struct Drawn {
        let defines: Layout
        let equals: Layout
        let sign: String?
    }

    /// `left`, the sign and `x²`.
    private static func laidOut(_ left: (Trees) -> [Node]) throws -> Drawn {
        func layout(_ kind: NodeKind) throws -> (Layout, Node) {
            let trees = Trees()
            let sign = trees.node(kind)
            let square = trees.node(.power(base: trees.row("x"), exponent: trees.row("2")))
            return (Layout(try Trees.tree(left(trees) + [sign, square]), metrics: TestFont.metrics), sign)
        }
        let (defines, sign) = try layout(.defines)
        let text = defines.pieces(of: .node(sign.id)).first.flatMap { piece -> String? in
            if case .text(let text, _) = piece.kind { text } else { nil }
        }
        return Drawn(defines: defines, equals: try layout(.equals).0, sign: text)
    }

    private static func call(_ name: String, _ held: String) -> (Trees) -> [Node] {
        { [$0.node(.name(Name(name)!)), $0.node(.brackets($0.row(held)))] }
    }

    private static func template(_ name: String) -> (Trees) -> [Node] {
        { [$0.node(.function(Name(name)!, argument: $0.row("x")))] }
    }

    /// Boxes, pieces and caret places are those of `f(x) = x²`, so nothing moves as
    /// the sign is settled one way or the other.
    @Test func afterAFunctionTheSignIsDrawnAsEquals() throws {
        for left in [Self.call("f", "x"), Self.call("f", "x,y"), Self.call("f", ""), Self.template("f")] {
            let drawn = try Self.laidOut(left)
            #expect(drawn.sign == "=" && drawn.defines == drawn.equals)
        }
    }

    @Test func anywhereElseItIsDrawnAsItIs() throws {
        let others = [
            { $0.row("a").nodes }, { $0.row("f").nodes }, { _ in [] }, Self.call("f", "2"), Self.call("f", "x+1"),
            Self.template("sin"),
        ]
        for left in others {
            let drawn = try Self.laidOut(left)
            #expect(drawn.sign == ":=" && drawn.defines != drawn.equals)
        }
    }

    /// Only the line's first sign says what the line is.
    @Test func aSecondSignIsDrawnAsItIs() throws {
        let trees = Trees()
        let signs = [trees.node(.defines), trees.node(.defines)]
        let nodes = Self.call("f", "x")(trees) + [signs[0]] + trees.row("x").nodes + [signs[1]] + trees.row("4").nodes
        let layout = Layout(try Trees.tree(nodes), metrics: TestFont.metrics)
        #expect(
            signs.flatMap { layout.pieces(of: .node($0.id)) }.map(\.kind) == [
                .text("=", .upright), .text(":=", .upright),
            ])
    }
}
