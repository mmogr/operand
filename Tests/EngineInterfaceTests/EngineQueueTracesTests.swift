import ExpressionCore
import TestSupport
import Testing

@testable import EngineInterface

/// Where a request for the height a trace shows goes among the others, what
/// stops it, and what it stops.
@Suite(.timeLimit(.minutes(1)))
struct EngineQueueTracesTests {
    private typealias Script = PointsScript

    private static let limit = Duration.seconds(2)
    /// The height of x at 3, and what the engine is asked for its digits.
    private static let three = Structure.whole(WholeNumber(digits: "3")!)
    private static let trace = TraceRequest(.name(Script.nameX), of: Script.nameX, at: three, near: 3, hair: 0.01)
    private static let digits = trace.digits!
    private static func height() throws -> Tried<TracedHeight> {
        .found(.value(DecimalForm(try three.exactValue()), isApproximate: false))
    }

    /// An engine that answers a line and the trace, whose digits it holds.
    private static func engine(holdsHeights: Bool = false) -> ScriptedEngine {
        ScriptedEngine(
            script: [
                Script.request(1): .result(Script.result(1)), Script.request(2): .held(.result(Script.result(2))),
                digits: .held(.result(EngineResult(.init(three), check: .unchecked))),
            ], forms: [FormsRequest(.name(Script.nameX)): .held(.result(Script.result(1)))],
            holdsHeights: holdsHeights, curve: { $0 }, holdsPoints: { $0 == Script.slow },
            points: { _ in .found(Script.found) })
    }

    private static func traced(
        in queue: EngineQueue, _ request: TraceRequest = trace, on clock: any Clock<Duration> = TestClock()
    ) async throws -> Tried<TracedHeight> {
        try await queue.trace(
            request, in: queue.window(for: Script.curve, to: .tracing), within: limit, on: clock)
    }

