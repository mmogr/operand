import EngineInterface
import ExpressionCore

/// Where an answer holds, as it is shown beneath it: statements in maths, all of
/// which are to be true, or only the names it turns on.
public enum ConditionForm: Hashable, Sendable {
    case statements([Statement])
    case names([Name])

    /// Two sides and the relation between them, or three and two: `−1 ≤ a ≤ 1`. A
    /// tree holds one relation at most, so each side is a tree of its own.
    public struct Statement: Hashable, Sendable {
        public let sides: [Side]
        /// One fewer than the sides.
        public let relations: [Relation]
    }

    /// A side of a statement: its tree, which is read, and what is drawn of it, on
    /// one line as it stands among words: the tree itself, or the two there are
    /// with a slash between them, as `A/P`.
    public struct Side: Hashable, Sendable {
        public let tree: ExpressionTree
        /// One, or two.
        public let drawn: [ExpressionTree]

        /// `nil` for a side that cannot be written.
        init?(_ side: Structure) {
            guard let tree = LineState.tree(side) else { return nil }
            self.tree = tree
            let parts = side.quotient.map { [$0.over, $0.under].compactMap(LineState.tree) } ?? []
            drawn = parts.count == 2 ? parts : [tree]
        }
    }

    /// The condition as it is shown. One with a side that cannot be written gives
    /// its names, as to leave a statement out would say that the answer holds
    /// where it does not.
    init(_ condition: EngineResult.Condition) {
        guard case .statements(let statements) = condition.content else {
            self = .names(condition.names)
            return
        }
        let shown = statements.compactMap { statement -> Statement? in
            let sides = statement.sides.compactMap(Side.init)
            return sides.count == statement.sides.count ? Statement(sides: sides, relations: statement.relations) : nil
        }
        self = shown.count == statements.count ? .statements(shown) : .names(condition.names)
    }

    /// What is said of the names: "This holds only for some values of a, b and c."
    public static func sentence(of names: [Name]) -> String {
        let first = names.dropLast().map(\.text).joined(separator: ", ")
        let last = names.last?.text ?? ""
        return "This holds only for some values of \(first.isEmpty ? last : "\(first) and \(last)")."
    }

    /// The condition as it is read after the answer: "Only where a is greater than
    /// 0 and b is not equal to 0."
    public var spokenForm: String {
        switch self {
        case .names(let names): return Self.sentence(of: names)
        case .statements(let statements):
            return "Only where " + statements.map(\.spokenForm).joined(separator: " and ") + "."
        }
    }
}

extension ConditionForm.Statement {
    fileprivate var spokenForm: String {
        zip(relations, sides.dropFirst()).reduce(sides[0].tree.spokenForm()) { said, next in
            "\(said) \(next.0.spokenForm()) \(next.1.tree.spokenForm())"
        }
    }
}

extension Structure {
    /// What this divides and by what, where the two read the same with a slash
    /// between them as over a rule: a name, a constant or a whole number below, and
    /// no sum or quotient above. `nil` for any other structure.
    fileprivate var quotient: (over: Structure, under: Structure)? {
        guard case .operation(.div, let parts) = self else { return nil }
        switch parts[1] {
        case .name, .constant: break
        case .whole(let number) where !number.isNegative: break
        default: return nil
        }
        switch parts[0] {
        case .operation(.mul, let factors) where factors.allSatisfy(\.isWithoutAQuotient): return (parts[0], parts[1])
        case .operation(.pow, _), .operation(.sqrt, _), .whole, .name, .constant, .function:
            return (parts[0], parts[1])
        default: return nil
        }
    }

    private var isWithoutAQuotient: Bool { if case .operation(.div, _) = self { false } else { true } }
}
