import ExpressionCore
import TestSupport
import Testing

@testable import EngineInterface

/// A request for points that may take long: it is stopped for any other but
/// points, asked again, and given up.
@Suite(.timeLimit(.minutes(1)))
struct EngineQueueSlowPointsTests {
    private typealias Script = PointsScript

    /// A line, the other forms of a result, and a curve's heights each stop
    /// it; it is asked again after, and points do not stop it.
    @Test func slowPointsAreStoppedForAnythingButPointsAndAskedAgain() async throws {
        for stop in 0..<3 {
            let engine = Script.engine()
            let queue = EngineQueue(engine)
            let clock = TestClock()
            async let slow = Script.slowPoints(in: queue, on: clock)
            try await Script.begins(1, engine)
            async let points = queue.points(Script.points, in: queue.window(for: RequestOwner(10)))
            try await Script.waits(.points, in: queue)
            #expect(!(await engine.events.contains(.stoppedPoints(Script.slow))))
            switch stop {
            case 0: #expect(try await queue.submit(Script.request(1), for: Script.line).result == Script.result(1))
            case 1:
                let forms = await queue.submit(FormsRequest(.name(Script.nameX)), for: Script.line)
                #expect(try await forms.result == Script.result(1))
            default: #expect(try await queue.heights(Script.heights, in: queue.window(for: RequestOwner(11))) == [1])
            }
            #expect(await engine.events.prefix(2) == [.beganPoints(Script.slow), .stoppedPoints(Script.slow)])
            #expect(try await points == Script.found)
            await engine.release(Script.slow)
            await clock.waitUntilBegun(2)
            #expect(await Script.tries(engine) == 1)
            await clock.move(by: EngineQueue.pause)
            #expect(try await slow == .found(Script.found))
            #expect(await engine.events.suffix(2) == [.beganPoints(Script.slow), .endedPoints(Script.slow)])
        }
    }

    @Test func aRequestThatIsRefusedOrOneForAnotherCurvesSlowPointsStopsNothing() async throws {
        let engine = Script.engine()
        let queue = EngineQueue(engine)
        async let slow = Script.slowPoints(in: queue)
        try await Script.begins(1, engine)
        let refused = EngineRequest(operation: .solve, expression: .name(Script.nameX), arguments: [])
        let line = await queue.submit(refused, for: Script.line)
        await #expect(throws: EngineError.failed(.argumentsDoNotFit)) { try await line.result }
        async let other = Script.slowPoints(in: queue, of: RequestOwner(10))
        try await Script.waits(.slowPoints, in: queue)
        await engine.release(Script.slow)
        #expect(try await slow == .found(Script.found))
        #expect(try await other == .found(Script.found))
        #expect(!(await engine.events.contains(.stoppedPoints(Script.slow))))
    }

    @Test func slowPointsStoppedThreeTimesAreGivenUpAndNotAskedAgain() async throws {
        let engine = Script.engine()
        let queue = EngineQueue(engine)
        let clock = TestClock()
        async let slow = Script.slowPoints(in: queue, on: clock)
        for number in 1...3 {
            try await Script.begins(number, engine)
            #expect(try await queue.submit(Script.request(number), for: Script.line).result == Script.result(number))
            // A limit and a pause are begun on by turns.
            if number < 3 { await clock.waitUntilBegun(2 * number) }
            await clock.move(by: EngineQueue.pause)
        }
        #expect(try await slow == .interrupted)
        #expect(try await queue.submit(Script.request(4), for: Script.line).result == Script.result(4))
        #expect(await Script.tries(engine) == 3)
        #expect(await queue.lines.values.allSatisfy(\.isEmpty))
    }

    /// The time it waits for a line is no part of the time it may take.
    @Test func slowPointsThatTakeTooLongAreStoppedAndGivenUp() async throws {
        let engine = Script.engine(held: 1...1)
        let queue = EngineQueue(engine)
        let clock = TestClock()
        let line = await queue.submit(Script.request(1), for: Script.line)
        await engine.wait(for: .began(Script.request(1)))
        async let slow = Script.slowPoints(in: queue, on: clock)
        try await Script.waits(.slowPoints, in: queue)
        await clock.move(by: .seconds(60))
        await engine.release(Script.request(1))
        #expect(try await line.result == Script.result(1))
        await clock.waitUntilSleeping(1)
        await clock.move(by: Script.limit - .nanoseconds(1))
        try await Script.begins(1, engine)
        #expect(!(await engine.events.contains(.stoppedPoints(Script.slow))))
        await clock.move(by: .nanoseconds(1))
        #expect(try await slow == .outOfTime)
        #expect(await engine.events.suffix(2) == [.beganPoints(Script.slow), .stoppedPoints(Script.slow)])
        #expect(try await queue.submit(Script.request(2), for: Script.line).result == Script.result(2))
    }

    @Test func aCancelStopsSlowPointsAndTheEngineTakesTheNext() async throws {
        let engine = Script.engine()
        let queue = EngineQueue(engine)
        let slow = Task { try await Script.slowPoints(in: queue) }
        try await Script.begins(1, engine)
        slow.cancel()
        await #expect(throws: EngineError.cancelled) { try await slow.value }
        #expect(await engine.events == [.beganPoints(Script.slow), .stoppedPoints(Script.slow)])
        #expect(try await queue.points(Script.points, in: queue.window(for: Script.curve)) == Script.found)
    }
}
