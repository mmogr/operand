import EngineInterface
import ExpressionCore

/// What a line shows as its result, or in place of one.
public enum LineState: Hashable, Sendable {
    /// The line holds nothing, so there is nothing to work out.
    case empty
    /// The line is to be worked out by the engine, which is asked
    /// `request`. It shows no value meanwhile.
    case waiting(EngineRequest)
    /// The line typed is an equation, a list, a tuple, a matrix, or one name
    /// or constant: it asks nothing, and is shown as it was typed.
    case asTyped
    /// The answer to `request`, which is the line as it is now.
    case answered(Answer, for: EngineRequest)
    /// The line cannot be worked out, and says why.
    case refused(LineError)

    /// What the line says in place of a result, or `nil` when it has a
    /// result, waits, is shown as typed, or is empty.
    public var sentence: String? {
        switch self {
        case .empty, .waiting, .asTyped, .answered(.number, _): nil
        case .answered(.divisionByZero, _): "This divides by zero."
        case .answered(.tooLarge, _): "This is too large to work out."
        case .refused(let error): error.sentence
        }
    }
}

/// An answer to what a line asks.
public enum Answer: Hashable, Sendable {
    /// The number the native arithmetic works the line out to.
    case number(Fraction)
    /// The native arithmetic refused the line as a division, or a negative
    /// power, of zero.
    case divisionByZero
    /// The native arithmetic refused the line as too large: a number past
    /// `Fraction.maximumDigits` digits, or a structure past its depth.
    case tooLarge
}

/// Why a line cannot be worked out, other than an answer's own refusal.
public enum LineError: Hashable, Sendable {
    /// The line does not read as maths, as `1 +` part way through being
    /// typed; the refusal says why and where.
    case unreadable(ReadingRefusal)

    /// What the line says.
    public var sentence: String {
        switch self {
        case .unreadable: "This line cannot be worked out as it is written."
        }
    }
}
