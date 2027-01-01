import EngineInterface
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
        guard origin == nil, case .answered = state, state.condition == nil, let typed = valueTyped else {
            return false
        }
        let forms = state.forms
        return !forms.isEmpty && forms.allSatisfy { $0.reads(as: typed, with: names) }
    }

    /// What the line asks the engine for as soon as it is answered, with no tap:
    /// the other forms of an answer that says only the line again, where that is a
    /// number with no name in it, as √2 is. Its decimal is what the line shows
    /// (`answerForms(wholeNumber:)`). `nil` for any other line, and for one
    /// that has them.
    public var decimalToAsk: FormsRequest? {
        guard let forms = state.formsToAsk, !forms.expression.holdsName, answerRepeatsTheLine else { return nil }
        return forms
    }

    /// Whether the line's answer is one exact number, with no name in it.
    var isAnsweredByAnExactNumber: Bool {
        switch state {
        case .answered(.number, _): return true
        case .answered(.result(let result), _):
            guard let first = result.forms.first else { return false }
            if case .matrix = first.expression { return false }
            guard case .maths = state.forms.first?.content else { return false }
            return !first.isApproximate && !first.expression.holdsName
        default: return false
        }
    }

    /// The forms the line's answer is shown in, in the order a tap turns through
    /// them: those of its state (`LineState.forms(wholeNumber:)`), but for an exact
    /// number that says only the line again, where its decimal comes next. That is
    /// what the line shows for it, as ≈ 1.414213562 beside √2, and √2 is not drawn a
    /// second time. The number is what it was: the lines that use a name defined as
    /// it are given the first form of the state.
    func answerForms(wholeNumber: Name? = nil, avoiding used: Set<Name> = []) -> [AnswerForm] {
        let forms = state.forms(wholeNumber: wholeNumber, avoiding: used)
        guard origin == nil, forms.count > 1, state.condition == nil, case .answered(.result(let result), _) = state,
            let first = result.forms.first, !first.expression.holdsName, forms[1].isApproximate,
            let typed = valueTyped, forms[0].reads(as: typed, with: names)
        else { return forms }
        return Array(forms.dropFirst())
    }

    /// What the line says as it was typed, or defines its name as, with the signs of
    /// its fractions before them and a power of e as an answer has it; `nil` where it does
    /// not read.
    private var valueTyped: Structure? {
        guard let structure = try? expression.read(with: names) else { return nil }
        let value = if case .operation(.define, let parts) = structure { parts[1] } else { structure }
        return value.withPowersOfE.withSignsBeforeFractions
    }
}

extension AnswerForm {
    /// Whether it is exact, and maths that reads as `typed` does, whose fractions
    /// have their signs before them.
    fileprivate func reads(as typed: Structure, with names: [Name: NameMeaning]) -> Bool {
        guard case .maths(let tree) = content, !isApproximate else { return false }
        return (try? tree.read(with: names))?.withSignsBeforeFractions == typed
    }
}

extension Structure {
    /// Whether a name is in it, a variable of a template's among them. A function
    /// the engine has is none.
    fileprivate var holdsName: Bool { !names.isSubset(of: Name.engineFunctions) }
}
