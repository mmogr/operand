import EngineInterface
import TestSupport
import Testing

@testable import Worksheet

/// A cancel of what a line waits for: the line shows no value and asks
/// nothing while it asks the same, the engine stops, a reply that comes
/// anyway is set aside, and no step is made.
@Suite(.timeLimit(.minutes(1)))
struct StoppingTests {
    private static let root = #"["define","a",["sqrt",2]]"#

    @Test func aStoppedLineAsksNothingTheEngineStopsAndALateReplyIsSetAside() async throws {
        let asked = try RecalculationTests.ask(#"["sqrt",2]"#)
        let engine = ScriptedEngine(script: [asked: .held(.result(try RecalculationTests.result(#"["sqrt",2]"#)))])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(Self.root, #"["add","a",1]"#)
        let started = await recalculation.follow(typed)
        await engine.wait(for: .began(asked))
        let stopped = typed.stopping(typed.lines[0].id, asked)
        #expect(stopped.lines[0].state == .stopped(asked))
        #expect(stopped.lines[0].state.sentence == "This was cancelled. Change it to work it out again.")
        #expect(stopped.lines[1].state == .refused(.inputFailed(try VariableTests.name("a"))))
        #expect(stopped.asking.isEmpty)
        #expect(await recalculation.follow(stopped).isEmpty)
        #expect(await recalculation.answer(to: started[0]) == nil)
        await engine.wait(for: .stopped(asked))
        let late = stopped.answering(typed.lines[0].id, asked, with: .result(try RecalculationTests.result("2")))
        #expect(late == stopped)
    }

    @Test func aStoppedLineStaysStoppedWhileItAsksTheSameAndAnEditAsksAgain() async throws {
        let asked = try RecalculationTests.ask(#"["sqrt",2]"#)
        let typed = try await Worksheet().typing(Self.root)
        let id = typed.lines[0].id
        let stopped = typed.stopping(id, asked)
        let elsewhere = try await stopped.typing("7")
        #expect(elsewhere.lines[0].state == .stopped(asked))
        let edited = try elsewhere.applying(.editLine(id, try Typed.tree(#"["define","a",["sqrt",3]]"#)))
        #expect(edited.lines[0].state == .waiting(try RecalculationTests.ask(#"["sqrt",3]"#)))
        let back = try edited.applying(.editLine(id, try Typed.tree(Self.root)))
        #expect(back.lines[0].state == .waiting(asked))
    }

    @Test func aLineThatNoLongerWaitsForTheRequestIsNotStopped() async throws {
        let asked = try RecalculationTests.ask(#"["sqrt",2]"#)
        let typed = try await Worksheet().typing(Self.root, #"["div",1,3]"#)
        #expect(typed.stopping(typed.lines[0].id, try RecalculationTests.ask(#"["sqrt",3]"#)) == typed)
        #expect(typed.stopping(typed.lines[1].id, asked) == typed)
        #expect(typed.stopping(LineID(99), asked) == typed)
    }

    @Test func aCancelMakesNoStepAndUndoGivesBackTheWorksheetBeforeTheLatestStep() async throws {
        let asked = try RecalculationTests.ask(#"["sqrt",2]"#)
        let start = History(try await Worksheet().typing("1"))
        let history = try start.applying(.editLine(start.present.lines[0].id, try Typed.tree(Self.root)))
        let stopped = history.stopping(history.present.lines[0].id, asked)
        #expect(stopped.present.lines[0].state == .stopped(asked))
        #expect(stopped.canUndo == history.canUndo && !stopped.canRedo)
        let undone = try #require(stopped.undone())
        #expect(undone.present.sections == start.present.sections)
        let redone = try #require(undone.redone())
        #expect(redone.present.lines[0].state == .stopped(asked))
    }
}
