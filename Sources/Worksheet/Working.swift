import EngineInterface
import ExpressionCore

/// Working out each line's state from its expression, after every change.
///
/// Each section is read from the top down, with the names defined above
/// each line (`Scope`). A line asks one question, an `EngineRequest`, about
/// its structure with those names replaced by their values: a line typed
/// asks for that simplified, or, if it is a definition, what it defines the
/// name as, unless that is an equation, an inequality, a list, a tuple, a matrix, or one
/// name, or i or ∞, or it defines a function, which asks nothing and is
/// shown as typed; a line an operation made asks that operation, with the arguments its badge gave,
/// the names in what it puts in place of a name replaced too.
/// Working out reads each line and works out no sum, so no change costs
/// more than reading the worksheet. A line that is one plain number, or
/// defines a name as one, is its own answer at once, so the lines below that
/// use the name, and the curves, never wait for it while a slider moves
/// (`PlainNumber`). A line that asks anything else waits, and
/// `Recalculation` answers it, by the native arithmetic where the line is
/// of its shape (ADR 0002) and otherwise by the engine. A line an
/// operation made always asks the engine. The structure goes to the engine
/// as it was read, angles in degrees included.
///
/// An answer is kept for as long as the line asks the same question, so a
/// change works out again only the lines it reaches.
extension Worksheet {
    /// The worksheet with every line's state worked out again, reading
    /// each line and working out no sum: a line that asks anything, and is
    /// not one plain number, waits for `Recalculation` to work it out.
    func worked() -> Worksheet {
        var worked = self
        for section in worked.sections.indices { worked.sections[section].work() }
        return worked
    }
}

extension Section {
    /// Works out the state of each line of the section again, with what
    /// `supposition` says in place of each answer still to come, if one is
    /// given.
    mutating func work(supposing supposition: Supposition? = nil) {
        var scope = Scope(supposing: supposition)
        for index in lines.indices {
            lines[index].names = scope.meanings
            let state = scope.work(lines[index], above: lines[(index + 1)...])
            lines[index].state = state
            lines[index].reading = scope.reading
            lines[index].given = scope.given(to: lines[index])
            if case .waitingForInput = state { continue }
            lines[index].saved = nil
        }
    }
}

extension Line {
    /// The line's state once it asks about `structure`, with `arguments` for
    /// the operation that made it, keeping its answer,
    /// or its cancel, if it asks the same question as when it was answered
    /// or cancelled, or taking one read from a saved worksheet for that
    /// question, or the number it is; otherwise it waits.
    func working(_ structure: Structure, arguments: [Structure]) -> LineState {
        if origin == nil, structure.isShownAsTyped { return .asTyped }
        let request = EngineRequest(
            operation: origin?.operation ?? .simplify, expression: structure, arguments: arguments)
        if case .answered(_, let asked) = state, asked == request { return state }
        if case .stopped(let asked) = state, asked == request { return state }
        if origin == nil, PlainNumber(structure) != nil, let number = try? structure.exactValue() {
            return .answered(.number(number), for: request)
        }
        if let saved, case .answered(_, let asked) = saved, asked == request { return saved }
        // Once no answer is kept, as one an app that solves more has saved is.
        if structure.isInequality { return .refused(.takesNoInequality) }
        if case .operation(.system, let rows) = structure {
            guard origin?.operation == .solve else { return .refused(.takesNoSystem) }
            if rows.contains(where: \.isInequality) { return .refused(.takesNoInequality) }
        }
        return .waiting(request)
    }
}

extension Structure {
    /// Whether a line typed as this has nothing to work out: an equation, an
    /// inequality or a chain, a system, a list, a tuple or a matrix, which simplify does not apply to (as
    /// `Operation.Target` reads an expression), or one name or constant,
    /// which is its own value. π and e are too, but each has a decimal to show,
    /// which the engine gives once it has answered (`Line.decimalToAsk`).
    var isShownAsTyped: Bool {
        switch self {
        case .constant(let constant): constant != .pi && constant != .euler
        case .name, .matrix, .operation(.equation, _), .operation(.list, _), .operation(.tuple, _),
            .operation(.system, _):
            true
        default: isInequality
        }
    }
}
