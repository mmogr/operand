import EngineInterface
import ExpressionCore
import TestSupport
import Testing
import Worksheet

/// Undo and redo over whole worksheet values: every change, a gesture as
/// one step, and results given back as they were.
@Suite(.timeLimit(.minutes(1)))
struct UndoTests {
    @Test func everyKindOfChangeIsUndoneAndRedone() async throws {
        let start = try await Worksheet().typing("1", #"["define","x",2]"#, #"["add","x",1]"#)
            .applying(.insertSection(title: "B", index: 1)).typing("4", #""t""#)
        let ids = start.lines.map(\.id)
        let plottable = ids[4]
        let (first, second) = (start.sections[0].id, start.sections[1].id)
        let changes: [Change] = [
            .insertLine(try Typed.tree("5"), origin: nil, section: first, index: 1),
            .insertLine(
                try Typed.tree("5"), origin: Origin(operation: .factor, arguments: [], source: ids[0]), section: second,
                index: 0),
            .editLine(ids[1], try Typed.tree(#"["define","x",3]"#)),
            .removeLine(ids[1]),
            .clear,
            .moveLine(ids[2], section: second, index: 1),
            .insertSection(title: "C", index: 0),
            .retitleSection(first, title: "A"),
            .removeSection(first),
            .removeSection(second),
            .plotLine(plottable),
            .slide(ids[1], try #require(PlainNumber(text: "0.5"))),
            .setRange(ids[1], try SliderRange(from: "0", to: "5")),
        ]
        for change in changes {
            let before = History(start)
            let after = try before.applying(change)
            let undone = try #require(after.undone(), "\(change)")
            #expect(undone.present.sections == start.sections, "\(change)")
            #expect(!undone.canUndo && undone.canRedo, "\(change)")
            let redone = try #require(undone.redone(), "\(change)")
            #expect(redone.present.sections == after.present.sections, "\(change)")
            #expect(redone.canUndo && !redone.canRedo, "\(change)")
        }
    }

    @Test func fiftyChangesWithOneGestureAreUndoneInOneStep() async throws {
        let typed = try await Worksheet().typing(#"["define","x",0]"#, #"["mul","x",2]"#)
        var history = History(typed)
        let drag = Gesture(1)
        for value in 1...50 {
            history = try history.applying(
                .editLine(typed.lines[0].id, try Typed.tree(#"["define","x",\#(value)]"#)), gesture: drag)
        }
        #expect(await history.present.settled.lines[1].state == (try VariableTests.number(#"["mul",50,2]"#)))
        let undone = try #require(history.undone())
        #expect(undone.present.sections == typed.sections)
        #expect(!undone.canUndo)
    }

    @Test func onlyChangesWithTheSameGestureOneAfterAnotherShareAStep() async throws {
        let typed = try await Worksheet().typing("1")
        let id = typed.lines[0].id
        var history = History(typed)
        for (value, gesture) in [(2, 1), (3, 1), (4, 2), (5, 1), (6, nil), (7, nil)] {
            history = try history.applying(
                .editLine(id, try Typed.tree("\(value)")), gesture: gesture.map(Gesture.init))
        }
        var shown: [Structure] = []
        while let undone = history.undone() {
            history = undone
            shown.append(try history.present.lines[0].expression.read())
        }
        #expect(shown == (try ["6", "5", "4", "3", "1"].map(Typed.structure)))
        // After an undo, a change with the gesture before it starts a step of its own.
        let undoneOnce = try #require(
            try History(typed).applying(.editLine(id, try Typed.tree("2")), gesture: Gesture(1)).undone())
        let again = try undoneOnce.applying(.editLine(id, try Typed.tree("3")), gesture: Gesture(1))
        #expect(try #require(again.undone()).present.sections == typed.sections)
    }

    @Test func aDragThatEndsWhereItBeganMakesNoStep() async throws {
        let typed = try await Worksheet().typing("1")
        let id = typed.lines[0].id
        let history = try History(typed).applying(.editLine(id, try Typed.tree("2")), gesture: Gesture(1))
            .applying(.editLine(id, try Typed.tree("1")), gesture: Gesture(1))
        #expect(!history.canUndo)
        #expect(try History(typed).applying(.editLine(id, try Typed.tree("1"))) == History(typed))
    }

    @Test func aChangeAfterAnUndoLetsTheStepsUndoneGoAndARefusedChangeMakesNoStep() async throws {
        let typed = try await Worksheet().typing("1")
        let id = typed.lines[0].id
        let history = try History(typed).applying(.editLine(id, try Typed.tree("2")))
        let branched = try #require(history.undone()).applying(.editLine(id, try Typed.tree("3")))
        #expect(!branched.canRedo)
        #expect(throws: ChangeRefusal.noSuchLine(LineID(99))) { try branched.applying(.removeLine(LineID(99))) }
    }

    @Test func atMostTwoHundredStepsAreKept() async throws {
        let typed = try await Worksheet().typing("0")
        var history = History(typed)
        for value in 1...250 {
            history = try history.applying(.editLine(typed.lines[0].id, try Typed.tree("\(value)")))
        }
        var count = 0
        while let undone = history.undone() {
            history = undone
            count += 1
        }
        #expect(count == History.maximumSteps)
        #expect(try history.present.lines[0].expression.read() == (try Typed.structure("50")))
    }

    @Test func undoGivesBackResultsAsTheyWereWithoutAskingTheEngineAgain() async throws {
        let (two, three) = (try RecalculationTests.ask(#"["sqrt",2]"#), try RecalculationTests.ask(#"["sqrt",3]"#))
        let engine = ScriptedEngine(script: [
            two: .result(try RecalculationTests.result(#"["sqrt",2]"#)),
            three: .result(try RecalculationTests.result(#"["sqrt",3]"#)),
        ])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(#"["define","a",["sqrt",2]]"#, #"["add","a",1]"#)
        let first = await Settling.settle(History(typed), recalculation)
        let id = typed.lines[0].id
        let changed = try first.applying(.editLine(id, try Typed.tree(#"["define","a",["sqrt",3]]"#)))
        let second = await Settling.settle(changed, recalculation)
        #expect(
            second.present.lines[0].state
                == .answered(.result(try RecalculationTests.result(#"["sqrt",3]"#)), for: three))
        let asked = await engine.events.count
        let undone = try #require(second.undone())
        #expect(undone.present.sections == first.present.sections)
        #expect(undone.present.asking.isEmpty)
        #expect(await recalculation.follow(undone.present).isEmpty)
        let redone = try #require(undone.redone())
        #expect(redone.present.sections == second.present.sections)
        #expect(await recalculation.follow(redone.present).isEmpty)
        #expect(await engine.events.count == asked)
    }

    @Test func aLineThatWasWaitingWhenItsStateWasLeftIsAskedAgainOnUndo() async throws {
        let two = try RecalculationTests.ask(#"["sqrt",2]"#)
        let engine = ScriptedEngine(script: [two: .held(.result(try RecalculationTests.result(#"["sqrt",2]"#)))])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(#"["define","a",["sqrt",2]]"#)
        let asked = await recalculation.follow(typed)
        let history = try History(typed).applying(.removeLine(typed.lines[0].id))
        #expect(await recalculation.follow(history.present).isEmpty)
        #expect(await recalculation.answer(to: asked[0]) == nil)
        let undone = try #require(history.undone())
        #expect(undone.present.lines[0].state == .waiting(two))
        let again = await recalculation.follow(undone.present)
        #expect(again.map(\.request) == [two])
        await engine.release(two)
        let reply = try #require(await recalculation.answer(to: again[0]))
        let answered = undone.answering(again[0].line, two, with: reply)
        #expect(
            answered.present.lines[0].state
                == .answered(.result(try RecalculationTests.result(#"["sqrt",2]"#)), for: two))
        #expect(answered.canRedo && answered.canUndo == undone.canUndo)
    }

    @Test func noIdentityIsGivenAgainAfterAnUndo() async throws {
        let typed = try await Worksheet().typing("1")
        let section = typed.sections[0].id
        let inserted = try History(typed).applying(
            .insertLine(try Typed.tree("2"), origin: nil, section: section, index: 1))
        let undone = try #require(inserted.undone())
        let again = try undone.applying(.insertLine(try Typed.tree("3"), origin: nil, section: section, index: 1))
        #expect(again.present.lines[1].id != inserted.present.lines[1].id)
    }

    @Test func aStepIsCountedWhenItIsMadeAndNotWhenAChangeJoinsOneOrIsUndone() async throws {
        let typed = try await Worksheet().typing("1")
        let id = typed.lines[0].id
        var history = History(typed)
        #expect(history.stepsMade == 0 && history.depth == 0)
        history = try history.applying(.editLine(id, try Typed.tree("2")), gesture: Gesture(1))
        history = try history.applying(.editLine(id, try Typed.tree("3")), gesture: Gesture(1))
        #expect(history.stepsMade == 1 && history.depth == 1)
        history = try history.applying(.editLine(id, try Typed.tree("3")))
        #expect(history.stepsMade == 1)
        history = try #require(history.undone())
        #expect(history.stepsMade == 1 && history.depth == 0)
        history = try #require(history.redone())
        history = try history.applying(.editLine(id, try Typed.tree("4")))
        #expect(history.stepsMade == 2 && history.depth == 2)
    }
}
