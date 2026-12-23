/// What is said in place of a result: one of a fixed table of sentences,
/// written here. An engine names a sentence by its key, the raw value, and
/// never supplies text of its own, so no engine's message or trace can reach
/// the screen. A key this table does not have is read as
/// `couldNotDoThis`, never as the key's text.
///
/// The bridge to the engine maps each error it can name to one of these
/// keys, and a sentence it needs is added here. `SentenceTests` holds every
/// sentence of the table to a sentence's shape: at most `maximumLength`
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

    /// The most characters in a sentence: about two lines on the narrowest
    /// screen.
    public static let maximumLength = 160

    /// The sentence, as it is shown.
    public var text: String {
        switch self {
        case .couldNotDoThis: "The engine could not do this."
        case .tooLarge: "This is too large for the engine to work out."
        case .argumentsDoNotFit: "The operation was not given what it needs."
        case .engineDidNotLoad: "The engine could not be loaded."
        case .engineBusy: "The engine is still stopping a calculation. Try again shortly."
        case .noSolution: "There is no solution."
        case .noRealSolution: "There is no real solution."
        case .everyNumber: "Every number is a solution."
        case .cannotSolve: "The engine cannot solve this equation."
        case .noAntiderivative: "The engine cannot find an antiderivative of this."
        case .checkFailed: "The answer could not be confirmed, so it is not shown."
        case .notDefined: "This is not defined."
        case .notFinite: "This has no finite value."
        case .limitDoesNotExist: "The limit does not exist."
        case .doesNotConverge: "This does not converge."
        case .noInverse: "This matrix has no inverse."
        case .notRational: "Partial fractions apply only to a quotient of two polynomials."
        case .noSeries: "The engine cannot give a series of this about 0."
        case .notSquare: "This needs a square matrix."
        case .shapesDoNotFit: "These matrices are not the right sizes for this."
        case .cannotBeSampled: "The engine cannot draw a curve of this."
        case .cannotBeMarked: "The engine cannot mark points on this curve."
        }
    }

    /// The sentence `key` names, or `couldNotDoThis` for a key the table
    /// does not have.
    public init(key: String) {
        self = Sentence(rawValue: key) ?? .couldNotDoThis
    }
}
