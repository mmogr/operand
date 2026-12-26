import ExpressionCore
import TestSupport
import Testing

@testable import EngineInterface

/// A request for points that may take long, before the engine begins on it:
/// while it loads, while the request waits, and while it waits to be asked
/// again.
@Suite(.timeLimit(.minutes(1)))
struct EngineQueueWaitingTests {
    private typealias Script = PointsScript

    private static func loading() -> ScriptedEngine {
        ScriptedEngine(
            state: .loading, script: [Script.request(1): .result(Script.result(1))], curve: { $0 },
            points: { _ in .found(Script.found) })
    }

    /// Gives a task that would go on wrongly turns to do so in.
    private static func pass() async { for _ in 0..<200 { await Task.yield() } }

    /// Waits until the slow points are asked for, from when a line stops them.
    private static func areAsked(in queue: EngineQueue) async throws {
        while await queue.yielding.givingWay.isEmpty {
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    /// The clock has nothing to end until the engine is ready.
    @Test func theTimeTheEngineLoadsIsNoPartOfTheLimit() async throws {
        let engine = Self.loading()
        let queue = EngineQueue(engine)
        let clock = TestClock()
        async let slow = Script.slowPoints(in: queue, on: clock)
        try await Self.areAsked(in: queue)
        await Self.pass()
        await clock.move(by: Script.limit * 2)
        await Self.pass()
        #expect(await clock.sleeping == 0)
        await engine.load(.ready)
        #expect(try await slow == .found(Script.found))
    }

    /// Lines asked for as the engine loads spend none of its three tries.
    @Test func aStopWhileTheEngineLoadsIsNoTry() async throws {
        let engine = Self.loading()
        let queue = EngineQueue(engine)
        let clock = TestClock()
        async let slow = Script.slowPoints(in: queue, on: clock)
        for _ in 0...EngineQueue.mostTries {
            try await Self.areAsked(in: queue)
            let line = await queue.submit(Script.request(1), for: Script.line)
            line.cancel()
            await #expect(throws: EngineError.cancelled) { try await line.result }
            await clock.waitUntilSleeping(1)
            await clock.move(by: EngineQueue.pause)
        }
        await engine.load(.ready)
        #expect(try await slow == .found(Script.found))
        #expect(await Script.tries(engine) == 1)
    }

    @Test func aCancelWhileTheEngineLoadsEndsIt() async throws {
        let engine = Self.loading()
        let queue = EngineQueue(engine)
        let slow = Task { try await Script.slowPoints(in: queue) }
        try await Self.areAsked(in: queue)
        slow.cancel()
        await #expect(throws: EngineError.cancelled) { try await slow.value }
        await engine.load(.ready)
        #expect(try await queue.submit(Script.request(1), for: Script.line).result == Script.result(1))
        #expect(await Script.tries(engine) == 0)
    }

    @Test func aCancelWhileItWaitsForALineEndsIt() async throws {
        let engine = Script.engine(held: 1...1)
        let queue = EngineQueue(engine)
        let line = await queue.submit(Script.request(1), for: Script.line)
        await engine.wait(for: .began(Script.request(1)))
        let slow = Task { try await Script.slowPoints(in: queue) }
        try await Script.waits(.slowPoints, in: queue)
        slow.cancel()
        await #expect(throws: EngineError.cancelled) { try await slow.value }
        await engine.release(Script.request(1))
        #expect(try await line.result == Script.result(1))
        #expect(await Script.tries(engine) == 0)
    }

    /// Neither waits for the pause to end, nor for a line that has the engine.
    @Test(arguments: [true, false], [true, false])
    func aCancelOrANewWindowEndsThePauseAtOnce(isCancel: Bool, whileALineRuns: Bool) async throws {
        let engine = Script.engine(held: whileALineRuns ? 1...1 : nil)
        let queue = EngineQueue(engine)
        let clock = TestClock()
        let slow = Task { try await Script.slowPoints(in: queue, on: clock) }
        try await Script.begins(1, engine)
        let line = await queue.submit(Script.request(1), for: Script.line)
        await engine.wait(for: .began(Script.request(1)))
        if !whileALineRuns { await clock.waitUntilSleeping(1) }
        if isCancel {
            slow.cancel()
        } else {
            async let newer = queue.points(Script.points, in: queue.window(for: Script.curve, to: .drawing))
            await #expect(throws: EngineError.superseded) { try await slow.value }
            await engine.release(Script.request(1))
            #expect(try await newer == Script.found)
        }
        if isCancel { await #expect(throws: EngineError.cancelled) { try await slow.value } }
        await engine.release(Script.request(1))
        #expect(try await line.result == Script.result(1))
        #expect(await clock.sleeping == 0)
        #expect(await Script.tries(engine) == 1)
    }

    /// The window is taken in before the request is looked at, as it is for
    /// heights and points.
    @Test func slowPointsWithNoEncodedFormStillEndAnOlderWindow() async throws {
        let engine = Script.engine(held: 1...1)
        let queue = EngineQueue(engine)
        let line = await queue.submit(Script.request(1), for: Script.line)
        await engine.wait(for: .began(Script.request(1)))
        let old = await queue.window(for: Script.curve)
        let waiting = Task { try await queue.heights(Script.heights, in: old) }
        try await Script.waits(.heights, in: queue)
        let newer = await queue.window(for: Script.curve)
        let none = PointsRequest(.name(Script.nameX), of: Script.nameX, in: [1..<1])
        await #expect(throws: EngineError.failed(.tooLarge)) {
            try await queue.slowPoints(none, in: newer, within: Script.limit, on: TestClock())
        }
        await #expect(throws: EngineError.superseded) { try await waiting.value }
        await #expect(throws: EngineError.superseded) {
            try await queue.slowPoints(none, in: old, within: Script.limit, on: TestClock())
        }
        await engine.release(Script.request(1))
        #expect(try await line.result == Script.result(1))
    }
}
