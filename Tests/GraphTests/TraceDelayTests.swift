import EngineInterface
import ExpressionCore
import Plotting
import SwiftUI
import TestSupport
import Testing

@testable import Graph

/// A traced point with no height for a second says what is waited for, until
/// the height comes or the trace ends.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct TraceDelayTests {
    private let clock = TestClock()
    private let tracer = GatedTracer()

    /// The curve is level at 2, so every number along it asks for the same digits.
    private static let two = Structure.whole(WholeNumber(digits: "2")!)

    private func shown(_ model: GraphModel) async -> GraphModel {
        model.resize(to: TracingTests.size)
        model.show([TracingTests.curve(0, value: "2")])
        await model.settle()
        return model
    }

    /// Waits a second with no height, and until that is said.
    private func waitASecond(_ model: GraphModel) async {
        await clock.move(by: .seconds(1))
        while model.trace?.delay == nil, !Task.isCancelled { await Task.yield() }
    }

    @Test func aHeightBehindALineSaysSoAfterASecondUntilItComes() async throws {
        let line = EngineRequest(operation: .simplify, expression: .name(Name("a")!), arguments: [])
        let ten = Structure.whole(WholeNumber(digits: String(DecimalForm.significantDigits))!)
        let digits = EngineRequest(operation: .approximate, expression: Self.two, arguments: [ten])
        let answer = EngineResult(.init(Self.two), check: .unchecked)
        let engine = ScriptedEngine(
            script: [line: .held(.result(answer)), digits: .result(answer)], curve: { _ in 2 })
        let queue = EngineQueue(engine)
        let model = await shown(GraphModel(queue, clock: clock))
        #expect(await !queue.isWorkingALineOut)
        let calculation = await queue.submit(line, for: RequestOwner(100))
        await engine.wait(for: .began(line))
        model.trace(from: TracingTests.place(3, 2))
        await clock.waitUntilSleeping(1)
        await clock.move(by: .milliseconds(999))
        #expect(TracingTests.words(model) == ["x = 3", nil])
        #expect(model.trace.map { TraceWords($0).spoken } == "x 3")
        await clock.move(by: .milliseconds(1))
        while model.trace?.delay == nil, !Task.isCancelled { await Task.yield() }
        #expect(TracingTests.words(model) == ["x = 3", "Waiting for a line to finish"])
        #expect(model.trace.map { TraceWords($0).spoken } == "x 3, waiting for a line to finish")
        // The finger moves on, and nothing has come still.
        model.trace(to: TracingTests.place(4, 2))
        #expect(TracingTests.words(model) == ["x = 4", "Waiting for a line to finish"])
        await engine.release(line)
        _ = try await calculation.result
        await model.reader.settle()
        #expect(TracingTests.words(model) == ["x = 4", "y = 2"])
        #expect(await !queue.isWorkingALineOut)
    }

    @Test func aSlowHeightWithNoLineBeforeItIsBeingWorkedOutAndEachBlankCountsAnew() async throws {
        let source: TraceReader.Source = { [tracer] question throws(EngineError) in
            try await tracer.height(at: question)
        }
        let model = await shown(GraphModel(tracer: source, clock: clock) { _, _ in { $0.map { _ in 2 } } })
        model.trace(from: TracingTests.place(3, 2))
        await clock.waitUntilSleeping(1)
        await waitASecond(model)
        #expect(TracingTests.words(model) == ["x = 3", "Still working it out"])
        await tracer.answer("3", with: try GatedTracer.value("2"))
        await model.reader.settle()
        #expect(TracingTests.words(model) == ["x = 3", "y = 2"])
        model.trace(to: TracingTests.place(4, 2))
        #expect(TracingTests.words(model) == ["x = 4", nil])
        await clock.waitUntilSleeping(1)
        await clock.move(by: .milliseconds(999))
        model.leaveTrace()
        model.touch()
        #expect(model.trace == nil)
        // None is left to be told of the trace that ended.
        await clock.waitUntilSleeping(0)
        model.trace(from: TracingTests.place(5, 2))
        #expect(TracingTests.words(model) == ["x = 5", nil])
    }
}
