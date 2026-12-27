import ExpressionCore

/// An answer that only says the line again: a line typed whose every form
/// is maths that reads as the line does, as `x² − 1` simplified, which the
/// engine gives back as it was. It is not drawn a second time beside the
/// line. The two are compared with the signs of their fractions before them
/// (`Structure.withSignsBeforeFractions`), as the answer is drawn so, however
/// the line was typed. A definition is compared by what it defines its name as, as that
/// is its value. An answer with any other form, as `1/3` with its decimal,
/// or one that reads otherwise, as `3x` for `2x + x`, is drawn as it is, and so is
/// one that says where it holds, which the line does not.
extension Line {
    /// Whether the line's answer says only the line again.
    public var answerRepeatsTheLine: Bool {
        guard origin == nil, case .answered = state, state.condition == nil,
            let structure = try? expression.read(with: names)
        else {
            return false
        }
        let line: Structure =
            if case .operation(.define, let parts) = structure { parts[1] } else { structure }
        let typed = line.withSignsBeforeFractions
        let forms = state.forms
        return !forms.isEmpty
            && forms.allSatisfy { form in
                if case .maths(let tree) = form.content, !form.isApproximate {
                    (try? tree.read(with: names))?.withSignsBeforeFractions == typed
                } else {
                    false
                }
            }
    }
}
