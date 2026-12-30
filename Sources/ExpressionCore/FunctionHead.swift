/// The start of a line that says what a function is: `f(x)`, left of a sign.
/// Whether the sign defines the function or says that two things are equal is
/// in the sign itself, `defines` or `equals`; what stands left of it only says
/// that it could be either.
extension ExpressionTree {
    /// The place in the line's own row of its first `=`, `:=` or inequality's
    /// sign, or `nil` when it has none.
    public var firstRelation: Int? {
        root.nodes.firstIndex {
            switch $0.kind {
            case .equals, .defines, .comparison: true
            default: false
            }
        }
    }

    /// The function's name, when what stands left of the line's first relation
    /// is `f(x)` (`ArraySlice.functionHead`).
    public var functionHead: Name? { firstRelation.flatMap { root.nodes[..<$0].functionHead } }

    /// The function that the line could define: the one it starts with, as f in
    /// `f(x) = 4`, unless the engine has it, as `sin`. Where it is `nil`, `=` is
    /// an equation and `:=` is drawn as it is.
    public var definableFunction: Name? {
        functionHead.flatMap { Name.engineFunctions.contains($0) ? nil : $0 }
    }

    /// The line with the sign at `place` of its own row as `:=` if it `defines`,
    /// and as `=` if not. The node keeps its identity and so every place of
    /// the cursor stands.
    public func settingSign(at place: Int, defines: Bool) -> ExpressionTree {
        var root = root
        root.nodes[place].kind = defines ? .defines : .equals
        return ExpressionTree(unchecked: root)
    }
}

extension ArraySlice<Node> {
    /// The function's name, when the run is a name and one pair of brackets
    /// that holds only names and commas: `f(x)`, `f(x, y)` and, part way
    /// through being typed, `f()`. The brackets are a node of their own, as
    /// the keypad makes them, or the template a call is written with.
    public var functionHead: Name? {
        let (name, held): (Name, Slot)
        switch (count, first?.kind, last?.kind) {
        case (1, .function(let function, let argument), _): (name, held) = (function, argument)
        case (2, .name(let function), .brackets(let contents)): (name, held) = (function, contents)
        default: return nil
        }
        let holdsOnlyNames = held.nodes.allSatisfy { if case .name = $0.kind { true } else { $0.kind == .comma } }
        return holdsOnlyNames ? name : nil
    }
}
