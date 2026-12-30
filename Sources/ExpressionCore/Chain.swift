/// Two inequalities said as one, as `0 < x ≤ 3`: three sides, and between them
/// two of `<`, `≤`, `>` and `≥` that point the same way. This is the one home of
/// which signs make a chain (`Comparison.makeAChain`); a line, a row of a system
/// and what an answer holds for are all held to it.
///
/// It is kept as typed, so `3 ≥ x > 0` is not turned round. In a tree it has no
/// kind of its own: it is a row with the two signs in it. A structure holds it as
/// the second inequality with the first as its left side, `0 < x ≤ 3` being
/// `["le",["lt",0,"x"],3]`. No row reads to that in any other way, since an
/// inequality is no side of one.
public struct Chain: Hashable, Sendable {
    /// The three sides, in the order they are typed.
    public let sides: [Structure]
    /// What holds between the first two, and between the last two.
    public let signs: [Comparison]
}

extension Comparison {
    /// Whether the sign has its lesser side on the left, as `<` and `≤` do.
    public var pointsUp: Bool { self == .less || self == .lessOrEqual }

    /// Whether `signs`, all the signs of one row in the order they stand, make a
    /// chain: two, pointing the same way.
    static func makeAChain(_ signs: [Comparison]) -> Bool {
        signs.count == 2 && signs[0].pointsUp == signs[1].pointsUp
    }
}

extension Structure {
    /// The chain this is, or `nil` for anything else, as one with a sign too many.
    public var chain: Chain? {
        guard case .operation(let outer, let last) = self, let second = outer.comparison, last.count == 2,
            case .operation(let inner, let first) = last[0], let sign = inner.comparison, first.count == 2,
            Comparison.makeAChain([sign, second]), !first[0].isInequality
        else { return nil }
        return Chain(sides: first + [last[1]], signs: [sign, second])
    }
}

extension ExpressionTree {
    /// Whether the line is a chain or holds a system, whether or not it reads:
    /// what a saved worksheet has held since version 9 (`SavedForm`).
    public var holdsASystemOrAChain: Bool { root.isAChain || holdsASystem }

    /// Whether a system stands anywhere in this, read or not.
    public var holdsASystem: Bool {
        var holds = false
        root.walk(in: .root) { node, _, _ in
            if case .system = node.kind { holds = true }
        }
        return holds
    }
}

extension Slot {
    /// Whether the row's own signs are those of a chain, with whatever stands
    /// between them, or nothing.
    fileprivate var isAChain: Bool {
        let signs = nodes.map(\.kind).filter(\.isRelation)
        let comparisons = signs.compactMap { if case .comparison(let sign) = $0 { sign } else { nil } }
        return comparisons.count == signs.count && Comparison.makeAChain(comparisons)
    }
}

extension NodeKind {
    /// Whether this is a sign between two sides: `=`, `:=` or an inequality's.
    var isRelation: Bool {
        switch self {
        case .equals, .defines, .comparison: true
        default: false
        }
    }
}
