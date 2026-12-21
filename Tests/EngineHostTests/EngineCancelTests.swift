import EngineHost
import EngineInterface
import TestSupport
import Testing
import os

/// Cancelling through the hosted engine, over a scripted interpreter: the
/// deliberately endless request is stopped, every worked example gives its
/// result after it, a request superseded before it starts is never sent, and
/// the first interrupt goes out at once, without waiting on the clock.
@Suite(.timeLimit(.minutes(1)))
struct EngineCancelTests {
    static let endless = EngineUnderTest.endlessRequest

    static func loaded(_ engine: HostedEngine) async throws -> HostedEngine {
        await engine.load()
        try await eventually { await engine.state != .loading }
        return engine
    }

    @Test func afterTheEndlessRequestIsCancelledEveryExampleStillGivesItsResult() async throws {
        let interpreter = ScriptedInterpreter.answeringExamples()
        let queue = EngineQueue(try await Self.loaded(HostedEngine(interpreter, clock: YieldingClock())))
        let endless = await queue.submit(Self.endless, for: RequestOwner(1))
        try await eventually { interpreter.holdsACall }
        endless.cancel()
        await #expect(throws: EngineError.cancelled) { try await endless.result }
        for example in ExampleRequest.all {
            #expect(
                try await queue.submit(example.request, for: RequestOwner(2)).result == example.result,
                "\(example.name)")
        }
        #expect(interpreter.events.filter { $0 == .restored }.count == 1)
    }

    @Test func aRequestSupersededBeforeItStartsIsNeverSent() async throws {
        let interpreter = ScriptedInterpreter.answeringExamples()
        let queue = EngineQueue(try await Self.loaded(HostedEngine(interpreter, clock: YieldingClock())))
        let (first, second) = (ExampleRequest.all[0], ExampleRequest.all[1])
        let endless = await queue.submit(Self.endless, for: RequestOwner(1))
        try await eventually { interpreter.holdsACall }
        let superseded = await queue.submit(first.request, for: RequestOwner(2))
        let newer = await queue.submit(second.request, for: RequestOwner(2))
        await #expect(throws: EngineError.superseded) { try await superseded.result }
        endless.cancel()
        #expect(try await newer.result == second.result)
        #expect(!interpreter.events.contains(.sent(ScriptedInterpreter.encoded(first.request))))
    }

    @Test func theFirstInterruptGoesOutAtOnceAndEachAfterItOneTickLater() async throws {
        // A clock that never lets a sleep end: the call stops only if the
        // first interrupt is sent before any sleep.
        let still = ScriptedInterpreter.answeringExamples()
        let engine = try await Self.loaded(HostedEngine(still, clock: StoppedClock()))
        let calculation = Task { try await engine.calculate(Self.endless) }
        try await eventually { still.holdsACall }
        calculation.cancel()
        await #expect(throws: EngineError.cancelled) { try await calculation.outcome }
        let example = ExampleRequest.all[0]
        #expect(try await engine.calculate(example.request) == example.result)

        var script = ScriptedInterpreter.examples
        script[ScriptedInterpreter.encoded(Self.endless)] = .untilInterrupted(ignoring: 2)
        let clock = RecordingClock()
        let ignoring = ScriptedInterpreter(script: script)
        let host = try await Self.loaded(HostedEngine(ignoring, clock: clock, interruptEvery: .milliseconds(50)))
        let stubborn = Task { try await host.calculate(Self.endless) }
        try await eventually { ignoring.holdsACall }
        stubborn.cancel()
        await #expect(throws: EngineError.cancelled) { try await stubborn.outcome }
        #expect(clock.sleeps.count >= 2 && clock.sleeps.allSatisfy { $0 == .milliseconds(50) })
    }
}

/// A clock on which no sleep ends until its task is cancelled.
struct StoppedClock: Clock {
    var now: YieldingClock.Instant { YieldingClock.Instant(offset: .zero) }
    var minimumResolution: Duration { .zero }

    func sleep(until deadline: YieldingClock.Instant, tolerance: Duration?) async throws {
        while !Task.isCancelled { await Task.yield() }
        throw CancellationError()
    }
}

/// A clock that records how long each sleep was asked for, and gives other
/// tasks a turn in its place.
final class RecordingClock: Clock {
    private let asked = OSAllocatedUnfairLock<[Duration]>(initialState: [])

    var sleeps: [Duration] { asked.withLock { $0 } }
    var now: YieldingClock.Instant { YieldingClock.Instant(offset: .zero) }
    var minimumResolution: Duration { .zero }

    func sleep(until deadline: YieldingClock.Instant, tolerance: Duration?) async throws {
        asked.withLock { $0.append(deadline.offset) }
        try Task.checkCancellation()
        await Task.yield()
    }
}
