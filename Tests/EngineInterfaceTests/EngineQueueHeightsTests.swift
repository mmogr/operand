import ExpressionCore
import TestSupport
import Testing

@testable import EngineInterface

/// Where a request for a curve's heights comes in the queue: after every
/// request for a result, and left to end once the engine has it.
@Suite(.timeLimit(.minutes(1)))
struct EngineQueueHeightsTests {
    private static let line = RequestOwner(1)
    private static let other = RequestOwner(2)
    private static let curve = RequestOwner(9)

    /// A window told apart from the others by `number`.
    private static func window(_ number: Double) -> HeightsRequest {
        HeightsRequest(.name(Name("x")!), of: Name("x")!, at: [number])
    }

    /// The heights of the window `number`, asked for by a window of `owner`
    /// made for it alone.
    private static func ask(_ number: Double, of owner: RequestOwner, in queue: EngineQueue) async throws -> [Double?] {
        try await queue.heights(window(number), in: queue.window(for: owner))
    }

    private static func request(_ number: Int) -> EngineRequest { EngineQueueTests.request(number) }
    private static func result(_ number: Int) -> EngineResult { EngineQueueTests.result(number) }

    /// Returns once a request for heights is in line.
    private static func oneSamplingWaits(in queue: EngineQueue) async throws {
        try await samplingsWait(1, in: queue)
    }

    private static func samplingsWait(_ count: Int, in queue: EngineQueue) async throws {
        while await queue.lines[.heights, default: []].count != count {
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    @Test func aLineGoesAheadOfACurveThatWaitedLonger() async throws {
        let engine = ScriptedEngine(
            script: [
                Self.request(1): .held(.result(Self.result(1))), Self.request(2): .held(.result(Self.result(2))),
            ], curve: { $0 })
        let queue = EngineQueue(engine)
        let first = await queue.submit(Self.request(1), for: Self.line)
        await engine.wait(for: .began(Self.request(1)))
        async let heights = Self.ask(1, of: Self.curve, in: queue)
        try await Self.oneSamplingWaits(in: queue)
        let second = await queue.submit(Self.request(2), for: Self.other)
        for number in [2, 1] { await engine.release(Self.request(number)) }
        #expect(try await first.result == Self.result(1))
        #expect(try await second.result == Self.result(2))
        // It waited, and was not stopped.
        #expect(try await heights == [1])
        #expect(
            await engine.events == [
                .began(Self.request(1)), .ended(Self.request(1)), .began(Self.request(2)), .ended(Self.request(2)),
                .beganHeights(Self.window(1)), .endedHeights(Self.window(1)),
            ])
    }

    @Test func heightsTheEngineHasAreLeftToEndAndALineIsNext() async throws {
        let engine = ScriptedEngine(
            script: [Self.request(1): .result(Self.result(1))], holdsHeights: true, curve: { $0 })
        let queue = EngineQueue(engine)
        async let heights = Self.ask(1, of: Self.curve, in: queue)
        await engine.wait(for: .beganHeights(Self.window(1)))
        async let after = Self.ask(2, of: Self.other, in: queue)
        try await Self.oneSamplingWaits(in: queue)
        let line = await queue.submit(Self.request(1), for: Self.line)
        for number in [1.0, 2] { await engine.release(Self.window(number)) }
        #expect(try await heights == [1])
        #expect(try await line.result == Self.result(1))
        #expect(try await after == [2])
        #expect(
            await engine.events == [
                .beganHeights(Self.window(1)), .endedHeights(Self.window(1)), .began(Self.request(1)),
                .ended(Self.request(1)), .beganHeights(Self.window(2)), .endedHeights(Self.window(2)),
            ])
    }

    @Test func aNewerWindowSupersedesAnOlderOneThatWaitsAndOneTheEngineHas() async throws {
        let engine = ScriptedEngine(holdsHeights: true, curve: { $0 })
        let queue = EngineQueue(engine)
        let windows = [1.0, 2, 3].map(Self.window)
        let first = Task { try await Self.ask(1, of: Self.curve, in: queue) }
        await engine.wait(for: .beganHeights(windows[0]))
        let second = Task { try await Self.ask(2, of: Self.curve, in: queue) }
        try await Self.oneSamplingWaits(in: queue)
        let third = Task { try await Self.ask(3, of: Self.curve, in: queue) }
        // The second never reaches the engine, and ends before the first does.
        await #expect(throws: EngineError.superseded) { try await second.value }
        for window in windows { await engine.release(window) }
        await #expect(throws: EngineError.superseded) { try await first.value }
        #expect(try await third.value == [3])
        #expect(
            await engine.events == [
                .beganHeights(windows[0]), .endedHeights(windows[0]), .beganHeights(windows[2]),
                .endedHeights(windows[2]),
            ])
    }

    @Test func aCancelledSamplingThrowsCancelledAndTheEngineTakesTheNext() async throws {
        let engine = ScriptedEngine(
            script: [Self.request(1): .result(Self.result(1))], holdsHeights: true, curve: { $0 })
        let queue = EngineQueue(engine)
        let sampling = Task { try await Self.ask(1, of: Self.curve, in: queue) }
        await engine.wait(for: .beganHeights(Self.window(1)))
        sampling.cancel()
        await engine.release(Self.window(1))
        await #expect(throws: EngineError.cancelled) { try await sampling.value }
        #expect(try await queue.submit(Self.request(1), for: Self.line).result == Self.result(1))
        #expect(!(await engine.events.contains(.stoppedHeights(Self.window(1)))))
    }

    /// A busy machine can hold a caller back between the two, so that it comes
    /// to await what it asked for after a cancel and after the engine's answer.
    @Test func aCallerCancelledBeforeTheEngineEndedIsGivenNothing() async throws {
        let engine = ScriptedEngine(curve: { $0 })
        let queue = EngineQueue(engine)
        let request = Self.window(1)
        let window = await queue.window(for: RequestOwner(1))
        let submission = await queue.submit(in: window, to: .heights) { engine throws(EngineError) in
            try await engine.heights(request)
        }
        #expect(await submission.task.value == .success([1]))
        let caller = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await submission.outcomeForItsCaller
        }
        #expect(await caller.value == .failure(.cancelled))
    }

    @Test func aRequestForOtherFormsIsNotSupersededByACurve() async throws {
        let forms = FormsRequest(.name(Name("x")!))
        let engine = ScriptedEngine(forms: [forms: .held(.result(Self.result(1)))], curve: { $0 })
        let queue = EngineQueue(engine)
        let asked = await queue.submit(forms, for: Self.line)
        async let heights = Self.ask(1, of: Self.curve, in: queue)
        try await Self.oneSamplingWaits(in: queue)
        await engine.release(forms)
        #expect(try await asked.result == Self.result(1))
        #expect(try await heights == [1])
    }

    @Test func aRequestTheFormHasNoPlaceForNeverReachesTheEngine() async throws {
        let engine = ScriptedEngine(curve: { $0 })
        await #expect(throws: EngineError.failed(.tooLarge)) {
            try await Self.ask(.nan, of: Self.curve, in: EngineQueue(engine))
        }
        #expect(await engine.events.isEmpty)
    }
}
