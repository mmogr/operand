import ExpressionCore
import TestSupport
import Testing

@testable import EngineInterface

/// Where a request for the points marked on a curve comes in the queue, and
/// one that may take long: last.
@Suite(.timeLimit(.minutes(1)))
struct EngineQueuePointsTests {
    private typealias Script = PointsScript

    @Test func aLineIsFirstThenHeightsThenPointsThenSlowPoints() async throws {
        let engine = Script.engine(held: 1...1)
        let queue = EngineQueue(engine)
        let first = await queue.submit(Script.request(1), for: Script.line)
        await engine.wait(for: .began(Script.request(1)))
        let clock = TestClock()
        async let slow = Script.slowPoints(in: queue, on: clock)
        try await Script.waits(.slowPoints, in: queue)
        async let points = queue.points(Script.points, in: queue.window(for: RequestOwner(10)))
        try await Script.waits(.points, in: queue)
        async let heights = queue.heights(Script.heights, in: queue.window(for: RequestOwner(11)))
        try await Script.waits(.heights, in: queue)
        let second = await queue.submit(Script.request(2), for: RequestOwner(2))
        await engine.release(Script.slow)
        await engine.release(Script.request(1))
        #expect(try await points == Script.found)
        #expect(try await heights == [1])
        await clock.waitUntilSleeping(1)
        await clock.move(by: EngineQueue.pause)
        #expect(try await slow == .found(Script.found))
        #expect(try await first.result == Script.result(1))
        #expect(try await second.result == Script.result(2))
        #expect(
            await engine.events == [
                .began(Script.request(1)), .ended(Script.request(1)), .began(Script.request(2)),
                .ended(Script.request(2)),
                .beganHeights(Script.heights), .endedHeights(Script.heights), .beganPoints(Script.points),
                .endedPoints(Script.points), .beganPoints(Script.slow), .endedPoints(Script.slow),
            ])
        #expect(await engine.mostAtOnce == 1)
    }

    @Test func pointsTheEngineHasAreLeftToEndAndALineIsNext() async throws {
        let engine = Script.engine(holdingPoints: true)
        let queue = EngineQueue(engine)
        async let points = queue.points(Script.points, in: queue.window(for: Script.curve))
        await engine.wait(for: .beganPoints(Script.points))
        let line = await queue.submit(Script.request(1), for: Script.line)
        await engine.release(Script.points)
        #expect(try await points == Script.found)
        #expect(try await line.result == Script.result(1))
        #expect(
            await engine.events == [
                .beganPoints(Script.points), .endedPoints(Script.points), .began(Script.request(1)),
                .ended(Script.request(1)),
            ])
    }

    @Test func aNewerWindowOfTheCurveSupersedesItsPoints() async throws {
        let engine = Script.engine()
        let queue = EngineQueue(engine)
        let old = await queue.window(for: Script.curve)
        let slow = Task { try await queue.slowPoints(Script.slow, in: old, within: Script.limit, on: TestClock()) }
        try await Script.begins(1, engine)
        #expect(try await queue.heights(Script.heights, in: queue.window(for: Script.curve)) == [1])
        await #expect(throws: EngineError.superseded) { try await slow.value }
        await #expect(throws: EngineError.superseded) { try await queue.points(Script.points, in: old) }
        #expect(await Script.tries(engine) == 1)
    }

    /// Heights still in line are given though the curve is marked.
    @Test func markingACurveLeavesHeightsThatWaitWhole() async throws {
        let engine = Script.engine(held: 1...1)
        let queue = EngineQueue(engine)
        let line = await queue.submit(Script.request(1), for: Script.line)
        await engine.wait(for: .began(Script.request(1)))
        async let heights = queue.heights(Script.heights, in: queue.window(for: Script.curve))
        try await Script.waits(.heights, in: queue)
        async let points = queue.points(Script.points, in: queue.window(for: Script.curve, to: .marking))
        try await Script.waits(.points, in: queue)
        await engine.release(Script.request(1))
        #expect(try await line.result == Script.result(1))
        #expect(try await heights == [1])
        #expect(try await points == Script.found)
    }

    /// A newer window for marking ends an older one for marking alone.
    @Test func markingACurveSupersedesNoSamplingOfIt() async throws {
        let queue = EngineQueue(Script.engine())
        let drawing = await queue.window(for: Script.curve)
        let first = await queue.window(for: Script.curve, to: .marking)
        let second = await queue.window(for: Script.curve, to: .marking)
        #expect(try await queue.points(Script.points, in: second) == Script.found)
        #expect(try await queue.heights(Script.heights, in: drawing) == [1])
        #expect(try await queue.points(Script.points, in: second) == Script.found)
        await #expect(throws: EngineError.superseded) { try await queue.points(Script.points, in: first) }
        #expect(try await queue.heights(Script.heights, in: queue.window(for: Script.curve)) == [1])
        await #expect(throws: EngineError.superseded) { try await queue.points(Script.points, in: second) }
    }

    @Test func aRequestForPointsWithNoEncodedFormIsRefusedBeforeTheEngine() async throws {
        let engine = Script.engine()
        let queue = EngineQueue(engine)
        let request = PointsRequest(.name(Script.nameX), of: Script.nameX, in: [1..<1])
        let window = await queue.window(for: Script.curve)
        await #expect(throws: EngineError.failed(.tooLarge)) { try await queue.points(request, in: window) }
        await #expect(throws: EngineError.failed(.tooLarge)) {
            try await queue.slowPoints(request, in: window, within: Script.limit, on: TestClock())
        }
        #expect(await engine.events.isEmpty)
    }

    /// Lines, heights, points and slow points of three curves asked for, and
    /// some cancelled, in an order drawn from a seed.
    @Test(arguments: 1...60)
    func whateverTheOrderEachRequestEndsAndEveryLineHasItsResult(seed: Int) async throws {
        var random = SplitMix(seed: UInt64(seed))
        let engine = ScriptedEngine(
            script: Dictionary(uniqueKeysWithValues: (0..<30).map { (Script.request($0), .result(Script.result($0))) }),
            curve: { $0 }, points: { _ in .found(Script.found) })
        let queue = EngineQueue(engine)
        let clock = TestClock()
        let ticks = Task {
            while !Task.isCancelled {
                await clock.move(by: .milliseconds(50))
                await Task.yield()
            }
        }
        defer { ticks.cancel() }
        var lines: [Calculation] = []
        var curves: [Task<Bool, any Error>] = []
        while lines.count < 30 {
            let window = await queue.window(for: RequestOwner(random.below(3)))
            switch random.below(5) {
            case 0, 1:
                lines.append(await queue.submit(Script.request(lines.count), for: RequestOwner(100 + lines.count)))
            case 2: curves.append(Task { try await queue.heights(Script.heights, in: window) == [1] })
            case 3: curves.append(Task { try await queue.points(Script.points, in: window) == Script.found })
            default:
                curves.append(
                    Task {
                        let found = try await queue.slowPoints(
                            Script.slow, in: window, within: Script.limit, on: clock)
                        return found == .found(Script.found) || found == .interrupted || found == .outOfTime
                    })
            }
            if random.below(4) == 0 { curves.randomlyChosen(&random)?.cancel() }
            for _ in 0..<random.below(3) { await Task.yield() }
        }
        for (number, line) in lines.enumerated() { #expect(try await line.result == Script.result(number)) }
        for curve in curves {
            let outcome = await curve.result
            let isAllowed = (try? outcome.get()) ?? outcome.wasStopped
            #expect(isAllowed, "seed \(seed)")
        }
        #expect(await engine.mostAtOnce == 1, "seed \(seed)")
        #expect(await queue.lines.values.allSatisfy(\.isEmpty), "seed \(seed)")
    }
}

extension [Task<Bool, any Error>] {
    fileprivate func randomlyChosen(_ random: inout SplitMix) -> Element? {
        isEmpty ? nil : self[random.below(count)]
    }
}

extension Result where Failure == any Error {
    /// Whether it was cancelled or superseded.
    fileprivate var wasStopped: Bool {
        if case .failure(let error as EngineError) = self { [.cancelled, .superseded].contains(error) } else { false }
    }
}
