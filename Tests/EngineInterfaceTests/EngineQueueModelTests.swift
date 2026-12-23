import TestSupport
import Testing

@testable import EngineInterface

/// Requests of every kind, cancels, steps of the engine and moves of the clock
/// in an order drawn from a seed, one at a time; after each the queue, the
/// engine, the clock and every request's outcome must be what the model says.
@Suite(.timeLimit(.minutes(5)))
struct EngineQueueModelTests {
    @Test(arguments: 1...40)
    func theQueueDoesWhatItsDocsSay(seed: Int) async throws {
        let run = QueueRun("seed \(seed)")
        var random = SplitMix(seed: UInt64(seed))
        for _ in 0..<160 { try await run.step(&random, churn: [40, 12, 3][seed % 3]) }
        try await run.drain()
        #expect(await run.engine.mostAtOnce <= 1)
        #expect(await run.queue.lines.values.allSatisfy(\.isEmpty))
        #expect(await run.clock.sleeping == 0)
        // Heights the engine has begun are never told to stop.
        #expect(await !run.engine.calls.contains { $0.kind == .heights && $0.told })
    }

    /// However long each of a curve's calls takes the engine.
    @Test(arguments: [5, 15, 25, 45, 60, 400])
    func aCurveSampledInThirteenCallsStopsSlowPointsOnce(milliseconds: Int) async throws {
        let run = QueueRun("13 calls of \(milliseconds) ms")
        let slow = try await run.curve(.slow, in: await run.window(of: 0, marking: true))
        let drawn = await run.window(of: 1)
        for _ in 0..<13 {
            try await run.curve(.heights, in: drawn)
            try await run.endStopped()
            try await run.move(.milliseconds(milliseconds))
            try await run.engineEnds()
        }
        try await run.drain()
        #expect(run.model.requests[slow].stops == 1)
        #expect(await run.engine.began(.points, slow) == 2)
        #expect(await run.outcome(slow) == "ok")
    }

    /// A line is asked for while the sixth call runs, and takes 300 ms.
    @Test func aCurveSampledAroundALineStopsSlowPointsOnce() async throws {
        let run = QueueRun("13 calls of 5 ms and a line of 300 ms")
        let slow = try await run.curve(.slow, in: await run.window(of: 0, marking: true))
        let drawn = await run.window(of: 1)
        for call in 0..<13 {
            try await run.curve(.heights, in: drawn)
            try await run.endStopped()
            if call == 6 {
                // The line goes ahead of this call.
                try await run.move(.milliseconds(300))
                try await run.engineEnds()
            }
            if call == 5 { try await run.line(for: 100) }
            try await run.move(.milliseconds(5))
            try await run.engineEnds()
        }
        try await run.drain()
        #expect(run.model.requests[slow].stops == 1)
        #expect(await run.outcome(slow) == "ok")
    }
}
