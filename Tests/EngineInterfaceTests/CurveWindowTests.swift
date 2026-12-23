import ExpressionCore
import TestSupport
import Testing

@testable import EngineInterface

/// Which of a curve's windows has its heights: the newest to have asked,
/// whenever an older one asks. The engine holds each request until the test
/// releases it.
@Suite(.timeLimit(.minutes(1)))
struct CurveWindowTests {
    private static let owner = RequestOwner(1)
    private static let request = EngineQueueTests.request(1)
    private static let result = EngineQueueTests.result(1)

    private static func points(_ number: Double) -> HeightsRequest {
        HeightsRequest(.name(Name("x")!), of: Name("x")!, at: [number])
    }

    private static func samplingsWait(_ count: Int, in queue: EngineQueue) async throws {
        while await queue.lines[.heights, default: []].count != count {
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    @Test func anOlderWindowsCallNeverDisplacesANewersThatTheEngineHasOrThatWaits() async throws {
        let engine = ScriptedEngine(holdsHeights: true, curve: { $0 })
        let queue = EngineQueue(engine)
        let older = await queue.window(for: Self.owner)
        let newer = await queue.window(for: Self.owner)
        let running = Task { try await queue.heights(Self.points(1), in: newer) }
        await engine.wait(for: .beganHeights(Self.points(1)))
        await #expect(throws: EngineError.superseded) { try await queue.heights(Self.points(2), in: older) }
        let waiting = Task { try await queue.heights(Self.points(3), in: newer) }
        try await Self.samplingsWait(1, in: queue)
        await #expect(throws: EngineError.superseded) { try await queue.heights(Self.points(4), in: older) }
        for number in [1.0, 3] { await engine.release(Self.points(number)) }
        #expect(try await running.value == [1])
        #expect(try await waiting.value == [3])
        // Nor once the newer has nothing in line.
        await #expect(throws: EngineError.superseded) { try await queue.heights(Self.points(5), in: older) }
        #expect(
            await engine.events
                == [1.0, 3].flatMap { [.beganHeights(Self.points($0)), .endedHeights(Self.points($0))] })
    }

    /// A sampler made at each step of a slider does not stop the curve that
    /// is being sampled until it is used.
    @Test func aWindowThatHasNotAskedSupersedesNothing() async throws {
        let queue = EngineQueue(ScriptedEngine(curve: { $0 }))
        let older = await queue.window(for: Self.owner)
        _ = await queue.window(for: Self.owner)
        #expect(try await queue.heights(Self.points(1), in: older) == [1])
    }

    @Test func aCallFromACancelledTaskSupersedesNothing() async throws {
        let engine = ScriptedEngine(holdsHeights: true, curve: { $0 })
        let queue = EngineQueue(engine)
        let older = await queue.window(for: Self.owner)
        let newer = await queue.window(for: Self.owner)
        let live = Task { try await queue.heights(Self.points(1), in: older) }
        await engine.wait(for: .beganHeights(Self.points(1)))
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await queue.heights(Self.points(2), in: newer)
        }
        await #expect(throws: EngineError.cancelled) { try await cancelled.value }
        await engine.release(Self.points(1))
        #expect(try await live.value == [1])
        // Nor does it make its window the newest to have asked.
        await engine.release(Self.points(3))
        #expect(try await queue.heights(Self.points(3), in: older) == [3])
    }

    @Test func callsOfOneWindowAndOfTwoCurvesKeepTheirOrder() async throws {
        let engine = ScriptedEngine(holdsHeights: true, curve: { $0 })
        let queue = EngineQueue(engine)
        let one = await queue.window(for: Self.owner)
        let two = await queue.window(for: RequestOwner(2))
        var calls: [Task<[Double?], any Error>] = []
        for (number, window) in [(1.0, one), (2, two), (3, one), (4, two)] {
            calls.append(Task { try await queue.heights(Self.points(number), in: window) })
            if number == 1 { await engine.wait(for: .beganHeights(Self.points(1))) }
            try await Self.samplingsWait(Int(number) - 1, in: queue)
        }
        for number in [4.0, 3, 2, 1] { await engine.release(Self.points(number)) }
        for (number, call) in zip([1.0, 2, 3, 4], calls) { #expect(try await call.value == [number]) }
        #expect(
            await engine.events
                == [1.0, 2, 3, 4].flatMap { [.beganHeights(Self.points($0)), .endedHeights(Self.points($0))] })
    }

    /// A line and its curve may have one number.
    @Test func aCurveAndALineOfOneOwnerDoNotSupersedeEachOther() async throws {
        let engine = ScriptedEngine(
            script: [Self.request: .held(.result(Self.result))], holdsHeights: true, curve: { $0 })
        let queue = EngineQueue(engine)
        let line = await queue.submit(Self.request, for: Self.owner)
        await engine.wait(for: .began(Self.request))
        let window = await queue.window(for: Self.owner)
        let heights = Task { try await queue.heights(Self.points(1), in: window) }
        try await Self.samplingsWait(1, in: queue)
        await engine.release(Self.request)
        #expect(try await line.result == Self.result)
        await engine.wait(for: .beganHeights(Self.points(1)))
        let next = await queue.submit(Self.request, for: Self.owner)
        await engine.release(Self.points(1))
        #expect(try await heights.value == [1])
        #expect(try await next.result == Self.result)
        #expect(!(await engine.events.contains(.stopped(Self.request))))
    }

    @Test func heightsCancelledWhileTheyWaitNeverReachTheEngine() async throws {
        let engine = ScriptedEngine(script: [Self.request: .held(.result(Self.result))], curve: { $0 })
        let queue = EngineQueue(engine)
        let line = await queue.submit(Self.request, for: Self.owner)
        await engine.wait(for: .began(Self.request))
        let window = await queue.window(for: Self.owner)
        let heights = Task { try await queue.heights(Self.points(1), in: window) }
        try await Self.samplingsWait(1, in: queue)
        heights.cancel()
        // It ends while the engine has the line's request still.
        await #expect(throws: EngineError.cancelled) { try await heights.value }
        await engine.release(Self.request)
        #expect(try await line.result == Self.result)
        #expect(await engine.events == [.began(Self.request), .ended(Self.request)])
    }

    @Test func anEngineThatFailsAtHeightsGivesItsSentenceAndTakesTheNext() async throws {
        let queue = EngineQueue(ScriptedEngine(script: [Self.request: .result(Self.result)]))
        let window = await queue.window(for: Self.owner)
        for _ in 1...2 {
            await #expect(throws: EngineError.failed(ScriptedEngine.unscripted)) {
                try await queue.heights(Self.points(1), in: window)
            }
        }
        #expect(try await queue.submit(Self.request, for: Self.owner).result == Self.result)
    }
}
