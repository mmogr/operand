import EngineInterface
import ExpressionCore

/// Working out each line's state from its expression, after every change.
///
/// A line asks one question, an `EngineRequest`: a line typed asks for its
/// structure simplified, unless it is an equation, a list, a tuple, a
/// matrix, or one name or constant, which asks nothing and is shown as
/// typed, and a line an operation made asks that operation,
/// with the arguments its badge gave. A line typed is worked out first by
/// the native arithmetic (ADR 0002), which answers at once unless the line
/// needs the engine; a line an operation made always asks the engine. The
/// structure goes to the engine as it was read, angles in degrees
/// included.
///
/// An answer is kept for as long as the line asks the same question, so a
/// change elsewhere works nothing out again.
extension Worksheet {
    /// The worksheet with every line's state worked out again.
    func worked() -> Worksheet {
        var worked = self
        for section in worked.sections.indices {
            for index in worked.sections[section].lines.indices {
                worked.sections[section].lines[index].state = worked.sections[section].lines[index].working()
            }
        }
        return worked
    }
}

extension Line {
    /// The line's state, worked out from its expression, keeping its
    /// answer if it asks the same question as when it was answered.
    func working() -> LineState {
        guard !expression.root.nodes.isEmpty else { return .empty }
        let structure: Structure
        do {
            structure = try expression.read()
        } catch {
            return .refused(.unreadable(error))
        }
        if origin == nil, structure.isShownAsTyped { return .asTyped }
        let request = EngineRequest(
            operation: origin?.operation ?? .simplify, expression: structure, arguments: origin?.arguments ?? [])
        if case .answered(_, let asked) = state, asked == request { return state }
        guard origin == nil else { return .waiting(request) }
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
