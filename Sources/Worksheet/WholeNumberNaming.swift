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
        return .wholeNumber(avoiding: namesInUse)
    }

    /// The names that no letter for a number in `line`'s answer may be, where the answer
    /// is one shown by its cases, or has numbers left free in it: those of every line.
    /// None for any other answer, which needs no more than `wholeNumberName(for:)`.
    public func namesToAvoid(for line: Line) -> Set<Name> {
        guard case .answered(.result(let result), _) = line.state, result.numbers != (0, 0), result.forms.isEmpty
        else { return [] }
        return namesInUse
    }

    /// Each name a line holds, in its expression or in what its operation took.
    private var namesInUse: Set<Name> {
        var used: Set<Name> = []
        for line in sections.flatMap(\.lines) {
            used.formUnion(line.expression.names)
            for argument in line.origin?.arguments ?? [] { used.formUnion(argument.names) }
        }
        return used
    }
}
