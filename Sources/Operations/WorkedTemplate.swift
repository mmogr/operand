import ExpressionCore

/// The templates the engine works out: a derivative, an integral, a sum, a
/// product and a limit. No curve is sampled from one, so a line that holds
/// one is plotted from its answer.
extension Structure {
    /// Whether any part of the structure is one of the templates.
    public var holdsAWorkedTemplate: Bool {
        holdsAnOperation { head, _ in Self.worked.contains(head) }
    }

    /// Whether any part of the structure is an indefinite integral, whose
    /// result the engine checks.
    public var holdsAnIndefiniteIntegral: Bool {
        holdsAnOperation { head, count in head == .integral && count == 2 }
    }

    private static let worked: Set<Head> = [
        .derivative, .integral, .sum, .product, .limit, .limitFromLeft, .limitFromRight,
    ]

    /// Whether `isFound` is so of the head, and the count of children, of
    /// any part. The structure is walked with a list of its own, so one at
    /// the encoded form's depth bound is walked on a small stack.
    private func holdsAnOperation(where isFound: (Head, Int) -> Bool) -> Bool {
        var pending = [self]
        while let structure = pending.popLast() {
            switch structure {
            case .name, .whole, .decimal, .constant: break
            case .function(_, let arguments): pending += arguments
            case .matrix(let rows): pending += rows.joined()
            case .operation(let head, let children):
                if isFound(head, children.count) { return true }
                pending += children
            }
        }
        return false
    }
}
