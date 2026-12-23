import EngineHost
import EngineInterface
import ExpressionCore
import SymPyEngine
import TestSupport
import Testing

/// The engine's contract (`EngineContract`), run against the real engine:
/// HostedEngine over the embedded CPython, in a simulator, inside the app,
/// whose bundle holds the standard library, SymPy, mpmath and the bridge.
/// The interpreter is the process's one, which the app's own engine, never
/// sent a request here, may have started already.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct EngineContractTests {
    static let engine = HostedEngine(interpreter, clock: ContinuousClock())
    /// The process's one interpreter, watched. `engine` alone sends to it,
    /// for every test here: a second engine's calls could come between a
    /// call of the first and the putting back of the state after it, and take
    /// its interrupts.
    static let interpreter = WatchedInterpreter(SymPy.interpreter)

    /// A request that runs for minutes and looks for an interrupt all the
    /// while: the expansion of a sum of six names to the 40th power.
    static let endless = EngineRequest(
        operation: .expand,
        expression: .operation(.pow, [sum, .whole(WholeNumber(digits: "40")!)]),
        arguments: [])
    static let sum = Structure.operation(.add, ["a", "b", "c", "d", "e", "f"].map { .name(Name($0)!) })

    static let engines = [EngineUnderTest("SymPy in the embedded CPython", make: { engine }, endless: endless)]

    @Test(arguments: engines)
    func everyExampleGivesItsResult(engine: EngineUnderTest) async throws {
        try await EngineContract.everyExampleGivesItsResult(engine)
    }

    @Test(arguments: engines)
    func heightsAreOneForEachPointInOrderAndNoneWhereThereIsNoValue(engine: EngineUnderTest) async throws {
        try await EngineContract.heightsAreOneForEachPointInOrder(engine)
    }

    @Test(arguments: engines)
    func pointsAreThoseOnTheCurve(engine: EngineUnderTest) async throws {
        try await EngineContract.pointsAreThoseOnTheCurve(engine)
    }

    @Test(arguments: engines)
    func aCancelledRequestThrowsCancelledAndTheEngineTakesTheNext(engine: EngineUnderTest) async throws {
        try await EngineContract.aCancelledRequestThrowsCancelled(engine)
    }

    @Test(arguments: engines)
    func cancellingTheTaskThatAwaitsAResultCancelsTheRequest(engine: EngineUnderTest) async throws {
        try await EngineContract.cancellingTheAwaitingTaskCancels(engine)
    }

    @Test(arguments: engines)
    func aNewerRequestForTheSameOwnerSupersedesTheOlder(engine: EngineUnderTest) async throws {
        try await EngineContract.aNewerRequestSupersedesTheOlder(engine)
    }

    @Test(arguments: engines)
    func aRequestForAnotherOwnerWaitsItsTurnAndIsNotSuperseded(engine: EngineUnderTest) async throws {
        try await EngineContract.anotherOwnersRequestWaitsItsTurn(engine)
    }

    @Test(arguments: engines)
    func aResultIsTheSameAtEveryAwaitAndACancelAfterItChangesNothing(engine: EngineUnderTest) async throws {
        try await EngineContract.aResultIsTheSameAtEveryAwait(engine)
    }

    @Test(arguments: engines)
    func aRequestPastTheBoundsIsRefusedWithASentenceAndTheEngineTakesTheNext(engine: EngineUnderTest) async throws {
        try await EngineContract.aRequestPastTheBoundsIsRefused(engine)
    }

    @Test(arguments: engines)
    func aRequestPastTheBoundsStillSupersedesItsOwnersEarlierRequest(engine: EngineUnderTest) async throws {
        try await EngineContract.aRequestPastTheBoundsStillSupersedes(engine)
    }
}
