import ExpressionCore
import MathLayout

/// Trees made from a seed, the same for the same seed: rows of atoms and
/// templates of every kind, nested a few deep, with some slots empty.
struct TreeGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    /// SplitMix64.
    private mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }

    /// A whole number from 0 to `count` - 1.
    mutating func below(_ count: Int) -> Int {
        Int(next() % UInt64(count))
    }

    mutating func tree(_ trees: Trees = Trees()) throws -> ExpressionTree {
        try ExpressionTree(root: row(depth: 4, trees))
    }

    /// A row of up to five nodes; templates only while `depth` is above 0.
    mutating func row(depth: Int, _ trees: Trees) -> Slot {
        Slot((0..<below(6)).map { _ in node(depth: depth, trees) })
    }

    /// An atom, or a template of one kind in turn; the lint counts each
    /// kind as a branch.
    private mutating func node(depth: Int, _ trees: Trees) -> Node {  // swiftlint:disable:this cyclomatic_complexity
        guard depth > 0, below(3) == 0 else {
            let atoms = Array("0123456789.xyπ∞+-*/=!°,")
            return trees.node(Trees.kind(atoms[below(atoms.count)]))
        }
        let inner = depth - 1
        let kind: NodeKind =
            switch below(16) {
            case 0: .fraction(numerator: row(depth: inner, trees), denominator: row(depth: inner, trees))
            case 1: .power(base: row(depth: inner, trees), exponent: row(depth: inner, trees))
            case 2: .root(index: nil, radicand: row(depth: inner, trees))
            case 3: .root(index: row(depth: inner, trees), radicand: row(depth: inner, trees))
            case 4: .function(Name(below(2) == 0 ? "sin" : "f")!, argument: row(depth: inner, trees))
            case 5: .absoluteValue(row(depth: inner, trees))
            case 6: .brackets(row(depth: inner, trees))
            case 7: .integral(limits: nil, integrand: row(depth: inner, trees), variable: row(depth: inner, trees))
            case 8:
                .integral(
                    limits: IntegralLimits(lower: row(depth: inner, trees), upper: row(depth: inner, trees)),
                    integrand: row(depth: inner, trees), variable: row(depth: inner, trees))
            case 9:
                .sum(
                    variable: row(depth: inner, trees), lowerLimit: row(depth: inner, trees),
                    upperLimit: row(depth: inner, trees), body: row(depth: inner, trees))
            case 10:
                .product(
                    variable: row(depth: inner, trees), lowerLimit: row(depth: inner, trees),
                    upperLimit: row(depth: inner, trees), body: row(depth: inner, trees))
            case 11:
                .limit(
                    variable: row(depth: inner, trees), target: row(depth: inner, trees), body: row(depth: inner, trees)
                )
            case 12: .derivative(variable: row(depth: inner, trees), body: row(depth: inner, trees))
            case 13:
                .matrix(
                    MatrixCells(
                        (0...below(3)).map { _ in (0..<3).map { _ in row(depth: inner, trees) } })!)
            case 14: .system(SystemRows((0..<2 + below(3)).map { _ in row(depth: inner, trees) })!)
            default: .name(Name("ab")!)
            }
        return trees.node(kind)
    }
}

/// Every slot and node of `tree`, as the boxes a layout of it has, each
/// once.
func contents(of tree: ExpressionTree) -> [BoxContent] {
    var found: [BoxContent] = [.slot(.root)]
    var pending = [tree.root]
    while let slot = pending.popLast() {
        for node in slot.nodes {
            found.append(.node(node.id))
            for (role, inner) in node.kind.slots {
                found.append(.slot(.slot(role, template: node.id)))
                pending.append(inner)
            }
        }
    }
    return found
}
