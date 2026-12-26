import ExpressionCore
import Plotting
import TestSupport
import Testing

@testable import EngineInterface
@testable import Graph

/// The height a trace asks the engine for through the queue, as lines stop it
/// and as the engine takes too long.
@Suite(.timeLimit(.minutes(1)))
struct TraceReaderTests {
    private static let nameX = Name("x")!
    private static let line = RequestOwner(100)

    private static func whole(_ number: Int) -> Structure { .whole(WholeNumber(digits: String(number))!) }

    /// The height of x at 3, and what the engine is asked for its digits.
    private static func question() throws -> TraceReader.Question {
        let across = try #require(DecimalStep(atLeast: 1).nearest(to: 3))
        return .init(curve: 1, height: .init(.name(nameX), over: nameX), across: across, hair: 0.01)
    }

    private static let digits = EngineRequest(
        operation: .approximate, expression: whole(3), arguments: [whole(DecimalForm.significantDigits)])

    private static func edit(_ number: Int) -> EngineRequest {
        EngineRequest(operation: .simplify, expression: whole(number), arguments: [])
    }

    /// An engine that holds the digits until it is told, and answers lines.
    private static func engine() -> ScriptedEngine {
        let answer = EngineResult(.init(whole(3)), check: .unchecked)
        var script: [EngineRequest: ScriptedEngine.Reply] = [digits: .held(.result(answer))]
        for number in 1...6 { script[edit(number)] = .result(answer) }
        return ScriptedEngine(script: script, curve: { $0 })
    }

    private static func tries(_ engine: ScriptedEngine) async -> Int {
        await engine.events.count { $0 == .began(digits) }
    }

    /// More lines stop it than the queue asks it again after.
    @Test func aTraceGivenUpBecauseLinesKeepStoppingItIsAskedAgain() async throws {
        let (engine, clock) = (Self.engine(), TestClock())
        let queue = EngineQueue(engine)
        let question = try Self.question()
        async let height = question.answer(from: queue, on: clock)
        for number in 1...6 {
            while await Self.tries(engine) < number {
                try Task.checkCancellation()
                await clock.endSleeps(of: EngineQueue.pause)
                await Task.yield()
            }
            _ = try await queue.submit(Self.edit(number), for: Self.line).result
        }
        #expect(await engine.events.count { $0 == .stopped(Self.digits) } == 6)
        await engine.release(Self.digits)
        while await Self.tries(engine) < 7 {
            try Task.checkCancellation()
            await clock.endSleeps(of: EngineQueue.pause)
            await Task.yield()
        }
        #expect(try await height == GatedTracer.value("3"))
    }

    @Test func aTraceThatTakesTheEngineTooLongIsNotKnown() async throws {
        let (engine, clock) = (Self.engine(), TestClock())
        let question = try Self.question()
        async let height = question.answer(from: EngineQueue(engine), on: clock)
        await engine.wait(for: .began(Self.digits))
        await clock.waitUntilSleeping(1)
        await clock.move(by: TraceReader.Question.limit)
        #expect(try await height == .notKnown)
        #expect(await Self.tries(engine) == 1)
    }

    @Test func aCancelEndsATraceThatWaitsToBeAskedAgain() async throws {
        let (engine, clock) = (Self.engine(), TestClock())
        let queue = EngineQueue(engine)
        let question = try Self.question()
        let asked = Task { try await question.answer(from: queue, on: clock) }
        await engine.wait(for: .began(Self.digits))
        _ = try await queue.submit(Self.edit(1), for: Self.line).result
        asked.cancel()
        await #expect(throws: EngineError.cancelled) { try await asked.value }
        #expect(await Self.tries(engine) == 1)
    }
}