    private static func begins(_ count: Int, _ engine: ScriptedEngine) async throws {
        while await engine.events.count(where: { $0 == .began(digits) }) < count {
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    @Test func aTraceGoesAfterALineAndAheadOfACurve() async throws {
        let engine = Self.engine()
        let queue = EngineQueue(engine)
        let held = await queue.submit(Script.request(2), for: Script.line)
        await engine.wait(for: .began(Script.request(2)))
        async let points = queue.points(Script.points, in: queue.window(for: RequestOwner(10)))
        try await Script.waits(.points, in: queue)
        async let heights = queue.heights(Script.heights, in: queue.window(for: RequestOwner(11)))
        try await Script.waits(.heights, in: queue)
        let line = await queue.submit(Script.request(1), for: RequestOwner(2))
        async let traced = Self.traced(in: queue)
        try await Script.waits(.traces, in: queue)
        await engine.release(Self.digits)
        await engine.release(Script.request(2))
        #expect(try await held.result == Script.result(2))
        #expect(try await line.result == Script.result(1))
        #expect(try await traced == Self.height())
        #expect(try await heights == [1])
        #expect(try await points == Script.found)
        let begun = await engine.events.filter {
            switch $0 {
            case .began, .beganHeights, .beganPoints: true
            default: false
            }
        }
        #expect(
            begun == [
                .began(Script.request(2)), .began(Script.request(1)), .beganHeights(Self.trace.heights),
                .began(Self.digits), .beganHeights(Script.heights), .beganPoints(Script.points),
            ])
    }

    @Test func aLineStopsATraceWhichIsAskedAgainAndACurveDoesNot() async throws {
        let engine = Self.engine()
        let queue = EngineQueue(engine)
        let clock = TestClock()
        async let traced = Self.traced(in: queue, on: clock)
        try await Self.begins(1, engine)
        async let heights = queue.heights(Script.heights, in: queue.window(for: RequestOwner(11)))
        try await Script.waits(.heights, in: queue)
        #expect(!(await engine.events.contains(.stopped(Self.digits))))
        #expect(try await queue.submit(Script.request(1), for: Script.line).result == Script.result(1))
        #expect(await engine.events.contains(.stopped(Self.digits)))
        #expect(try await heights == [1])
        await clock.waitUntilBegun(2)
        await engine.release(Self.digits)
        await clock.move(by: EngineQueue.pause)
        #expect(try await traced == Self.height())
    }

    @Test func aTraceStopsSlowPointsAndNoHeightsOrForms() async throws {
        let engine = Self.engine(holdsHeights: true)
        let queue = EngineQueue(engine)
        let clock = TestClock()
        let slow = Task { try await Script.slowPoints(in: queue, of: RequestOwner(10), on: clock) }
        try await Script.begins(1, engine)
        let first = Task { try await Self.traced(in: queue) }
        await engine.wait(for: .beganHeights(Self.trace.heights))
        #expect(await engine.events.contains(.stoppedPoints(Script.slow)))
        first.cancel()
        slow.cancel()
        _ = await (first.result, slow.result)

        let forms = await queue.submit(FormsRequest(.name(Script.nameX)), for: Script.line)
        async let traced = Self.traced(in: queue)
        try await Script.waits(.traces, in: queue)
        await engine.release(FormsRequest(.name(Script.nameX)))
        #expect(try await forms.result == Script.result(1))
        await engine.release(Self.trace.heights)
        await engine.release(Self.digits)
        #expect(try await traced == Self.height())
    }

    @Test func aTraceSupersedesTheLastOneOfItsCurveAndNothingElseOfIt() async throws {
        let engine = Self.engine()
        let queue = EngineQueue(engine)
        let held = await queue.submit(Script.request(2), for: Script.line)
        await engine.wait(for: .began(Script.request(2)))
        async let heights = queue.heights(Script.heights, in: queue.window(for: Script.curve))
        try await Script.waits(.heights, in: queue)
        async let points = queue.points(Script.points, in: queue.window(for: Script.curve, to: .marking))
        try await Script.waits(.points, in: queue)
        let older = Task { try await Self.traced(in: queue) }
        try await Script.waits(.traces, in: queue)
        async let newer = Self.traced(in: queue)
        await #expect(throws: EngineError.superseded) { try await older.value }
        await engine.release(Script.request(2))
        await engine.release(Self.digits)
        #expect(try await held.result == Script.result(2))
        #expect(try await newer == Self.height())
        #expect(try await heights == [1])
        #expect(try await points == Script.found)
        #expect(await engine.events.count { $0 == .beganHeights(Self.trace.heights) } == 1)
    }

    /// Each trace is in line before the engine has stopped the one before it,
    /// as when a finger moves along a curve whose height is slow to work out.
    /// The last is answered.
    @Test func tracesOneAfterAnotherKeepNeitherHeightsNorALineWaiting() async throws {
        let engine = Self.engine()
        let queue = EngineQueue(engine)
        let first = Task { try await Self.traced(in: queue) }
        try await Self.begins(1, engine)
        async let heights = queue.heights(Script.heights, in: queue.window(for: RequestOwner(11)))
        try await Script.waits(.heights, in: queue)
        let second = Task { try await Self.traced(in: queue) }
        try await Self.begins(2, engine)
        #expect(await engine.events.contains(.endedHeights(Script.heights)))
        #expect(try await heights == [1])

        // A line that comes with heights and a trace in line is before both.
        async let later = queue.heights(Script.laterHeights, in: queue.window(for: RequestOwner(11)))
        try await Script.waits(.heights, in: queue)
        let line = await queue.submit(Script.request(1), for: Script.line)
        async let last = Self.traced(in: queue)
        #expect(try await line.result == Script.result(1))
        try await Self.begins(3, engine)
        await engine.release(Self.digits)
        #expect(try await last == Self.height())
        #expect(try await later == [2])
        for older in [first, second] {
            await #expect(throws: EngineError.superseded) { try await older.value }
        }
        let events = await engine.events
        let places = [ScriptedEngine.Event.began(Script.request(1)), .beganHeights(Script.laterHeights)]
            .compactMap(events.firstIndex)
        #expect(places.count == 2 && places == places.sorted())
        #expect(await queue.lines.values.allSatisfy(\.isEmpty))
    }

    @Test func aTraceThatTakesTooLongIsStoppedAndGivenUp() async throws {
        let engine = Self.engine()
        let queue = EngineQueue(engine)
        let clock = TestClock()
        async let traced = Self.traced(in: queue, on: clock)
        try await Self.begins(1, engine)
        await clock.waitUntilSleeping(1)
        await clock.move(by: Self.limit)
        #expect(try await traced == .outOfTime)
        #expect(await engine.events.contains(.stopped(Self.digits)))
    }

    @Test func aTracePastTheBoundsIsRefused() async throws {
        let queue = EngineQueue(Self.engine())
        let request = TraceRequest(.name(Script.nameX), of: Script.nameX, at: Self.three, near: .nan, hair: 0.01)
        await #expect(throws: EngineError.failed(.tooLarge)) { _ = try await Self.traced(in: queue, request) }
    }
}
