import ExpressionCore

/// What is said in place of a result: one of a fixed table of sentences,
/// worded in `Said`. An engine names a sentence by its key, the raw value, and
/// never supplies text of its own, so no engine's message or trace can reach
/// the screen. A key this table does not have is read as
/// `couldNotDoThis`, never as the key's text.
///
/// The bridge to the engine maps each error it can name to one of these
/// keys, and a sentence it needs is added here. `SentenceTests` holds every
/// sentence of the table to a sentence's shape: at most `Said.maximumLength`
/// characters on one line, a capital letter first and a full stop last, no
/// control, format or separator character but the space, and no `"` or
/// `\`.
public enum Sentence: String, Hashable, Sendable, CaseIterable {
    case couldNotDoThis = "could-not-do-this"
    case tooLarge = "too-large"
    case argumentsDoNotFit = "arguments-do-not-fit"
    case engineDidNotLoad = "engine-did-not-load"
    case engineBusy = "engine-busy"
    case noSolution = "no-solution"
    case noRealSolution = "no-real-solution"
    case everyNumber = "every-number"
    case cannotSolve = "cannot-solve"
    case noEndOfSolutions = "no-end-of-solutions"
    case noAntiderivative = "no-antiderivative"
    case checkFailed = "check-failed"
    case notDefined = "not-defined"
    case notFinite = "not-finite"
    case limitDoesNotExist = "limit-does-not-exist"
    case doesNotConverge = "does-not-converge"
    case noInverse = "no-inverse"
    case notRational = "not-rational"
    case noSeries = "no-series"
    case notSquare = "not-square"
    case shapesDoNotFit = "shapes-do-not-fit"
    case cannotBeSampled = "cannot-be-sampled"
    case cannotBeMarked = "cannot-be-marked"

    /// The sentence, as it is shown.
    public var text: String {
        switch self {
        case .couldNotDoThis: Said.notWorkedOut
        case .tooLarge: Said.tooLarge
        case .argumentsDoNotFit: Said.doesNotFit
        case .engineDidNotLoad: Said.engineDidNotLoad
        case .engineBusy: Said.engineBusy
        case .noSolution: Said.noSolution
        case .noRealSolution: Said.noRealSolution
        case .everyNumber: Said.everyNumber
        case .cannotSolve: Said.cannotSolve
        case .noEndOfSolutions: Said.noEndOfSolutions
        case .noAntiderivative: Said.noAntiderivative
        case .checkFailed: Said.checkFailed
        case .notDefined: Said.notDefined
        case .notFinite: Said.notFinite
        case .limitDoesNotExist: Said.noLimit
        case .doesNotConverge: Said.doesNotConverge
        case .noInverse: Said.noInverse
        case .notRational: Said.notRational
        case .noSeries: Said.noSeries
        case .notSquare: Said.notSquare
        case .shapesDoNotFit: Said.shapesDoNotFit
        case .cannotBeSampled: Said.noCurve
        case .cannotBeMarked: Said.noMarks
        }
    }

    /// The sentence `key` names, or `couldNotDoThis` for a key the table
    /// does not have.
    public init(key: String) {
        self = Sentence(rawValue: key) ?? .couldNotDoThis
    }
}
