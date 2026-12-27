import EngineInterface

/// A result's other forms, which the engine gives on a request of their own
/// (`FormsRequest`) once a tap on the result asks for them: the first form
/// is shown at once, and the others are taken in when they come.
extension LineState {
    /// What the line asks the engine for when its answer is tapped: the
    /// other forms of an exact result the engine gave alone. `nil` for any
    /// other line, as one with forms already, an approximate one, a
    /// number the native arithmetic worked out, whose forms are its own, or
    /// a family of solutions, which has no other form: a decimal of
    /// `x = kπ` would be of no one member. Nor does one whose remark leads,
    /// as "Every number except x = √2.", ask: what is left out is that
    /// number alone, and not one near it.
    public var formsToAsk: FormsRequest? {
        guard case .answered(.result(let result), _) = self, result.forms.count == 1, !result.forms[0].isApproximate,
            !result.forms[0].expression.holdsWholeNumber, !result.remark.leads
        else { return nil }
        return FormsRequest(result.forms[0].expression)
    }
}

extension Worksheet {
    /// The worksheet with the line `id`'s answer to `request` given the
    /// other forms in `found`, the engine's reply to the line's
    /// `formsToAsk`, after the form it holds. Set aside, leaving the
    /// worksheet as it was, when the line no longer holds that answer alone
    /// or `found` does not start with its form. It works nothing out again:
    /// the value is the same, and so are how it was checked, what is said
    /// beside it and where it holds.
    public func takingForms(_ id: LineID, of request: EngineRequest, _ found: EngineResult) -> Worksheet {
        guard let (section, index) = place(of: id),
            case .answered(.result(let held), let asked) = sections[section].lines[index].state, asked == request,
            held.forms.count == 1, found.forms.first == held.forms.first
        else { return self }
        var taken = self
        let result = EngineResult(
            held.forms[0], otherForms: Array(found.forms.dropFirst()), check: held.check, remark: held.remark,
            onlyWhere: held.onlyWhere)
        taken.sections[section].lines[index].state = .answered(.result(result), for: request)
        return taken
    }
}
