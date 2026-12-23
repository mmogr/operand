import ExpressionCore
import MathLayout
import Testing

/// A slot with a side its template does not draw is bracketed exactly when
/// what it holds would read differently without brackets.
struct UndrawnSideTests {
    /// The brackets the template itself draws around the slot.
    static func brackets(_ kind: (Trees) -> Node) throws -> Int {
        let trees = Trees()
        let node = kind(trees)
        let layout = Layout(try Trees.tree([node]), metrics: TestFont.metrics)
        return layout.pieces(of: .node(node.id)).filter {
            $0.kind == .delimiter(.open) || $0.kind == .delimiter(.close)
        }
        .count
    }

    /// A base, made with a test's trees, and whether it is bracketed.
    struct Base {
        let name: String
        let make: (Trees) -> Slot
        let bracketed: Bool

        init(_ name: String, _ make: @escaping (Trees) -> Slot, _ bracketed: Bool) {
            self.name = name
            self.make = make
            self.bracketed = bracketed
        }
    }

    static var bases: [Base] {
        [
            Base("x", { $0.row("x") }, false),
            Base("12", { $0.row("12") }, false),
            Base("1.5", { $0.row("1.5") }, false),
            Base("π", { $0.row("π") }, false),
            Base("empty", { _ in Slot() }, false),
            Base("sin(x)", { Slot([$0.node(.function(Name("sin")!, argument: $0.row("x")))]) }, false),
            Base("(x+1)", { Slot([$0.node(.brackets($0.row("x+1")))]) }, false),
            Base("|x|", { Slot([$0.node(.absoluteValue($0.row("x")))]) }, false),
            Base("x+1", { $0.row("x+1") }, true),
            Base("-x", { $0.row("-x") }, true),
            Base("2x", { $0.row("2x") }, true),
            Base("5!", { $0.row("5!") }, true),
            Base("<", { $0.row("<") }, true),
            Base("x²", { Slot([$0.node(.power(base: $0.row("x"), exponent: $0.row("2")))]) }, true),
            Base("1/2", { Slot([$0.node(.fraction(numerator: $0.row("1"), denominator: $0.row("2")))]) }, true),
            Base("√x", { Slot([$0.node(.root(index: nil, radicand: $0.row("x")))]) }, true),
        ]
    }

    @Test func aPowersBaseIsBracketedUnlessItIsOneOperand() throws {
        for base in Self.bases {
            let count = try Self.brackets { $0.node(.power(base: base.make($0), exponent: $0.row("2"))) }
            #expect(count == (base.bracketed ? 2 : 0), "\(base.name)")
        }
    }

    /// Each body, and whether it is bracketed.
    static let bodies: [(String, Bool)] = [
        ("k", false), ("2k", false), ("k!", false), ("", false), ("k+1", true), ("k-1", true), ("-k", true),
        ("k*2", true), ("k/2", true), ("k=1", true), ("k<1", true), ("k,1", true),
    ]

    @Test func aBodyIsBracketedWhenItHoldsAnOperator() throws {
        for (body, bracketed) in Self.bodies {
            let kinds: [(Trees) -> Node] = [
                {
                    $0.node(
                        .sum(
                            variable: $0.row("k"), lowerLimit: $0.row("1"), upperLimit: $0.row("n"), body: $0.row(body))
                    )
                },
                {
                    $0.node(
                        .product(
                            variable: $0.row("k"), lowerLimit: $0.row("1"), upperLimit: $0.row("n"), body: $0.row(body))
                    )
                },
                { $0.node(.limit(variable: $0.row("x"), target: $0.row("0"), body: $0.row(body))) },
                { $0.node(.derivative(variable: $0.row("x"), body: $0.row(body))) },
            ]
            for kind in kinds {
                #expect(try Self.brackets(kind) == (bracketed ? 2 : 0), "\(body)")
            }
        }
    }

    @Test func aBodyOfOneTemplateIsNotBracketed() throws {
        let count = try Self.brackets {
            let square = $0.node(.power(base: $0.row("k"), exponent: $0.row("2")))
            return $0.node(
                .sum(variable: $0.row("k"), lowerLimit: $0.row("1"), upperLimit: $0.row("n"), body: Slot([square])))
        }
        #expect(count == 0)
    }

    @Test func noOtherSlotIsBracketedByItsTemplate() throws {
        let count = try Self.brackets {
            $0.node(
                .integral(
                    limits: IntegralLimits(lower: $0.row("0"), upper: $0.row("1")), integrand: $0.row("x+1"),
                    variable: $0.row("x")))
        }
        #expect(count == 0)
        #expect(try Self.brackets { $0.node(.fraction(numerator: $0.row("x+1"), denominator: $0.row("2"))) } == 0)
        #expect(try Self.brackets { $0.node(.power(base: $0.row("x"), exponent: $0.row("a+b"))) } == 0)
    }
}
