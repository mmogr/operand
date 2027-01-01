import ExpressionCore

/// Which form each line's answer is shown in. A line is shown in its
/// answer's first form until a tap turns it to the next, and after the last
/// back to the first (docs/spec.md, Results).
///
/// It is how a line is shown, not part of the worksheet: it is not saved and
/// makes no step to undo, and a line whose answer changes is shown in its
/// new answer's first form.
public struct ShownForms: Hashable, Sendable {
    /// Each line turned, with the state it was turned in and the index of
    /// the form it was turned to.
    private var turned: [LineID: Turned] = [:]

    private struct Turned: Hashable {
        let state: LineState
        let index: Int
    }
    /// Each line whose other cases are shown, with what the line held then, so that
    /// an answer that comes again as a slider moves a value leaves them open.
    private var opened: [LineID: ExpressionTree] = [:]

    public init() {}

    /// The form `line` is shown in, or `nil` when its answer has none, with
    /// `wholeNumber` for any whole number in it, or letters of its own that are not in
    /// `used` (`LineState.forms`).
    public func form(of line: Line, wholeNumber: Name? = nil, avoiding used: Set<Name> = []) -> AnswerForm? {
        let forms = line.answerForms(wholeNumber: wholeNumber, avoiding: used)
        guard !forms.isEmpty else { return nil }
        return forms[index(of: line) % forms.count]
    }

    /// The form the value of a name that `line` defines is shown in where the line is
    /// not beside it: the one the line was turned to, or else the first of its answer,
    /// as √2 for a line that says only ≈ 1.414213562 after its own √2.
    func value(of line: Line, wholeNumber: Name? = nil, avoiding used: Set<Name> = []) -> AnswerForm? {
        index(of: line) > 0
            ? form(of: line, wholeNumber: wholeNumber, avoiding: used)
            : line.state.forms(wholeNumber: wholeNumber, avoiding: used).first
    }

    /// Whether the cases of `line`'s answer that are not shown at first are.
    public func showsOtherCases(of line: Line) -> Bool { opened[line.id] == line.expression }

    /// Shows them, or no longer does.
    public mutating func toggleOtherCases(of line: Line) {
        opened[line.id] = showsOtherCases(of: line) ? nil : line.expression
    }

    /// Turns `line` to its answer's next form, or after its last to its
    /// first. A line with fewer than two forms is not turned.
    public mutating func turn(_ line: Line) {
        let count = line.answerForms().count
        guard count > 1 else { return }
        turned[line.id] = Turned(state: line.state, index: (index(of: line) + 1) % count)
    }

    /// Shows `line`, whose other forms a tap on its first asked for and which
    /// has just taken them in, in its second, whichever it was turned to
    /// when it last held the same answer.
    public mutating func turnToSecond(_ line: Line) {
        guard line.answerForms().count > 1 else { return }
        turned[line.id] = Turned(state: line.state, index: 1)
    }

    private func index(of line: Line) -> Int {
        guard let turn = turned[line.id], turn.state == line.state else { return 0 }
        return turn.index
    }
}
