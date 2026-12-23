import EngineInterface
import ExpressionCore

/// Working out each line's state from its expression, after every change.
///
/// Each section is read from the top down, with the names defined above
/// each line (`Scope`). A line asks one question, an `EngineRequest`, about
/// its structure with those names replaced by their values: a line typed
/// asks for that simplified, or, if it is a definition, what it defines the
/// name as, unless that is an equation, a list, a tuple, a matrix, or one
/// name or constant, or it defines a function, which asks nothing and is
/// shown as typed; a line an operation made asks that operation, with the arguments its badge gave,
/// the names in what it puts in place of a name replaced too.
/// Working out reads each line and runs no arithmetic, so no change costs
/// more than reading the worksheet: a line that asks anything waits, and
/// `Recalculation` answers it, by the native arithmetic where the line is
/// of its shape (ADR 0002) and otherwise by the engine. A line an
/// operation made always asks the engine. The structure goes to the engine
/// as it was read, angles in degrees included.
///
/// An answer is kept for as long as the line asks the same question, so a
/// change works out again only the lines it reaches.
extension Worksheet {
    /// The worksheet with every line's state worked out again, reading
    /// each line and running no arithmetic: a line that asks anything waits
    /// for `Recalculation` to work it out.
    func worked() -> Worksheet {
        var worked = self
        for section in worked.sections.indices {
            var scope = Scope()
            for index in worked.sections[section].lines.indices {
                worked.sections[section].lines[index].names = scope.meanings
                let state = scope.work(worked.sections[section].lines[index])
                worked.sections[section].lines[index].state = state
                worked.sections[section].lines[index].reading = scope.reading
                if case .waitingForInput = state { continue }
                worked.sections[section].lines[index].saved = nil
            }
        }
        return worked
    }
}

extension Line {
    /// The line's state once it asks about `structure`, with `arguments` for
    /// the operation that made it, keeping its answer,
    /// or its cancel, if it asks the same question as when it was answered
    /// or cancelled, or taking one read from a saved worksheet for that
    /// question; otherwise it waits.
    func working(_ structure: Structure, arguments: [Structure]) -> LineState {
        if origin == nil, structure.isShownAsTyped { return .asTyped }
        let request = EngineRequest(
            operation: origin?.operation ?? .simplify, expression: structure, arguments: arguments)
        if case .answered(_, let asked) = state, asked == request { return state }
        if case .stopped(let asked) = state, asked == request { return state }
        if let saved, case .answered(_, let asked) = saved, asked == request { return saved }
        return .waiting(request)
    }
}

extension Structure {
    /// Whether a line typed as this has nothing to work out: an equation, a
    /// list, a tuple or a matrix, which simplify does not apply to (as
    /// `Operation.Target` reads an expression), or one name or constant,
    /// which is its own value.
    var isShownAsTyped: Bool {
        switch self {
        case .name, .constant, .matrix, .operation(.equation, _), .operation(.list, _), .operation(.tuple, _): true
        default: false
        }
    }
}
