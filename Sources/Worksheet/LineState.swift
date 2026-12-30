import EngineInterface
import ExpressionCore

/// What a line shows as its result, or in place of one.
public enum LineState: Hashable, Sendable {
    /// The line holds nothing, so there is nothing to work out.
    case empty
    /// The line waits for `request` to be worked out, by the native
    /// arithmetic or the engine (`Recalculation`). It has no value
    /// meanwhile (`HeldAnswers` is what it may show).
    case waiting(EngineRequest)
    /// The line typed is an equation, an inequality, a list, a tuple, a matrix, or one name
    /// or constant, or defines a function: it asks nothing, and is shown as
    /// it was typed.
    case asTyped
    /// The line uses the name, whose definition above has no value yet. It
    /// has no value meanwhile.
    case waitingForInput(Name)
    /// The answer to `request`, which is the line as it is now.
    case answered(Answer, for: EngineRequest)
    /// The line cannot be worked out, and says why.
    case refused(LineError)
    /// Working out `request` was cancelled while the line waited for it. It
    /// shows no value, and asks nothing again while it asks the same: an
    /// edit to it, or a change to a value it uses, asks again.
    case stopped(EngineRequest)

    /// Whether it waits to be worked out, or for a name that does.
    public var isWaiting: Bool {
        switch self {
        case .waiting, .waitingForInput: true
        default: false
        }
    }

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
    /// those listed is one; none when it says nothing.
    public var remark: EngineResult.Remark {
        guard case .answered(.result(let result), _) = self, !forms.isEmpty else { return [] }
        return result.remark
    }

    /// Where the line says its result holds, or `nil` when it says nothing of it.
    public var condition: ConditionForm? {
        guard case .answered(.result(let result), _) = self, !forms.isEmpty else { return nil }
        return result.onlyWhere.map(ConditionForm.init)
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
    /// The line defines a name a line above it in the section defines. As
    /// `f(x) := 7` it is drawn `f(x) = 7`, as the equation is that `=` would make
    /// it there.
    case definedTwice(Name, isDrawnAsEquation: Bool)
    /// The line defines a name in terms of itself, directly or through the
    /// definitions it uses.
    case definesItself(Name)
    /// The line uses a name whose definition above has no value: the line
    /// was refused, or its answer is not one.
    case inputFailed(Name)
    /// The line uses a name whose definition above is a point of the graph
    /// with a rounded coordinate, or has an approximate answer, which would
    /// read as exact here.
    case holdsRounded(Name)
    /// The line uses a name whose definition above does not read, or, as a
    /// function or before brackets, one whose definition is refused.
    case definitionRefused(Name)
    /// A name a definition above defines, as a value or a function, is the
    /// variable of a derivative or an indefinite integral, or of the operation that made
    /// the line.
    case variableIsDefined(Name)
    /// What the first name is defined as holds the second, which a template
    /// the first is used in binds as its own variable.
    case captured(Name, variable: Name)
    /// What the first name is defined as holds the second, which is a
    /// parameter of the function the line defines.
    case capturedByParameter(Name, parameter: Name)
    /// What the line gives the function for its parameter holds a name that
    /// the function's definition has as a template's variable, where it uses
    /// the parameter.
    case argumentCaptured(parameter: Name, function: Name, variable: Name)
    /// What the first name is defined as holds the second, which is defined
    /// only below the first's definition, so it is a name in the first and
    /// has a meaning of its own in the line.
    case definedBelow(Name, uses: Name)
    /// The line defines a function the engine has, as `sin`, which keeps
    /// its own meaning.
    case functionIsBuiltIn(Name)
    /// The line applies a function that is not one of the engine's, and no
    /// line above it defines, as a line an operation made does once the
    /// definition is deleted.
    case functionNotDefined(Name)
    /// The line starts as `f(x) = 4` or `f(x) < 4`, and no line of its section
    /// defines the function. Its `=` was settled while another did, so it is an
    /// equation until the sign is typed again (`DefiningSign.swift`).
    case notDefinedAbove(Name, isEquation: Bool)
    /// The line starts as `f(x) = 4` or `f(x) < 4`, and a line below it defines
    /// the function.
    case definedOnALineBelow(Name)
    /// The line gives a value to the first name, a parameter of the function
    /// named second, whose definition has a derivative or an indefinite
    /// integral by it. Its own name changes nothing, and is not refused.
    case parameterIsVariable(Name, function: Name)
    /// The line an operation made says an inequality, which none takes.
    case takesNoInequality
    /// The line an operation made says a system, which none takes yet.
    case takesNoSystem
    /// What is to go in place of a name reads, but is an equation, an
    /// inequality, a definition, a list, a tuple, a system or a matrix.
    case notAnExpression
    /// With the names replaced by their values the line would be larger
    /// than a structure may be.
    case tooLarge

    /// What the line says.
    public var sentence: String {
        switch self {
        case .unreadable(let refusal): refusal.reason.sentence
        case .definedTwice(let name, let isDrawnAsEquation):
            "The name \(name.text) is defined already in this section."
                + (isDrawnAsEquation ? " To make this an equation, delete the = and type it again." : "")
        case .definesItself(let name): "The name \(name.text) is defined in terms of itself."
        case .inputFailed(let name): "The line that defines \(name.text) has no value."
        case .holdsRounded(let name):
            "The name \(name.text) has a rounded number in it, so it cannot be used here."
        case .definitionRefused(let name):
            "The line above that defines \(name.text) is refused, so \(name.text) cannot be used here."
        case .variableIsDefined(let name):
            "The name \(name.text) is defined in this section, so it cannot be a variable here."
        case .captured(let name, let variable):
            "The name \(name.text) depends on \(variable.text), which a template here takes as its own variable."
        case .capturedByParameter(let name, let parameter):
            "The name \(name.text) depends on \(parameter.text), which is a parameter here."
        case .argumentCaptured(let parameter, let function, let variable):
            "What \(function.text) is given for \(parameter.text) holds \(variable.text), "
                + "which the definition of \(function.text) has as a variable of its own."
        case .definedBelow(let name, let later):
            "The name \(name.text) depends on \(later.text), which is defined only below \(name.text)."
        case .functionIsBuiltIn(let name): "The name \(name.text) is a function already, so it cannot be defined."
        case .functionNotDefined(let name): "No line above this one in its section defines the function \(name.text)."
        case .notDefinedAbove(let name, let isEquation):
            "No line above defines \(name.text)."
                + (isEquation ? " To define it here, delete the = and type it again." : "")
        case .definedOnALineBelow(let name): "\(name.text) is defined on a line below this one."
        case .parameterIsVariable(let parameter, let function):
            "The definition of \(function.text) has a derivative or an indefinite integral by \(parameter.text), "
                + "so nothing else can go in place of \(parameter.text)."
        case .takesNoInequality: "This operation takes no inequality."
        case .takesNoSystem: "This operation takes no system."
        case .notAnExpression: "Only an expression can go in place of a name."
        case .tooLarge: "This is too large to work out once its names are given their values."
        }
    }
}
