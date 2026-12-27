/// The relation an inequality says holds between its two sides.
public enum Comparison: CaseIterable, Hashable, Sendable {
    case less
    case greater
    case lessOrEqual
    case greaterOrEqual

    /// The sign it is typed and drawn as.
    public var sign: String {
        switch self {
        case .less: "<"
        case .greater: ">"
        case .lessOrEqual: "≤"
        case .greaterOrEqual: "≥"
        }
    }

    /// The head of an inequality with it.
    public var head: Head {
        switch self {
        case .less: .less
        case .greater: .greater
        case .lessOrEqual: .lessOrEqual
        case .greaterOrEqual: .greaterOrEqual
        }
    }

    /// Its kind of node.
    var tag: KindTag {
        switch self {
        case .less: .less
        case .greater: .greater
        case .lessOrEqual: .lessOrEqual
        case .greaterOrEqual: .greaterOrEqual
        }
    }

    /// The phrase its sign is said by.
    var phrase: Phrase {
        switch self {
        case .less: .less
        case .greater: .greater
        case .lessOrEqual: .lessOrEqual
        case .greaterOrEqual: .greaterOrEqual
        }
    }
}

extension Head {
    /// The relation the head says, or `nil` for one that is no inequality.
    public var comparison: Comparison? { Comparison.allCases.first { $0.head == self } }
}

extension ExpressionTree {
    /// Whether an inequality's sign stands anywhere in this, read or not.
    public var holdsAComparison: Bool {
        var holds = false
        root.walk(in: .root) { node, _, _ in
            if case .comparison = node.kind { holds = true }
        }
        return holds
    }
}

extension Structure {
    /// Whether this says an inequality, as `y < x + 1`.
    public var isInequality: Bool {
        if case .operation(let head, _) = self { head.comparison != nil } else { false }
    }
}
