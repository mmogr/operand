import ExpressionCore

extension Structure {
    /// The names free in the structure, each once, in the order they first
    /// appear in its encoded form. A function's name is not one. The
    /// variable of a definite integral, a sum, a product or a limit is bound
    /// in its body, and is free only where it appears in a limit or a
    /// target. The variable of an indefinite integral or a derivative is
    /// free, as the result depends on it.
    ///
    /// The structure is walked with a list of its own, so a structure at
    /// the encoded form's depth bound is walked on a small stack.
    public var freeNames: [Name] {
        var names: [Name] = []
        var seen: Set<Name> = []
        var pending: [(Structure, bound: Set<Name>)] = [(self, [])]
        while let (structure, bound) = pending.popLast() {
            switch structure {
            case .name(let name):
                if !bound.contains(name), seen.insert(name).inserted { names.append(name) }
            case .whole, .decimal, .constant: break
            case .function(_, let arguments): pending += arguments.reversed().map { ($0, bound) }
            case .matrix(let rows): pending += rows.joined().reversed().map { ($0, bound) }
            case .operation(let head, let children):
                pending += Self.binding(head, children, bound).reversed()
            }
        }
        return names
    }

    /// The children of an operation, each with the names bound in it.
    private static func binding(
        _ head: Head, _ children: [Structure], _ bound: Set<Name>
    ) -> [(Structure, bound: Set<Name>)] {
        let variable: Name? = if children.count > 1, case .name(let name) = children[1] { name } else { nil }
        switch head {
        case .integral where children.count == 4, .sum, .product, .limit, .limitFromLeft, .limitFromRight:
            // The body binds the variable, which is itself no occurrence.
            return [(children[0], bound.union(variable.map { [$0] } ?? []))]
                + children.dropFirst(2).map { ($0, bound) }
        default: return children.map { ($0, bound) }
        }
    }
}
