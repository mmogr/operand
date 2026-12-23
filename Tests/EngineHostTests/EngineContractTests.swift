import EngineHost
import TestSupport
import Testing

/// The engine's contract (`EngineContract`), run against the hosted engine
/// over a scripted interpreter that replies with fixtures/expressions.json's
/// replies, so each request and reply crosses in its encoded form.
@Suite(.timeLimit(.minutes(1)))
struct EngineContractTests {
    static let engines = [hosted]

    static let hosted = EngineUnderTest(
        "the hosted engine over a scripted interpreter",
        make: { HostedEngine(ScriptedInterpreter.answeringExamples(), clock: YieldingClock()) },
        endless: EngineUnderTest.endlessRequest)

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
