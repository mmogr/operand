import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// The order in which the queue gives requests to the engine, and what each
/// request's result is when it is cancelled or superseded at each point,
/// staged with the scripted engine's held replies.
@Suite(.timeLimit(.minutes(1)))
struct EngineQueueTests {
    private let one = RequestOwner(1)
    private let two = RequestOwner(2)
    private let three = RequestOwner(3)

    /// A request told apart from the others by `number`.
    static func request(_ number: Int) -> EngineRequest {
        EngineRequest(operation: .simplify, expression: .whole(WholeNumber(digits: String(number))!), arguments: [])
    }

    /// A result told apart from the others by `number`.
    static func result(_ number: Int) -> EngineResult {
        EngineResult(EngineResult.Form(.whole(WholeNumber(digits: String(number))!)), check: .unchecked)
    }

    @Test func requestsAreGivenToTheEngineOneAtATimeInTheOrderTheyWereSubmitted() async throws {
        let engine = ScriptedEngine(
            script: [1: 1, 2: 2, 3: 3].reduce(into: [:]) { script, pair in
                script[Self.request(pair.key)] = .held(.result(Self.result(pair.value)))
            })
        let queue = EngineQueue(engine)
        let first = await queue.submit(Self.request(1), for: one)
        let second = await queue.submit(Self.request(2), for: two)
        let third = await queue.submit(Self.request(3), for: three)
        for number in [3, 2, 1] { await engine.release(Self.request(number)) }
        #expect(try await third.result == Self.result(3))
        #expect(try await second.result == Self.result(2))
        #expect(try await first.result == Self.result(1))
        #expect(
            await engine.events == [1, 2, 3].flatMap { [.began(Self.request($0)), .ended(Self.request($0))] })
        #expect(await engine.mostAtOnce == 1)
    }

    @Test func aRequestCancelledBeforeItsTurnEndsAtOnceAndIsNeverGivenToTheEngine() async throws {
        let engine = ScriptedEngine(script: [Self.request(1): .held(.result(Self.result(1)))])
        let queue = EngineQueue(engine)
        let first = await queue.submit(Self.request(1), for: one)
        let second = await queue.submit(Self.request(2), for: two)
        second.cancel()
        await #expect(throws: EngineError.cancelled) { try await second.result }
        await engine.release(Self.request(1))
        #expect(try await first.result == Self.result(1))
        #expect(await engine.events == [.began(Self.request(1)), .ended(Self.request(1))])
    }

    @Test func aRequestSupersededBeforeItsTurnEndsAtOnceAndIsNeverGivenToTheEngine() async throws {
        let engine = ScriptedEngine(script: [
            Self.request(1): .held(.result(Self.result(1))), Self.request(3): .result(Self.result(3)),
        ])
        let queue = EngineQueue(engine)
        let first = await queue.submit(Self.request(1), for: one)
        let older = await queue.submit(Self.request(2), for: two)
        let newer = await queue.submit(Self.request(3), for: two)
        await #expect(throws: EngineError.superseded) { try await older.result }
        await engine.release(Self.request(1))
        #expect(try await first.result == Self.result(1))
        #expect(try await newer.result == Self.result(3))
        #expect(!(await engine.events.contains(.began(Self.request(2)))))
    }

    @Test func theEngineStopsASupersededRequestBeforeItIsGivenTheNext() async throws {
        let engine = ScriptedEngine(script: [
            Self.request(1): .held(.result(Self.result(1))), Self.request(2): .result(Self.result(2)),
        ])
        let queue = EngineQueue(engine)
        let older = await queue.submit(Self.request(1), for: one)
        await engine.wait(for: .began(Self.request(1)))
        let newer = await queue.submit(Self.request(2), for: one)
        await #expect(throws: EngineError.superseded) { try await older.result }
        #expect(try await newer.result == Self.result(2))
        #expect(
            await engine.events == [
                .began(Self.request(1)), .stopped(Self.request(1)), .began(Self.request(2)), .ended(Self.request(2)),
            ])
    }

    @Test func aResultTheEngineFinishesAfterACancelIsNotGivenAndTheNextWaitsForIt() async throws {
        let engine = ScriptedEngine(script: [
            Self.request(1): .heldPastCancel(.result(Self.result(1))), Self.request(2): .result(Self.result(2)),
        ])
        let queue = EngineQueue(engine)
        let first = await queue.submit(Self.request(1), for: one)
        await engine.wait(for: .began(Self.request(1)))
        first.cancel()
        let second = await queue.submit(Self.request(2), for: two)
        await engine.release(Self.request(1))
        await #expect(throws: EngineError.cancelled) { try await first.result }
        #expect(try await second.result == Self.result(2))
        #expect(
            await engine.events == [
                .began(Self.request(1)), .ended(Self.request(1)), .began(Self.request(2)), .ended(Self.request(2)),
            ])
        #expect(await engine.mostAtOnce == 1)
    }

    @Test func aFailureIsTheEnginesSentence() async throws {
        let sentence = Sentence.noSolution
        let queue = EngineQueue(ScriptedEngine(script: [Self.request(1): .failure(sentence)]))
        await #expect(throws: EngineError.failed(sentence)) { try await queue.submit(Self.request(1), for: one).result }
    }

    @Test func aRequestWaitsForTheEngineToLoad() async throws {
        let engine = ScriptedEngine(state: .loading, script: [Self.request(1): .result(Self.result(1))])
        let queue = EngineQueue(engine)
        #expect(await queue.state == .loading)
        let first = await queue.submit(Self.request(1), for: one)
        await engine.load(.ready)
        #expect(try await first.result == Self.result(1))
        #expect(await queue.state == .ready)
    }

    @Test func aRequestMadeWhileLoadingOrAfterLoadingFailedThrowsTheSentence() async throws {
        let sentence = Sentence.engineDidNotLoad
        let engine = ScriptedEngine(state: .loading, script: [Self.request(1): .result(Self.result(1))])
        let queue = EngineQueue(engine)
        let waiting = await queue.submit(Self.request(1), for: one)
        await engine.load(.failed(sentence))
        await #expect(throws: EngineError.failed(sentence)) { try await waiting.result }
        await #expect(throws: EngineError.failed(sentence)) { try await queue.submit(Self.request(1), for: two).result }
        #expect(await engine.events.isEmpty)
    }

    @Test func aRequestCancelledWhileTheEngineLoadsEnds() async throws {
        let engine = ScriptedEngine(state: .loading, script: [Self.request(2): .result(Self.result(2))])
        let queue = EngineQueue(engine)
        let first = await queue.submit(Self.request(1), for: one)
        let second = await queue.submit(Self.request(2), for: two)
        first.cancel()
        await #expect(throws: EngineError.cancelled) { try await first.result }
        await engine.load(.ready)
        #expect(try await second.result == Self.result(2))
        #expect(await engine.events == [.began(Self.request(2)), .ended(Self.request(2))])
    }

    @Test func aRequestPastTheBoundsNeverReachesTheEngine() async throws {
        var deep = Structure.name(Name("x")!)
        for _ in 0..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        let engine = ScriptedEngine()
        let request = EngineRequest(operation: .simplify, expression: deep, arguments: [])
        await #expect(throws: EngineError.self) { try await EngineQueue(engine).submit(request, for: one).result }
        #expect(await engine.events.isEmpty)
    }

    @Test func aRequestWithoutAnArgumentForEachParameterNeverReachesTheEngine() async throws {
        let engine = ScriptedEngine()
        let queue = EngineQueue(engine)
        let name = Structure.name(Name("x")!)
        let wrong = [
            EngineRequest(operation: .solve, expression: name, arguments: []),
            EngineRequest(operation: .differentiate, expression: name, arguments: [name, name]),
            EngineRequest(operation: .simplify, expression: name, arguments: [name]),
            EngineRequest(operation: .partialFractions, expression: name, arguments: []),
            EngineRequest(operation: .substitute, expression: name, arguments: [name]),
            EngineRequest(operation: .substitute, expression: name, arguments: [name, name, name]),
            EngineRequest(operation: .series, expression: name, arguments: [name]),
            EngineRequest(operation: .limit, expression: name, arguments: [name]),
            EngineRequest(operation: .determinant, expression: name, arguments: [name]),
        ]
        for request in wrong {
            await #expect(throws: EngineError.failed(.argumentsDoNotFit)) {
                try await queue.submit(request, for: one).result
            }
        }
        #expect(await engine.events.isEmpty)
    }

    @Test func aStructureAtTheBoundsIsGivenToTheEngine() async throws {
        var deep = Structure.name(Name("x")!)
        for _ in 1..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        let long = Structure.operation(.add, Array(repeating: .name(Name("x")!), count: Structure.maximumNodes - 1))
        let engine = ScriptedEngine()
        let queue = EngineQueue(engine)
        for structure in [deep, long] {
            let request = EngineRequest(operation: .simplify, expression: structure, arguments: [])
            await #expect(throws: EngineError.failed(ScriptedEngine.unscripted)) {
                try await queue.submit(request, for: one).result
            }
            #expect(await engine.events.last == .ended(request))
        }
    }
}
