import EngineInterface
import ExpressionCore
import Operations
import TestSupport
import Testing

/// An engine the contract is run against: one that is made ready to answer
/// the operation table's examples, and a request it works on until it is
/// cancelled.
struct EngineUnderTest: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let make: @Sendable () -> any Engine
    let endless: EngineRequest

    static let all = [scripted]

    private static let scripted = EngineUnderTest(
        testDescription: "the scripted engine", make: { ScriptedEngine.answeringExamples(endless: endless) },
        endless: endless)

    private static let endless = EngineRequest(operation: .simplify, expression: .name(Name("endless")!), arguments: [])
}

/// The engine's contract, as `Engine` and `EngineQueue` state it, held by
/// what any engine can be asked: the operation table's examples, and a
/// request that runs until it is cancelled. The scripted engine stands in
/// for the real one, and `EngineQueueTests` holds the order of events that
/// only a script can stage.
@Suite(.timeLimit(.minutes(1)))
struct EngineContractTests {
    private let one = RequestOwner(1)
    private let two = RequestOwner(2)
    private let tooLarge = Sentence.tooLarge

    private static var examples: [(OperationID, Operation.Example)] {
        OperationTable.operations.flatMap { operation in operation.examples.map { (operation.id, $0) } }
    }

    private static func request(_ id: OperationID, _ example: Operation.Example) -> EngineRequest {
        EngineRequest(operation: id, expression: example.input, arguments: example.arguments)
    }

    @Test(arguments: EngineUnderTest.all)
    func everyExampleGivesItsResult(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        for (id, example) in Self.examples {
            let request = Self.request(id, example)
            let result = try await queue.submit(request, for: one).result
            #expect(result.forms.first?.expression == example.result, "\(id)")
            // A decimal is asked for; a solution and an antiderivative are
            // checked before they are given.
            #expect(result.forms.first?.isApproximate == (request.operation == .approximate), "\(id)")
            if [.solve, .integrate].contains(request.operation) { #expect(result.checked, "\(id)") }
        }
        #expect(await queue.state == .ready)
    }

    @Test(arguments: EngineUnderTest.all)
    func aCancelledRequestThrowsCancelledAndTheEngineTakesTheNext(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let (id, example) = try #require(Self.examples.first)
        let endless = await queue.submit(engine.endless, for: one)
        let after = await queue.submit(Self.request(id, example), for: two)
        endless.cancel()
        await #expect(throws: EngineError.cancelled) { try await endless.result }
        #expect(try await after.result.forms.first?.expression == example.result)
    }

    @Test(arguments: EngineUnderTest.all)
    func cancellingTheTaskThatAwaitsAResultCancelsTheRequest(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let endless = await queue.submit(engine.endless, for: one)
        let waiter = Task { try await endless.result }
        waiter.cancel()
        await #expect(throws: EngineError.cancelled) { try await waiter.value }
        await #expect(throws: EngineError.cancelled) { try await endless.result }
    }

    @Test(arguments: EngineUnderTest.all)
    func aNewerRequestForTheSameOwnerSupersedesTheOlder(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let (id, example) = try #require(Self.examples.last)
        let older = await queue.submit(engine.endless, for: one)
        let newer = await queue.submit(Self.request(id, example), for: one)
        await #expect(throws: EngineError.superseded) { try await older.result }
        #expect(try await newer.result.forms.first?.expression == example.result)
    }

    @Test(arguments: EngineUnderTest.all)
    func aRequestForAnotherOwnerWaitsItsTurnAndIsNotSuperseded(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let (id, example) = try #require(Self.examples.first)
        let first = await queue.submit(Self.request(id, example), for: one)
        let endless = await queue.submit(engine.endless, for: two)
        #expect(try await first.result.forms.first?.expression == example.result)
        endless.cancel()
        await #expect(throws: EngineError.cancelled) { try await endless.result }
    }

    @Test(arguments: EngineUnderTest.all)
    func aResultIsTheSameAtEveryAwaitAndACancelAfterItChangesNothing(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        let (id, example) = try #require(Self.examples.first)
        let calculation = await queue.submit(Self.request(id, example), for: one)
        let result = try await calculation.result
        calculation.cancel()
        #expect(try await calculation.result == result)
    }

    @Test(arguments: EngineUnderTest.all)
    func aRequestPastTheBoundsIsRefusedWithASentenceAndTheEngineTakesTheNext(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        var deep = Structure.name(Name("x")!)
        for _ in 0..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        let long = Structure.operation(
            .add, Array(repeating: .name(Name("x")!), count: Structure.maximumNodes))
        let wide = Structure.whole(WholeNumber(digits: String(repeating: "7", count: Structure.maximumEncodedBytes))!)
        for structure in [deep, long, wide] {
            let asExpression = EngineRequest(operation: .simplify, expression: structure, arguments: [])
            let asArgument = EngineRequest(
                operation: .differentiate, expression: .name(Name("x")!), arguments: [structure])
            for request in [asExpression, asArgument] {
                await #expect(throws: EngineError.failed(tooLarge)) { try await queue.submit(request, for: one).result }
            }
        }
        let (id, example) = try #require(Self.examples.first)
        #expect(
            try await queue.submit(Self.request(id, example), for: one).result.forms.first?.expression == example.result
        )
    }

    @Test(arguments: EngineUnderTest.all)
    func aRequestPastTheBoundsStillSupersedesItsOwnersEarlierRequest(engine: EngineUnderTest) async throws {
        let queue = EngineQueue(engine.make())
        var deep = Structure.name(Name("x")!)
        for _ in 0..<Structure.maximumDepth { deep = .operation(.abs, [deep]) }
        let older = await queue.submit(engine.endless, for: one)
        let newer = await queue.submit(EngineRequest(operation: .simplify, expression: deep, arguments: []), for: one)
        await #expect(throws: EngineError.superseded) { try await older.result }
        await #expect(throws: EngineError.failed(tooLarge)) { try await newer.result }
    }
}
