import ExpressionCore

/// Trees for the tests, made with the public initialisers, each node's
/// identity counted from 1 in the order it is made.
final class Expressions {
    private var made = 0

    func node(_ kind: NodeKind) -> Node {
        made += 1
        return Node(id: NodeID(made), kind: kind)
    }

    func row(_ kinds: [NodeKind]) -> Slot {
        Slot(kinds.map(node))
    }

    func name(_ text: String) -> Slot {
        row([.name(Name(text)!)])
    }

    /// A tree holding every kind of node, every constant, and every letter,
    /// as a name in italic and in a function's name, upright.
    static func everything() throws -> ExpressionTree {
        let trees = Expressions()
        let atoms: [NodeKind] =
            (0...9).map { .digit(Digit($0)!) } + Constant.allCases.map { .constant($0) }
            + Comparison.allCases.map { .comparison($0) } + [
                .decimalPoint, .plus, .minus, .times, .divide, .equals, .defines, .factorial, .degree, .comma,
            ]
        let letters = Array(GlyphLetters.all)
        let names = letters.map { NodeKind.name(Name(String($0))!) }
        let functions = stride(from: 0, to: letters.count, by: 30).map { start in
            let text = String(letters[start..<min(start + 30, letters.count)])
            return trees.node(.function(Name(text.count == 1 ? text + text : text)!, argument: trees.name("x")))
        }
        let templates: [NodeKind] = [
            .fraction(numerator: trees.name("x"), denominator: Slot()),
            .power(base: trees.row([.name(Name("x")!), .plus]), exponent: trees.name("n")),
            .root(index: nil, radicand: trees.name("x")), .root(index: trees.name("n"), radicand: trees.name("x")),
            .absoluteValue(trees.name("x")), .brackets(trees.name("x")),
            .integral(limits: nil, integrand: trees.name("x"), variable: trees.name("x")),
            .integral(
                limits: IntegralLimits(lower: trees.name("a"), upper: trees.name("b")), integrand: trees.name("x"),
                variable: trees.name("x")),
            .sum(
                variable: trees.name("k"), lowerLimit: trees.name("a"), upperLimit: trees.name("n"),
                body: trees.name("k")),
            .product(
                variable: trees.name("k"), lowerLimit: trees.name("a"), upperLimit: trees.name("n"),
                body: trees.name("k")),
            .limit(variable: trees.name("x"), target: trees.name("a"), body: trees.name("x")),
            .derivative(variable: trees.name("x"), body: trees.name("y")),
            .matrix(MatrixCells([[trees.name("a"), trees.name("b")], [trees.name("c"), Slot()]])!),
            .system(SystemRows([trees.name("a"), Slot()])!),
        ]
        return try ExpressionTree(root: Slot((atoms + names + templates).map(trees.node) + functions))
    }
}

/// The letters of `Name`'s alphabet: Latin, and Greek less π, Π and Σ.
enum GlyphLetters {
    static let all: [Character] = [
        0x41...0x5A, 0x61...0x7A, 0x391...0x39F, 0x3A1...0x3A1, 0x3A4...0x3A9, 0x3B1...0x3BF, 0x3C1...0x3C9,
    ]
    .flatMap { $0.compactMap(Unicode.Scalar.init).map(Character.init) }
}
