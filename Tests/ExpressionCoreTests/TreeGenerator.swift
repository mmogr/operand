@testable import ExpressionCore

/// SplitMix64: a generator whose every draw follows from its seed, so a
/// failing case is the same case on every run and every machine.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}

/// Trees of every kind, nested, with empty slots and absent ones, drawn from
/// a seeded generator, with identities from one source.
struct TreeGenerator {
    private var random: SeededGenerator
    private let ids = IdentitySource()

    init(seed: UInt64) {
        random = SeededGenerator(seed: seed)
    }

    /// A tree whose templates nest at most `depth` deep.
    mutating func tree(depth: Int = 3) -> ExpressionTree {
        // A tree of depth 3 from one source is well formed.
        (try? ExpressionTree(root: slot(depth: depth)))!
    }

    private mutating func slot(depth: Int) -> Slot {
        Slot((0..<Int.random(in: 0...4, using: &random)).map { _ in node(depth: depth) })
    }

    private mutating func node(depth: Int) -> Node {
        let id = (try? ids.make())!
        let tags = depth > 0 ? KindTag.allCases : KindTag.allCases.filter(\.isAtom)
        // The four signs of an inequality are drawn as often as one other kind.
        let signs = Comparison.allCases.map(\.tag)
        var tag = tags.filter { !signs.dropFirst().contains($0) }.randomElement(using: &random)!
        if tag == signs[0] { tag = signs.randomElement(using: &random)! }
        return Node(id: id, kind: kind(tag, depth: depth - 1))
    }

    // One case per kind, with no `default`, so a new kind is generated
    // before this compiles; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    mutating func kind(_ tag: KindTag, depth: Int) -> NodeKind {
        switch tag {
        case .digit: return .digit(Digit(Int.random(in: 0...9, using: &random))!)
        case .decimalPoint: return .decimalPoint
        case .name: return .name(Name(["x", "y", "e", "θ", "ab"].randomElement(using: &random)!)!)
        case .constant: return .constant(Constant.allCases.randomElement(using: &random)!)
        case .plus: return .plus
        case .minus: return .minus
        case .times: return .times
        case .divide: return .divide
        case .equals: return .equals
        case .defines: return .defines
        case .less: return .comparison(.less)
        case .greater: return .comparison(.greater)
        case .lessOrEqual: return .comparison(.lessOrEqual)
        case .greaterOrEqual: return .comparison(.greaterOrEqual)
        case .factorial: return .factorial
        case .degree: return .degree
        case .comma: return .comma
        case .fraction: return .fraction(numerator: slot(depth: depth), denominator: slot(depth: depth))
        case .power: return .power(base: slot(depth: depth), exponent: slot(depth: depth))
        case .root: return .root(index: maybe(depth: depth), radicand: slot(depth: depth))
        case .function:
            return .function(Name(["sin", "ln", "f"].randomElement(using: &random)!)!, argument: slot(depth: depth))
        case .absoluteValue: return .absoluteValue(slot(depth: depth))
        case .brackets: return .brackets(slot(depth: depth))
        case .integral:
            let limits =
                Bool.random(using: &random)
                ? IntegralLimits(lower: slot(depth: depth), upper: slot(depth: depth)) : nil
            return .integral(limits: limits, integrand: slot(depth: depth), variable: slot(depth: depth))
        case .sum:
            return .sum(
                variable: slot(depth: depth), lowerLimit: slot(depth: depth), upperLimit: slot(depth: depth),
                body: slot(depth: depth))
        case .product:
            return .product(
                variable: slot(depth: depth), lowerLimit: slot(depth: depth), upperLimit: slot(depth: depth),
                body: slot(depth: depth))
        case .limit: return .limit(variable: slot(depth: depth), target: slot(depth: depth), body: slot(depth: depth))
        case .derivative: return .derivative(variable: slot(depth: depth), body: slot(depth: depth))
        case .matrix:
            let (rows, columns) = (Int.random(in: 1...3, using: &random), Int.random(in: 1...3, using: &random))
            let cells = (0..<rows).map { _ in (0..<columns).map { _ in slot(depth: depth) } }
            return .matrix(MatrixCells(cells)!)
        }
    }

    private mutating func maybe(depth: Int) -> Slot? {
        Bool.random(using: &random) ? slot(depth: depth) : nil
    }
}

extension KindTag {
    /// A kind with no slots.
    fileprivate var isAtom: Bool {
        switch self {
        case .digit, .decimalPoint, .name, .constant, .plus, .minus, .times, .divide, .equals, .defines, .less,
            .greater, .lessOrEqual,
            .greaterOrEqual, .factorial,
            .degree, .comma:
            true
        case .fraction, .power, .root, .function, .absoluteValue, .brackets, .integral, .sum, .product, .limit,
            .derivative, .matrix:
            false
        }
    }
}
