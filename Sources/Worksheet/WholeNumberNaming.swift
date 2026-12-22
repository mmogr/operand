import ExpressionCore

/// The letter a line's answer shows any whole number by, as the k of
/// `x = kπ`: the first of k, n, m, j and then the other lower-case letters
/// that no line of the worksheet holds as a name, in its expression or in
/// what its operation took (`Name.wholeNumber(avoiding:)`). It is chosen
/// where the answer is shown and is not saved: the answer holds the
/// constant, so a name typed later moves the letter, and never the reverse.
extension Worksheet {
    /// The letter for `line`'s answer, or `nil` when its answer holds no
    /// whole number to name.
    public func wholeNumberName(for line: Line) -> Name? {
        guard case .answered(.result(let result), _) = line.state,
            result.forms.contains(where: { $0.expression.holdsWholeNumber })
        else { return nil }
        var used: Set<Name> = []
        for line in sections.flatMap(\.lines) {
            used.formUnion(line.expression.names)
            for argument in line.origin?.arguments ?? [] { used.formUnion(argument.names) }
        }
        return .wholeNumber(avoiding: used)
    }
}
