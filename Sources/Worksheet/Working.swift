import EngineInterface
import ExpressionCore

/// Working out each line's state from its expression, after every change.
///
/// Each section is read from the top down, with the names defined above
/// each line (`Scope`). A line asks one question, an `EngineRequest`, about
/// its structure with those names replaced by their values: a line typed
/// asks for that simplified, or, if it is a definition, what it defines the
/// name as, unless that is an equation, a list, a tuple, a matrix, or one
/// name or constant, which asks nothing and is shown as typed; a line an
/// operation made asks that operation, with the arguments its badge gave.
/// A line typed is worked out first by the native arithmetic (ADR 0002),
/// which answers at once unless the line needs the engine; a line an
/// operation made always asks the engine. The structure goes to the engine
/// as it was read, angles in degrees included.
///
/// An answer is kept for as long as the line asks the same question, so a
/// change works out again only the lines it reaches.
extension Worksheet {
    /// The worksheet with every line's state worked out again. Unless
    /// `computing`, the native arithmetic is not run, and a line it would
    /// answer waits for `Recalculation` to work it out.
    func worked(computing: Bool = true) -> Worksheet {
        var worked = self
        for section in worked.sections.indices {
            var scope = Scope(computing: computing)
            for index in worked.sections[section].lines.indices {
                let state = scope.work(worked.sections[section].lines[index])
                worked.sections[section].lines[index].state = state
                if case .waitingForInput = state { continue }
                worked.sections[section].lines[index].saved = nil
            }
        }
        return worked
    }
}

extension Line {
    /// The line's state once it asks about `structure`, keeping its answer
    /// if it asks the same question as when it was answered. Unless
    /// `computing`, a question for the native arithmetic waits.
    func working(_ structure: Structure, computing: Bool) -> LineState {
        if origin == nil, structure.isShownAsTyped { return .asTyped }
        let request = EngineRequest(
            operation: origin?.operation ?? .simplify, expression: structure, arguments: origin?.arguments ?? [])
        if case .answered(_, let asked) = state, asked == request { return state }
        if let saved, case .answered(_, let asked) = saved, asked == request { return saved }
        guard origin == nil, computing else { return .waiting(request) }
        do throws(ArithmeticRefusal) {
            return .answered(.number(try structure.exactValue()), for: request)
        } catch .needsEngine {
            return .waiting(request)
        } catch .divisionByZero {
            return .answered(.divisionByZero, for: request)
        } catch {
            return .answered(.tooLarge, for: request)
        }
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
