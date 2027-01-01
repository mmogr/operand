import EngineHost
import EngineInterface
import TestSupport
import Testing

/// The hosted engine's loading, its state, and what it says for each reply
/// it can be given, over a scripted interpreter.
@Suite(.timeLimit(.minutes(1)))
struct HostedEngineTests {
    static let example = ExampleRequest.all[0]

    static func engine(_ interpreter: ScriptedInterpreter) -> HostedEngine {
        HostedEngine(interpreter, clock: YieldingClock())
    }

    @Test func itLoadsOnceAndItsStateIsSeenAtEachChange() async throws {
        let interpreter = ScriptedInterpreter(holdsStart: true)
        let engine = Self.engine(interpreter)
        var states = await engine.states().makeAsyncIterator()
        #expect(await states.next() == .loading)
        await engine.load()
        await engine.load()
        try await eventually { interpreter.holdsStart }
        interpreter.finishStarting()
        #expect(await states.next() == .ready)
        await engine.load()
        #expect(interpreter.events == [.started])
    }

    @Test func aFailedLoadIsSaidAndNoRequestIsSent() async throws {
        let interpreter = ScriptedInterpreter(startFails: true)
        let engine = Self.engine(interpreter)
        await #expect(throws: EngineError.failed(.engineDidNotLoad)) {
            try await engine.calculate(Self.example.request)
        }
        #expect(await engine.state == .failed(.engineDidNotLoad))
        #expect(interpreter.events == [.started])
    }

    @Test func aRequestMadeBeforeTheEngineIsLoadedLoadsItAndWaits() async throws {
        let interpreter = ScriptedInterpreter(script: ScriptedInterpreter.examples, holdsStart: true)
        let engine = Self.engine(interpreter)
        let calculation = Task { try await engine.calculate(Self.example.request) }
        try await eventually { interpreter.holdsStart }
        #expect(await engine.state == .loading)
        interpreter.finishStarting()
        #expect(try await calculation.outcome == Self.example.result)
        #expect(interpreter.events == [.started, .sent(ScriptedInterpreter.encoded(Self.example.request)), .settled])
    }

    @Test func aRequestCancelledWhileTheEngineLoadsSendsNothing() async throws {
        let interpreter = ScriptedInterpreter(script: ScriptedInterpreter.examples, holdsStart: true)
        let engine = Self.engine(interpreter)
        let calculation = Task { try await engine.calculate(Self.example.request) }
        try await eventually { interpreter.holdsStart }
        calculation.cancel()
        await #expect(throws: EngineError.cancelled) { try await calculation.outcome }
        interpreter.finishStarting()
        try await eventually { await engine.state != .loading }
        #expect(interpreter.events == [.started])
    }

    @Test func aRequestCancelledBeforeItIsSentSendsNothing() async throws {
        let interpreter = ScriptedInterpreter(script: ScriptedInterpreter.examples)
        let engine = Self.engine(interpreter)
        await engine.load()
        try await eventually { await engine.state != .loading }
        let calculation = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await engine.calculate(Self.example.request)
        }
        await #expect(throws: EngineError.cancelled) { try await calculation.outcome }
        #expect(interpreter.events == [.started])
    }

    @Test func aFailureTheBridgeNamesIsItsSentenceAndAnyOtherReplyIsTheGeneralOne() async throws {
        let request = Self.example.request
        let replies: [([UInt8], Sentence)] = [
            (Array(#"{"version":6,"failed":"cannot-solve"}"#.utf8), .cannotSolve),
            (Array(#"{"version":6,"failed":"Traceback (most recent call last)"}"#.utf8), .couldNotDoThis),
            (Array("not the encoded form".utf8), .couldNotDoThis),
            (Array(repeating: UInt8(ascii: " "), count: EngineCoding.maximumEncodedBytes + 1), .couldNotDoThis),
            ([], .couldNotDoThis),
        ]
        for (bytes, sentence) in replies {
            let interpreter = ScriptedInterpreter(script: [ScriptedInterpreter.encoded(request): .bytes(bytes)])
            await #expect(throws: EngineError.failed(sentence)) {
                try await Self.engine(interpreter).calculate(request)
            }
            #expect(!interpreter.events.contains(.restored))
        }
    }

    /// What says a thing in another way than the one there is, or answers something
    /// else, is no answer, and the person is told so: never part of one.
    @Test func aReplyThatDoesNotAnswerWhatWasAskedIsTheGeneralSentenceAndOneThatDoesIsGivenWhole() async throws {
        func calculated(_ example: ReplyCases.Case) async throws -> EngineResult {
            let interpreter = ScriptedInterpreter(script: [example.request: .bytes(example.reply)])
            return try await Self.engine(interpreter).calculate(try EngineRequest(encoded: example.request))
        }
        for example in ReplyCases.refused {
            await #expect(throws: EngineError.failed(.couldNotDoThis), "\(example.name)") {
                try await calculated(example)
            }
        }
        for example in ReplyCases.held {
            let result = try await calculated(example)
            #expect(try EngineReply.result(result).encoded() == example.reply, "\(example.name)")
        }
    }

    @Test func aCallThatFailsOrIsInterruptedWithNoCancelIsRestoredAndSaidAsTheGeneralSentence() async throws {
        let request = Self.example.request
        let failing = ScriptedInterpreter(script: [ScriptedInterpreter.encoded(request): .failure])
        await #expect(throws: EngineError.failed(.couldNotDoThis)) { try await Self.engine(failing).calculate(request) }
        #expect(failing.events == [.started, .sent(ScriptedInterpreter.encoded(request)), .settled, .restored])
        let interrupted = ScriptedInterpreter(script: ScriptedInterpreter.examples)
        interrupted.interrupt()
        await #expect(throws: EngineError.failed(.couldNotDoThis)) {
            try await Self.engine(interrupted).calculate(request)
        }
        #expect(
            interrupted.events == [
                .pending, .started, .sent(ScriptedInterpreter.encoded(request)), .interrupted, .settled, .restored,
            ])
    }

    @available(macOS 26, *)
    @Test func itSendsOneCallAtATimeWhoeverCallsIt() async throws {
        let interpreter = ScriptedInterpreter.answeringExamples()
        // The first interrupt stops the call. On a clock that moves by itself
        // the limit could pass before the call's task has its turn to end, and
        // the request that waits would be refused.
        let engine = HostedEngine(interpreter, clock: StoppedClock())
        let endless = EngineUnderTest.endlessRequest
        let held = Task { try await engine.calculate(endless) }
        try await eventually { interpreter.holdsACall }
        let next = await engine.waiting(for: Self.example.request)
        let request = ScriptedInterpreter.encoded(Self.example.request)
        #expect(!interpreter.events.contains(.sent(request)))
        held.cancel()
        await #expect(throws: EngineError.cancelled) { try await held.outcome }
        #expect(try await next.outcome == Self.example.result)
        let events = interpreter.events.filter { $0 != .pending }
        let sent = try #require(events.firstIndex(of: .sent(request)))
        #expect(Array(events[..<sent].suffix(3)) == [.interrupted, .settled, .restored])
        #expect(events[sent...].allSatisfy { $0 == .sent(request) || $0 == .settled })
    }

    @available(macOS 26, *)
    @Test func aRequestWaitingWhenTheStateCannotBeRestoredIsNotSent() async throws {
        let interpreter = ScriptedInterpreter(script: ScriptedInterpreter.examples, restoreFails: true)
        let engine = Self.engine(interpreter)
        let held = Task { try await engine.calculate(EngineUnderTest.endlessRequest) }
        try await eventually { interpreter.holdsACall }
        let waiting = await engine.waiting(for: Self.example.request)
        // The held call stops with no cancel, and its state cannot be put back.
        interpreter.interrupt()
        await #expect(throws: EngineError.failed(.couldNotDoThis)) { try await held.outcome }
        await #expect(throws: EngineError.failed(.couldNotDoThis)) { try await waiting.outcome }
        #expect(await engine.state == .failed(.couldNotDoThis))
        #expect(!interpreter.events.contains(.sent(ScriptedInterpreter.encoded(Self.example.request))))
    }

    @Test func anEngineWhoseStateCannotBeRestoredSaysSoForEveryRequestAfter() async throws {
        let request = Self.example.request
        var script = ScriptedInterpreter.examples
        script[ScriptedInterpreter.encoded(request)] = .failure
        let interpreter = ScriptedInterpreter(script: script, restoreFails: true)
        let engine = Self.engine(interpreter)
        await #expect(throws: EngineError.failed(.couldNotDoThis)) { try await engine.calculate(request) }
        #expect(await engine.state == .failed(.couldNotDoThis))
        let next = ExampleRequest.all[1].request
        await #expect(throws: EngineError.failed(.couldNotDoThis)) { try await engine.calculate(next) }
        #expect(!interpreter.events.contains(.sent(ScriptedInterpreter.encoded(next))))
    }
}
