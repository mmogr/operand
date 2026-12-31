/// The one symbolic engine (ADR 0002). Nothing above `EngineInterface`
/// knows which engine it is: each request reaches it through
/// `EngineQueue`, which gives it one request at a time and handles
/// superseding.
///
/// `EngineQueue` calls `calculate`, `forms`, `heights` or `points` with one
/// request at a time, and never with a request past the encoded form's bounds or
/// without an argument for each of its operation's parameters. An engine
/// keeps to this contract, which `EngineContractTests` holds it to:
///
/// - A request made while the engine is loading waits until it has loaded.
///   One made when loading has failed, or waiting when it fails, throws
///   `.failed` with the state's sentence.
/// - When the task that called one of them is cancelled, the engine stops
///   the request and throws `.cancelled`.
/// - It throws `.failed` with a sentence of the table when it has no
///   result, and never
///   `.superseded`, which is `EngineQueue`'s.
/// - A result of solve, integrate or eigenvalues is checked, and says how; one that is
///   not is refused by `EngineQueue` with `.checkFailed`, as one that
///   failed its check is. The first form of a result
///   of approximate is approximate, unless the value is rational, when it is
///   the value itself, exact. That of simplify is, where the line is of
///   numbers and holds a definite integral that has no exact form, at 15
///   significant digits or more and checked at points. That of any other
///   operation's result is exact but for roots that solve has only as
///   decimals. The result has no other form: those come from `forms`,
///   when asked for. The app rounds a value that is not rational to the
///   digits it shows (`DecimalForm`).
/// - `heights` gives one height for each point of the request, in order:
///   finite, or `nil` where the expression has no real value. They are
///   doubles, to draw with, and never a result.
/// - `points` gives only points it proves are on the curve, and looks in at
///   least one of the places asked for, if there are any (`FoundPoints`).
///   Their coordinates are results.
/// - `forms` gives a result whose first form is the request's expression as
///   the engine writes it, or, of solutions, as it was sent, then its other
///   forms (`FormsRequest`).
public protocol Engine: Sendable {
    var state: EngineState { get async }

    /// The state now, then at each change, so a line can say the engine is
    /// loading until it has loaded.
    func states() async -> AsyncStream<EngineState>

    func calculate(_ request: EngineRequest) async throws(EngineError) -> EngineResult

    func forms(_ request: FormsRequest) async throws(EngineError) -> EngineResult

    func heights(_ request: HeightsRequest) async throws(EngineError) -> [Double?]

    func points(_ request: PointsRequest) async throws(EngineError) -> FoundPoints
}

/// Whether the engine can take a request yet. It loads in the background
/// once the interface is on screen.
public enum EngineState: Hashable, Sendable {
    case loading
    case ready
    /// It takes no request, and the sentence says why: it could not load,
    /// its state could not be put back, or, until the call ends, it is
    /// still stopping a cancelled call that has not stopped.
    case failed(Sentence)
}

/// Why a request has no result.
public enum EngineError: Error, Hashable, Sendable {
    /// The engine has no result, and says why.
    case failed(Sentence)
    /// The request was cancelled before it had a result, by
    /// `Calculation.cancel()` or by cancelling a task that awaited it.
    case cancelled
    /// A newer request for the same owner was made before this one had a
    /// result.
    case superseded
}
