import ExpressionCore

/// The one order that what a condition says is written in, each thing once, whatever
/// order it is said in: what is equal, then the inequalities, then what is not equal,
/// each by the text of what it is of, and of one thing what a number bounds first.
/// `bridge/cases.py` has the same (`_in_order`).
///
/// It goes by how each is written: 0 < a is a > 0, and a > 0 with a ≤ 3 is 0 < a ≤ 3.
/// That 2a > 0 is a > 0, or that b < a is a > b, it does not tell.
extension EngineResult.Condition {
    /// The statements in their order. A number alone is on the right, but in a chain, and
    /// the first bound of a thing from below and its first from above are a chain, as the
    /// next two are.
    static func inOrder(_ statements: [Statement]) -> [Statement] {
        var bounds: [Statement] = []
        for bound in placed(statements.flatMap(\.bounds)) where !bounds.contains(bound) { bounds.append(bound) }
        var chains: [Statement] = []
        for low in bounds {
            guard case .comparison(let least) = low.relations[0], !least.pointsUp,
                let high = bounds.first(where: { $0.sides[0] == low.sides[0] && $0.isABoundFromAbove })
            else { continue }
            bounds.removeAll { $0 == low || $0 == high }
            chains.append(
                Statement(
                    sides: [low.sides[1]] + high.sides, relations: [.comparison(least.turned)] + high.relations))
        }
        return placed(bounds + chains)
    }

    private static func placed(_ statements: [Statement]) -> [Statement] {
        statements.map { ($0, $0.place) }.sorted { $0.1.lexicographicallyPrecedes($1.1) }.map(\.0)
    }
}

extension EngineResult.Condition.Statement {
    /// What it says as relations of two sides, each with what it is of first: the two
    /// bounds of a chain, or itself, turned round where a number alone is first.
    var bounds: [Self] {
        guard sides.count == 3, case .comparison(let least) = relations[0] else { return [withItsNumberLast] }
        return [
            Self(sides: [sides[1], sides[0]], relations: [.comparison(least.turned)]).withItsNumberLast,
            Self(sides: [sides[1], sides[2]], relations: [relations[1]]).withItsNumberLast,
        ]
    }

    private var withItsNumberLast: Self {
        guard sides[0].isANumberAlone, !sides[1].isANumberAlone else { return self }
        guard case .comparison(let sign) = relations[0] else {
            return Self(sides: sides.reversed(), relations: relations)
        }
        return Self(sides: sides.reversed(), relations: [.comparison(sign.turned)])
    }

    fileprivate var isABoundFromAbove: Bool {
        if case .comparison(let sign) = relations[0] { sign.pointsUp } else { false }
    }

    /// What it is put in its order by: its kind, the text of what it is of, whether a
    /// letter bounds that, and its own text.
    fileprivate var place: [UInt8] {
        let kind: UInt8 =
            switch relations[0] {
            case .equal: 0
            case .comparison: 1
            case .notEqual: 2
            }
        // A 0 is before anything in a text, so one that another starts with is before it.
        let bound = sides[sides.count - 1]
        return [kind] + Self.text(sides[sides.count - 2]) + [0, bound.isANumberAlone ? 0 : 1] + Self.text(structure)
    }

    /// Empty for one past the bounds of a structure, which is refused as it is written.
    private static func text(_ structure: Structure) -> [UInt8] { (try? structure.encodedExpression()) ?? [] }
}

extension Comparison {
    /// The sign that says the same with the sides turned round.
    fileprivate var turned: Self {
        switch self {
        case .less: .greater
        case .greater: .less
        case .lessOrEqual: .greaterOrEqual
        case .greaterOrEqual: .lessOrEqual
        }
    }
}

extension Structure {
    /// Whether nothing in it is a letter or a number an answer leaves free.
    fileprivate var isANumberAlone: Bool { freeNames.isEmpty && numbers.isEmpty }

    /// Whether it is written as infinity, or as a sum, a product or a quotient of it.
    var isInfinite: Bool {
        switch self {
        case .constant(.infinity): true
        case .operation(.add, let parts), .operation(.mul, let parts): parts.contains(where: \.isInfinite)
        case .operation(.div, let parts): parts[0].isInfinite
        default: false
        }
    }
}
