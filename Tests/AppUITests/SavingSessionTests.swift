import EngineInterface
import SwiftUI
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// The worksheet is given to its store as it changes, and the next launch,
/// a second session over what the store holds, draws the same lines with
/// their stored answers before the engine is asked anything. Against the
/// scripted engine and a store in memory.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SavingSessionTests {
    /// `x + 1`, which asks the engine, then `1 + 2`, which the native
    /// arithmetic works out.
    static let keys = ["x", "plus", "1", "execute", "1", "plus", "2"]

    static func request() throws -> EngineRequest {
        EngineRequest(operation: .simplify, expression: try SessionTests.structure(#"["add","x",1]"#), arguments: [])
    }

    static func result() throws -> EngineResult {
        EngineResult(EngineResult.Form(try SessionTests.structure(#"["add",1,"x"]"#)), check: .unchecked)
    }

    @Test func aRelaunchDrawsTheSameLinesWithTheirStoredAnswersBeforeTheEngineIsAsked() async throws {
        let engine = ScriptedEngine(script: [try Self.request(): .result(try Self.result())])
        let store = MemoryStore()
        let first = Session(.started, engine: engine, saving: store)
        first.start()
        for name in Self.keys { first.press(try LineTests.key(name)) }
        await first.settle()
        #expect(first.lines[0].state == .answered(.result(try Self.result()), for: try Self.request()))

        let later = ScriptedEngine()
        let second = Session(try await store.opening(), engine: later, saving: MemoryStore())
        #expect(second.lines.map(\.expression) == first.lines.map(\.expression))
        #expect(second.lines[0].state == first.lines[0].state)
        #expect(second.shown.form(of: second.lines[0]) == first.shown.form(of: first.lines[0]))
        #expect(second.editing == second.lines[1].id && second.editor.tree == second.lines[1].expression)
        await second.settle()
        #expect(await later.events.isEmpty)
        second.start()
        await second.settle()
        #expect(second.shown.form(of: second.lines[1]) == first.shown.form(of: first.lines[1]))
        #expect(await later.events.isEmpty)
    }

    @Test func aRelaunchWhileTheEngineLoadsSaysSoOfAWaitingLineAndAsksAStoppedLineAgain() async throws {
        let request = try Self.request()
        let store = MemoryStore()
        let first = Session(.started, engine: ScriptedEngine(state: .loading), saving: store)
        first.start()
        for name in ["x", "plus", "1"] { first.press(try LineTests.key(name)) }
        first.cancel(first.lines[0].id)
        await first.settle()
        #expect(first.lines[0].state == .stopped(request))

        let later = ScriptedEngine(state: .loading, script: [request: .result(try Self.result())])
        let clock = TestClock()
        let second = Session(try await store.opening(), engine: later, clock: clock, saving: MemoryStore())
        #expect(second.lines[0].state == .waiting(request))
        second.start()
        await clock.waitUntilBegun(2)
        await clock.move(by: LineProgress.delay)
        await WorkingSessionTests.until { second.progress(of: second.lines[0]) == .loading }
        await later.load(.ready)
        await second.settle()
        #expect(second.lines[0].state == .answered(.result(try Self.result()), for: request))
        #expect(await later.events.contains(.began(request)))
    }

    @Test func aWorksheetWithNoLineIsOpenedWithAnEmptyOne() async throws {
        let session = Session(Opening(Worksheet()), engine: ScriptedEngine(), saving: UnsavedWorksheet())
        #expect(session.lines.count == 1 && session.lines[0].expression == .empty)
        #expect(session.editing == session.lines[0].id && !session.canUndo)
    }

    @Test func whatIsSaidOfTheFileIsShownUntilDismissedAndOfSavingWhileItFails() async throws {
        let store = MemoryStore()
        let session = Session(Opening(.started, sentence: "Kept."), engine: ScriptedEngine(), saving: store)
        #expect(session.openingSentence == "Kept.")
        session.dismissOpeningSentence()
        #expect(session.openingSentence == nil)
        await store.say("Not saved.")
        while session.savingSentence != "Not saved." {
            try Task.checkCancellation()
            await Task.yield()
        }
        await store.say(nil)
        while session.savingSentence != nil {
            try Task.checkCancellation()
            await Task.yield()
        }
    }

    /// The view keeps the lines where they are on screen as the sentence comes
    /// above them and as it goes, so each is taken in through the session's
    /// `takingInSaving`, and nothing is where the store says what it said before.
    @Test func whatIsSaidOfSavingIsTakenInAsItComesAsItChangesAndAsItGoes() async throws {
        let store = MemoryStore()
        let session = Session(.started, engine: ScriptedEngine(), saving: store)
        var taken: [[String?]] = []
        session.takingInSaving = { change in
            let was = session.savingSentence
            change()
            taken.append([was, session.savingSentence])
        }
        for sentence in [nil, "Not saved.", "Not saved.", "Too long to save.", nil] {
            await store.say(sentence)
        }
        await WorkingSessionTests.until { taken.count == 3 }
        #expect(taken == [[nil, "Not saved."], ["Not saved.", "Too long to save."], ["Too long to save.", nil]])
        #expect(session.savingSentence == nil)
    }

    @Test func saveNowReachesTheStoreAfterTheChangesBeforeIt() async throws {
        let store = MemoryStore()
        let session = Session(.started, engine: ScriptedEngine(), saving: store)
        session.press(try LineTests.key("7"))
        session.saveNow()
        await session.settle()
        #expect(await store.savedNow == 1)
        #expect(
            try await store.opening().worksheet.sections.flatMap(\.lines).map(\.expression) == [session.editor.tree])
    }

    @Test func theScreenRendersWithASentenceAboutItsFile() async throws {
        let session = Session(
            Opening(.started, sentence: "This worksheet's file is damaged, so it is not opened."),
            engine: ScriptedEngine(), saving: UnsavedWorksheet())
        let renderer = ImageRenderer(content: WorksheetView(session: session).frame(width: 390, height: 844))
        #expect(renderer.cgImage != nil)
    }
}
