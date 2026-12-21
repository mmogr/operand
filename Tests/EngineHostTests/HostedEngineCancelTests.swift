import EngineHost
import EngineInterface
import TestSupport
import Testing

/// What the hosted engine does when a request is cancelled while its call
/// runs: it interrupts the call, again on each tick of its clock, settles
/// and restores the interpreter, and leaves the next request untouched.
@Suite(.timeLimit(.minutes(1)))
struct HostedEngineCancelTests {
    static let endless = EngineUnderTest.endlessRequest
    static let example = ExampleRequest.all[0]

    /// A loaded engine over `interpreter`, interrupting a cancelled call at
    /// most four times.
    static func engine(_ interpreter: ScriptedInterpreter) async throws -> HostedEngine {
        let engine = HostedEngine(
            interpreter, clock: YieldingClock(), interruptEvery: .milliseconds(50), interruptFor: .milliseconds(200))
        await engine.load()
        try await eventually { await engine.state != .loading }
        return engine
    }

    /// Cancels `calculation` once `interpreter` holds its call.
    static func cancel(_ calculation: Task<EngineResult, any Error>, in interpreter: ScriptedInterpreter) async throws {
        try await eventually { interpreter.holdsACall }
        calculation.cancel()
    }

    @Test func aCancelledCallIsInterruptedThenSettledAndRestoredAndTheNextIsUntouched() async throws {
        let interpreter = ScriptedInterpreter.answeringExamples()
        let engine = try await Self.engine(interpreter)
        let calculation = Task { try await engine.calculate(Self.endless) }
        try await Self.cancel(calculation, in: interpreter)
        await #expect(throws: EngineError.cancelled) { try await calculation.outcome }
        let afterCancel = interpreter.events.drop { $0 != .interrupted }
        #expect(afterCancel.first == .interrupted)
        #expect(Array(afterCancel.filter { $0 != .pending }) == [.interrupted, .settled, .restored])
        #expect(try await engine.calculate(Self.example.request) == Self.example.result)
        #expect(interpreter.events.suffix(2) == [.sent(ScriptedInterpreter.encoded(Self.example.request)), .settled])
    }

    @Test func anInterruptIsSentAgainOnEachTickUntilOneLands() async throws {
        var script = ScriptedInterpreter.examples
        script[ScriptedInterpreter.encoded(Self.endless)] = .untilInterrupted(ignoring: 2)
        let interpreter = ScriptedInterpreter(script: script)
        let engine = try await Self.engine(interpreter)
        let calculation = Task { try await engine.calculate(Self.endless) }
        try await Self.cancel(calculation, in: interpreter)
        await #expect(throws: EngineError.cancelled) { try await calculation.outcome }
        #expect(interpreter.events.filter { $0 == .ignored }.count == 2)
        #expect(interpreter.events.contains(.interrupted) && interpreter.events.contains(.restored))
        #expect(try await engine.calculate(Self.example.request) == Self.example.result)
    }

    @Test func aCallThatNeverStopsIsInterruptedUntilItEndsAndTheEngineIsBusyMeanwhile() async throws {
        let reply = (try? EngineReply.result(Self.example.result).encoded()) ?? []
        var script = ScriptedInterpreter.examples
        script[ScriptedInterpreter.encoded(Self.endless)] = .pastInterrupts(reply)
        let interpreter = ScriptedInterpreter(script: script)
        let engine = try await Self.engine(interpreter)
        let stuck = Task { try await engine.calculate(Self.endless) }
        try await eventually { interpreter.holdsACall }
        let waiting = Task { try await engine.calculate(Self.example.request) }
        for _ in 0..<100 { await Task.yield() }
        stuck.cancel()
        try await eventually { await engine.state == .failed(.engineBusy) }
        // Past the limit, a request waiting and a new one fail at once.
        await #expect(throws: EngineError.failed(.engineBusy)) { try await waiting.outcome }
        await #expect(throws: EngineError.failed(.engineBusy)) { try await engine.calculate(Self.example.request) }
        // Interrupts go on past the limit, for as long as the call runs.
        try await eventually { interpreter.events.filter { $0 == .ignored }.count >= 8 }
        interpreter.release(reply)
        await #expect(throws: EngineError.cancelled) { try await stuck.outcome }
        #expect(await engine.state == .ready)
        #expect(interpreter.events.suffix(1) == [.settled])
        #expect(try await engine.calculate(Self.example.request) == Self.example.result)
    }

    @Test func aSupersededCallIsInterruptedAndRestoredBeforeTheNewerIsSent() async throws {
        let interpreter = ScriptedInterpreter.answeringExamples()
        let queue = EngineQueue(try await Self.engine(interpreter))
        let owner = RequestOwner(1)
        let older = await queue.submit(Self.endless, for: owner)
        try await eventually { interpreter.holdsACall }
        let newer = await queue.submit(Self.example.request, for: owner)
        await #expect(throws: EngineError.superseded) { try await older.result }
        #expect(try await newer.result == Self.example.result)
        let events = interpreter.events.filter { $0 != .pending }
        let sent = try #require(events.firstIndex(of: .sent(ScriptedInterpreter.encoded(Self.example.request))))
        #expect(Array(events[..<sent].suffix(3)) == [.interrupted, .settled, .restored])
    }
}
