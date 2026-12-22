import EngineInterface
import ExpressionCore

/// What a line shows as its result, or in place of one.
public enum LineState: Hashable, Sendable {
    /// The line holds nothing, so there is nothing to work out.
    case empty
    /// The line waits for `request` to be worked out, by the native
    /// arithmetic or the engine (`Recalculation`). It shows no value
    /// meanwhile.
    case waiting(EngineRequest)
    /// The line typed is an equation, a list, a tuple, a matrix, or one name
    /// or constant: it asks nothing, and is shown as it was typed.
    case asTyped
    /// The line uses the name, whose definition above has no value yet. It
    /// shows no value meanwhile.
    case waitingForInput(Name)
    /// The answer to `request`, which is the line as it is now.
    case answered(Answer, for: EngineRequest)
    /// The line cannot be worked out, and says why.
    case refused(LineError)
    /// Working out `request` was cancelled while the line waited for it. It
    /// shows no value, and asks nothing again while it asks the same: an
    /// edit to it, or a change to a value it uses, asks again.
    case stopped(EngineRequest)

    /// The part of the line that does not read, which the line marks, or
    /// `nil` when it reads.
    public var unreadablePart: Selection? {
        if case .refused(.unreadable(let refusal)) = self { refusal.place } else { nil }
    }

    /// What the line says in place of a result, or `nil` when it has a
    /// result, waits, is shown as typed, or is empty. A result from the
    /// engine none of whose forms can be written (`forms`) says so.
    public var sentence: String? {
        switch self {
        case .empty, .waiting, .waitingForInput, .asTyped, .answered(.number, _): nil
        case .answered(.result, _): forms.isEmpty ? "The result cannot be written as maths." : nil
        case .answered(.failed(let sentence), _): sentence.text
        case .answered(.divisionByZero, _): "This divides by zero."
        case .answered(.tooLarge, _): "This is too large to work out."
        case .refused(let error): error.sentence
        case .stopped: "Cancelled before it was worked out."
        }
    }

    /// What the line says beside its result, as that a list of solutions
    /// holds the real ones only, or before it, as that every number but
    /// those listed is one; `nil` when it says nothing.
    public var remark: EngineResult.Remark? {
        guard case .answered(.result(let result), _) = self, !forms.isEmpty else { return nil }
        return result.remark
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
    /// The engine's result.
    case result(EngineResult)
    /// The engine had no result, and says why.
    case failed(Sentence)
}

/// Why a line cannot be worked out, other than an answer's own refusal.
public enum LineError: Error, Hashable, Sendable {
    /// The line does not read as maths, as `1 +` part way through being
    /// typed; the refusal says why, in its sentence, and where, the part
    /// of the line it is about (`LineState.unreadablePart`).
    case unreadable(ReadingRefusal)
    /// The line defines a name a line above it in the section defines.
    case definedTwice(Name)
    /// The line defines a name in terms of itself, directly or through the
    /// definitions it uses.
    case definesItself(Name)
    /// The line uses a name whose definition above has no value: the line
    /// was refused, or its answer is not one.
    case inputFailed(Name)
    /// A name a definition above gives a value is the variable of a
    /// derivative or an indefinite integral, or of the operation that made
    /// the line.
    case variableIsDefined(Name)
    /// The value of the first name holds the second, which a template the
    /// first is used in binds as its own variable.
    case captured(Name, variable: Name)
    /// The value of the first name holds the second, which is defined only
    /// below the first's definition, so it is a name in the value and has
    /// a value in the line.
    case definedBelow(Name, uses: Name)
    /// The line defines a function, which is not worked out yet.
    case functionDefinition
    /// What is to go in place of a name reads, but is an equation, a
    /// definition, a list, a tuple or a matrix.
    case notAnExpression
    /// With the names replaced by their values the line would be larger
    /// than a structure may be.
    case tooLarge

    /// What the line says.
    public var sentence: String {
        switch self {
        case .unreadable(let refusal): refusal.reason.sentence
        case .definedTwice(let name): "The name \(name.text) is defined already in this section."
        case .definesItself(let name): "The name \(name.text) is defined in terms of itself."
        case .inputFailed(let name): "The line that defines \(name.text) has no value."
        case .variableIsDefined(let name):
            "The name \(name.text) has a value in this section, so it cannot be a variable here."
        case .captured(let name, let variable):
            "The value of \(name.text) holds \(variable.text), which a template here takes as its own variable."
        case .definedBelow(let name, let later):
            "The value of \(name.text) holds \(later.text), which is defined only below \(name.text)."
        case .functionDefinition: "A function cannot be defined yet."
        case .notAnExpression: "Only an expression can go in place of a name."
        case .tooLarge: "This is too large to work out once its names are given their values."
        }
    }
}
