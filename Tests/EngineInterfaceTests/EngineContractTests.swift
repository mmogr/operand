import TestSupport
import Testing

/// The engine's contract (`EngineContract`), run against the scripted
/// engine. EngineHostTests runs the same checks against the engine host.
@Suite(.timeLimit(.minutes(1)))
struct EngineContractTests {
    static let engines = [EngineUnderTest.scripted]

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
