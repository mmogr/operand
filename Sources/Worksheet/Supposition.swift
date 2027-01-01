import EngineInterface
import ExpressionCore

/// What the lines that wait for an answer are taken to come to, to find what
/// defining names as 1 would do before any of it is worked out. It is only to
/// judge by, and never shown.
///
/// A line that has an answer is taken to come to that answer with 1 in place
/// of those names. One with none yet is taken to come to what it asks: its
/// answer uses no name that does not, though it may use fewer.
struct Supposition {
    /// The lines as they are, with the answers they have.
    let before: Section
    /// The names given the value 1.
    let names: [Name]

    /// The state of `line`, which waits for an answer to `request`.
    func state(of line: Line, waitingFor request: EngineRequest) -> LineState {
        guard case .answered(let answer, _)? = before.lines.first(where: { $0.id == line.id })?.state else {
            guard line.origin == nil else { return .waiting(request) }
            return .answered(.result(EngineResult(.init(request.expression), check: .symbolic)), for: request)
        }
        guard case .result(let result) = answer, let first = result.forms.first else {
            return .answered(answer, for: request)
        }
        let one = Substitution.Value(PlainNumber.one.structure)
        var substitution = Substitution(
            values: Dictionary(uniqueKeysWithValues: names.map { ($0, one) }), functions: [:], defined: Set(names))
        do throws(LineError) {
            let form = EngineResult.Form(try substitution.apply(to: first.expression))
            return .answered(
                .result(EngineResult(form, check: result.check, onlyWhere: result.onlyWhere)), for: request)
        } catch {
            return .refused(error)
        }
    }
}
