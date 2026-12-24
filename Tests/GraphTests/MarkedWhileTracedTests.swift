import ExpressionCore
import SwiftUI
import TestSupport
import Testing

@testable import EngineInterface
@testable import Graph
@testable import Plotting

/// One curve marked and traced at once, through one queue: neither ends the
/// other, whichever asks first.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct MarkedWhileTracedTests {
    private static let curve = PlottedCurve(
        id: 1, style: CurveStyle(slot: 0), line: .empty,
        height: .init(.name(GraphModel.usualName), over: GraphModel.usualName))

    @Test(arguments: [true, false])
    func aCurveIsMarkedAndTracedAtOnce(isTracedFirst: Bool) async throws {
        let height = try #require(Self.curve.height)
        let two = try #require(DecimalStep(atLeast: 0.05).nearest(to: 2))
        let digits = try #require(
            TraceReader.Question(curve: 1, height: height, across: two, hair: 0.05 / 1_000).request.digits)
        let three = try Structure.whole(#require(WholeNumber(digits: "3")))
        let engine = ScriptedEngine(
            script: [digits: .held(.result(EngineResult(.init(three), check: .unchecked)))],
            curve: { $0 - 2.0.squareRoot() }, holdsPoints: { $0.solving == nil },
            points: { request in
                .found(
                    FoundPoints(
                        [MadePoints.found([.root], isExact: request.solving != nil)], looked: request.places.count))
            })
        let (queue, clock) = (EngineQueue(engine), TestClock())
        let model = GraphModel(queue, clock: clock)
        model.appear()
        model.resize(to: GraphModelTests.size)
        model.show([Self.curve])
        await model.settle()

        let finger = CGPoint(x: 240, y: 100 - 20 * (2 - 2.0.squareRoot()))
        if isTracedFirst {
            model.trace(from: finger)
            await engine.wait(for: .began(digits))
            // The trace has two waits of its own on the clock: until it is
            // stopped, and until it says what it waits for.
            await clock.waitUntilSleeping(3)
            await clock.move(by: GraphMarker.rest)
            try await Self.waits(.points, in: queue)
        } else {
            await clock.waitUntilSleeping(1)
            await clock.move(by: GraphMarker.rest)
            while await Self.asked(engine).isEmpty { try await Self.pause() }
            model.trace(from: finger)
            try await Self.waits(.traces, in: queue)
        }
        #expect(model.trace?.across == two && model.trace?.height == nil && model.points.isEmpty)

        await engine.release(digits)
        while model.points.first?.across.value.forms[0].isApproximate != false {
            for request in await Self.asked(engine) { await engine.release(request) }
            try await Self.pause()
        }
        while model.trace?.height == nil { try await Self.pause() }
        #expect(model.trace?.height == .value(DecimalForm(try three.exactValue()), isApproximate: false))
        #expect(model.points.map(\.curves) == [[1]])
        #expect(await Self.asked(engine).count { $0.solving == nil } == 1)
        #expect(await engine.events.allSatisfy { if case .stoppedPoints = $0 { false } else { true } })
    }

    private static func asked(_ engine: ScriptedEngine) async -> [PointsRequest] {
        await engine.events.compactMap { if case .beganPoints(let request) = $0 { request } else { nil } }
    }

    private static func waits(_ line: EngineQueue.Line, in queue: EngineQueue) async throws {
        while await queue.lines[line]?.isEmpty != false { try await pause() }
    }

    private static func pause() async throws {
        try Task.checkCancellation()
        await Task.yield()
    }
}
