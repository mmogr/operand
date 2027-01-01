import EngineInterface
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A line that takes time shows that it waits once it has for 300 ms, measured on a
/// test clock, and Cancel leaves it as it was typed, with no answer landing after;
/// while the engine loads, that is what a line that needs it waits for, and it is
/// said in words once it has for 5 s. Against the scripted engine, set to hold its reply.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct WorkingSessionTests {
    /// `x + 1`, which asks the engine.
    static let keys = ["x", "plus", "1"]

    static func request() throws -> EngineRequest {
        EngineRequest(operation: .simplify, expression: try SessionTests.structure(#"["add","x",1]"#), arguments: [])
    }

    static func result() throws -> EngineResult {
        EngineResult(EngineResult.Form(try SessionTests.structure(#"["add",1,"x"]"#)), check: .unchecked)
    }

    /// Returns once `condition` holds; a test's time limit ends a wait that
    /// never does.
    static func until(_ condition: () -> Bool) async {
        while !condition() { await Task.yield() }
    }

    @Test func aSlowLineShowsItIsWorkingAfterTheDelayAndCancelLeavesItAsTyped() async throws {
        let request = try Self.request()
        let engine = ScriptedEngine(script: [request: .heldPastCancel(.result(try Self.result()))])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        await Self.until { session.engineState == .ready }
        for name in Self.keys { session.press(try LineTests.key(name)) }
        await engine.wait(for: .began(request))
        await clock.waitUntilBegun(1)
        await clock.waitUntilSleeping(1)
        #expect(session.progress(of: session.lines[0]) == nil)
        await clock.move(by: .milliseconds(299))
        #expect(session.progress(of: session.lines[0]) == nil)
        await clock.move(by: .milliseconds(1))
        await Self.until { session.progress(of: session.lines[0]) == .working }
        let typed = session.lines[0].expression
        let couldUndo = session.canUndo
        session.cancel(session.lines[0].id)
        #expect(session.progress(of: session.lines[0]) == nil)
        await engine.release(request)
        await session.settle()
        #expect(session.lines[0].state == .stopped(request))
        #expect(session.lines[0].state.sentence == "This was cancelled. Change it to work it out again.")
        #expect(session.lines[0].expression == typed && session.editor.tree == typed)
        #expect(session.shown.form(of: session.lines[0]) == nil)
        #expect(session.canUndo == couldUndo && !session.canRedo)
        #expect(await engine.events.filter { $0 == .began(request) }.count == 1)
        await clock.waitUntilSleeping(0)
    }

    /// Each can make its row another height, so the lines scrolled by hand are kept
    /// in their places at each.
    @Test func whatALineShowsUntilItsAnswerComesIsTakenInAsTheAnswerIs() async throws {
        let request = try Self.request()
        let engine = ScriptedEngine(state: .loading, script: [request: .held(.result(try Self.result()))])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        for name in Self.keys { session.press(try LineTests.key(name)) }
        await clock.waitUntilSleeping(1)
        var shown: [LineProgress?] = [nil]
        session.takingIn = { change in
            change()
            // The session is told that the engine loads, too, which changes nothing.
            let now = session.progress(of: session.lines[0])
            if now != shown.last { shown.append(now) }
        }
        await clock.move(by: LineProgress.delay)
        await Self.until { session.progress(of: session.lines[0]) == .loading }
        await engine.load(.ready)
        await Self.until { session.engineState == .ready }
        await engine.wait(for: .began(request))
        await engine.release(request)
        await session.settle()
        #expect(shown == [nil, .loading, .working, nil])
    }

    @Test func aLineAnsweredWithinTheDelayNeverShowsItIsWorking() async throws {
        let request = try Self.request()
        let engine = ScriptedEngine(script: [request: .held(.result(try Self.result()))])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        await Self.until { session.engineState == .ready }
        for name in Self.keys { session.press(try LineTests.key(name)) }
        await clock.waitUntilSleeping(1)
        await clock.move(by: .milliseconds(299))
        await engine.release(request)
        await session.settle()
        await clock.waitUntilSleeping(0)
        await clock.move(by: .milliseconds(1))
        #expect(session.progress(of: session.lines[0]) == nil)
        #expect(session.lines[0].state == .answered(.result(try Self.result()), for: request))
    }

    @Test func whileTheEngineLoadsALineThatNeedsItSaysSoAndArithmeticIsWorkedOut() async throws {
        let request = try Self.request()
        let engine = ScriptedEngine(state: .loading, script: [request: .result(try Self.result())])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        for name in Self.keys + ["execute", "1", "plus", "2"] { session.press(try LineTests.key(name)) }
        await Self.until { session.lines[1].state.sentence == nil && session.shown.form(of: session.lines[1]) != nil }
        #expect(session.progress(of: session.lines[0]) == nil)
        await clock.waitUntilSleeping(1)
        await clock.move(by: LineProgress.delay)
        await Self.until { session.progress(of: session.lines[0]) == .loading }
        #expect(session.progress(of: session.lines[0])?.sentence == "Getting ready to work this out.")
        #expect(session.progress(of: session.lines[1]) == nil)
        await engine.load(.ready)
        await session.settle()
        await Self.until { session.engineState == .ready }
        #expect(session.progress(of: session.lines[0]) == nil)
        #expect(session.lines[0].state == .answered(.result(try Self.result()), for: request))
    }

    @Test func aLineCancelledWhileTheEngineLoadsIsNeverAsked() async throws {
        let request = try Self.request()
        let engine = ScriptedEngine(state: .loading, script: [request: .result(try Self.result())])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        for name in Self.keys { session.press(try LineTests.key(name)) }
        await clock.waitUntilSleeping(1)
        await clock.move(by: LineProgress.delay)
        await Self.until { session.progress(of: session.lines[0]) == .loading }
        session.cancel(session.lines[0].id)
        await session.settle()
        await engine.load(.ready)
        await session.settle()
        #expect(session.lines[0].state == .stopped(request))
        #expect(await engine.events.isEmpty)
    }

    /// The marks have no words, so a load that goes on is told of over the lines,
    /// while a line waits for it.
    @Test func aLoadOfFiveSecondsIsSaidInWordsUntilItEndsOrNoLineWaitsForIt() async throws {
        let engine = ScriptedEngine(state: .loading, script: [try Self.request(): .result(try Self.result())])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        session.start()
        for name in Self.keys { session.press(try LineTests.key(name)) }
        await clock.waitUntilBegun(2)
        await clock.waitUntilSleeping(2)
        await clock.move(by: .milliseconds(4999))
        await Self.until { session.progress(of: session.lines[0]) == .loading }
        #expect(session.loadingSentence == nil)
        await clock.move(by: .milliseconds(1))
        await Self.until { session.loadIsLong }
        #expect(session.loadingSentence == "Getting ready to work this out.")
        session.cancel(session.lines[0].id)
        #expect(session.loadingSentence == nil)
        for name in ["backspace", "1"] { session.press(try LineTests.key(name)) }
        await clock.waitUntilSleeping(1)
        await clock.move(by: LineProgress.delay)
        await Self.until { session.loadingSentence != nil }
        await engine.load(.ready)
        await Self.until { session.engineState == .ready }
        #expect(session.loadingSentence == nil)
        await session.settle()
    }

    @Test func aLoadThatEndsSoonerIsNotMeasuredFurther() async throws {
        let (engine, clock) = (ScriptedEngine(state: .loading), TestClock())
        let session = Session(engine: engine, clock: clock)
        session.start()
        await clock.waitUntilSleeping(1)
        await engine.load(.failed(.engineDidNotLoad))
        await clock.waitUntilSleeping(0)
        #expect(!session.loadIsLong)
    }

    @Test func theScreenRendersWithALineThatIsWorking() async throws {
        let request = try Self.request()
        let engine = ScriptedEngine(script: [request: .held(.result(try Self.result()))])
        let clock = TestClock()
        let session = Session(engine: engine, clock: clock)
        await Self.until { session.engineState == .ready }
        for name in Self.keys { session.press(try LineTests.key(name)) }
        await clock.waitUntilSleeping(1)
        await clock.move(by: LineProgress.delay)
        await Self.until { session.progress(of: session.lines[0]) == .working }
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
        session.cancel(session.lines[0].id)
        await session.settle()
    }
}
