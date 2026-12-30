import ExpressionCore

/// What the sign after `f(x)` means: `defines` where no other line of the
/// section defines f, and `equals` where one does. The keypad types `=` for
/// both, and both are drawn `=`, so the line says which it is (`Line.sentence`).
///
/// It is settled as the sign, or what stands left of it, is edited, and then it
/// is kept, in the line's own tree. So no change to another line alters what
/// this one means: with the line that defines f gone, `f(x) = 4` is refused,
/// and is never taken for the definition. `Change.editLine` settles it, and
/// nothing else does.
extension Worksheet {
    /// `edited`, which `line` of the section at `section` is to hold, with its
    /// sign settled, or as it is where the edit leaves what the sign means.
    ///
    /// `:=` typed by its own key says what it means, so it is left as typed, and
    /// so it is after a name alone, as in `a := 5`. A line an operation made
    /// defines nothing. A function the engine has is not defined, so
    /// `sin(x) = 1` is an equation.
    func settlingSign(of edited: ExpressionTree, for line: Line, in section: Int) -> ExpressionTree {
        guard line.origin == nil, let place = edited.firstRelation else { return edited }
        let sign = edited.root.nodes[place]
        let left = edited.root.nodes[..<place]
        let before = line.expression.left(of: sign.id)
        guard before != left else { return edited }
        let head = left.functionHead
        switch sign.kind {
        case .equals: break
        // The key's own `:=`, or one that stood after no `f(x)` and still does not.
        case .defines where before == nil || (before?.functionHead == nil && head == nil): return edited
        case .defines: break
        default: return edited
        }
        guard let function = edited.definableFunction else { return edited.settingSign(at: place, defines: false) }
        let isTaken = sections[section].lines.contains { $0.id != line.id && $0.defines(function) }
        return edited.settingSign(at: place, defines: !isTaken)
    }
}

extension Line {
    /// Whether the line defines `name`, or would once the rest of it reads.
    func defines(_ name: Name) -> Bool { origin == nil && expression.nameDefined == name }
}

extension ExpressionTree {
    /// What stands left of the node `id` in the line's own row, or `nil` when
    /// the row does not hold it.
    fileprivate func left(of id: NodeID) -> ArraySlice<Node>? {
        root.nodes.firstIndex { $0.id == id }.map { root.nodes[..<$0] }
    }
}
