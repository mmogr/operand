import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// A change is worked out down the lines that depend on it, through the
/// engine protocol, against the scripted engine; a newer request for a line
/// supersedes the older, and a reply to what a line no longer asks is set
/// aside.
@Suite(.timeLimit(.minutes(1)))
struct RecalculationTests {
    /// `a := √2`, `b := a + 1`, `c := b × 2`, each needing the engine.
    private static let chain = [
        #"["define","a",["sqrt",2]]"#, #"["define","b",["add","a",1]]"#, #"["define","c",["mul","b",2]]"#,
    ]

    @Test func aChainOfThreeIsWorkedOutInOrderEachLineOnceTheLineAboveHasItsValue() async throws {
        let (first, second, third) = (
            try Self.ask(#"["sqrt",2]"#), try Self.ask(#"["add",["sqrt",2],1]"#),
            try Self.ask(#"["mul",["add",1,["sqrt",2]],2]"#)
        )
        let engine = ScriptedEngine(script: [
            first: .result(try Self.result(#"["sqrt",2]"#)), second: .result(try Self.result(#"["add",1,["sqrt",2]]"#)),
            third: .result(try Self.result(#"["add",2,["mul",2,["sqrt",2]]]"#)),
        ])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(Self.chain[0], Self.chain[1], Self.chain[2])
        #expect(
            typed.lines.map(\.state) == [
                .waiting(first), .waitingForInput(try VariableTests.name("a")),
                .waitingForInput(try VariableTests.name("b")),
            ])
        let settled = await Self.settle(typed, recalculation)
        #expect(await engine.events == [first, second, third].flatMap { [.began($0), .ended($0)] })
        #expect(
            settled.lines[2].state
                == .answered(.result(try Self.result(#"["add",2,["mul",2,["sqrt",2]]]"#)), for: third))
    }

    @Test func aFailedMiddleLineSaysSoAndTheLineBelowItSaysWhichInputFailed() async throws {
        let (first, second) = (try Self.ask(#"["sqrt",2]"#), try Self.ask(#"["add",["sqrt",2],1]"#))
        let engine = ScriptedEngine(script: [
            first: .result(try Self.result(#"["sqrt",2]"#)), second: .failure(.notDefined),
        ])
        let settled = await Self.settle(
            try Worksheet().typing(Self.chain[0], Self.chain[1], Self.chain[2]), Recalculation(EngineQueue(engine)))
        #expect(settled.lines[1].state == .answered(.failed(.notDefined), for: second))
        #expect(settled.lines[1].state.sentence == "This is not defined.")
        #expect(settled.lines[2].state == .refused(.inputFailed(try VariableTests.name("b"))))
        #expect(settled.lines[2].state.sentence == "The line above that defines b has no value.")
    }

    @Test func aLineChangedWhileTheEngineWorksSupersedesWhatItAskedAndShowsNoEarlierValue() async throws {
        let (two, three) = (try Self.ask(#"["sqrt",2]"#), try Self.ask(#"["sqrt",3]"#))
        let engine = ScriptedEngine(script: [
            two: .held(.result(try Self.result(#"["sqrt",2]"#))), three: .result(try Self.result(#"["sqrt",3]"#)),
        ])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(Self.chain[0])
        let first = await recalculation.follow(typed)
        await engine.wait(for: .began(two))
        let edited = try typed.applying(.editLine(typed.lines[0].id, try Typed.tree(#"["define","a",["sqrt",3]]"#)))
        #expect(edited.lines[0].state == .waiting(three))
        let second = await recalculation.follow(edited)
        #expect(await recalculation.answer(to: first[0]) == nil)
        #expect(second.map(\.request) == [three])
        #expect(await engine.events.prefix(2) == [.began(two), .stopped(two)])
        let late = edited.answering(first[0].line, two, with: .result(try Self.result(#"["sqrt",2]"#)))
        #expect(late == edited)
        let reply = try #require(await recalculation.answer(to: second[0]))
        #expect(
            edited.answering(second[0].line, three, with: reply).lines[0].state
                == .answered(.result(try Self.result(#"["sqrt",3]"#)), for: three))
    }

    @Test func aRemovedLineHasItsRequestCancelledAndALateReplyIsSetAside() async throws {
        let two = try Self.ask(#"["sqrt",2]"#)
        let engine = ScriptedEngine(script: [two: .heldPastCancel(.result(try Self.result(#"["sqrt",2]"#)))])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(Self.chain[0], "1")
        let asked = await recalculation.follow(typed)
        await engine.wait(for: .began(two))
        let removed = try typed.applying(.removeLine(typed.lines[0].id))
        #expect(await recalculation.follow(removed).isEmpty)
        await engine.release(two)
        #expect(await recalculation.answer(to: asked[0]) == nil)
        #expect(removed.answering(asked[0].line, two, with: .result(try Self.result(#"["sqrt",2]"#))) == removed)
    }

    @Test func aRequestThatEndsWithNoReplyWhileItsLineWaitsIsAskedAgain() async throws {
        let two = try Self.ask(#"["sqrt",2]"#)
        let engine = ScriptedEngine(script: [two: .held(.result(try Self.result(#"["sqrt",2]"#)))])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(Self.chain[0])
        let asked = await recalculation.follow(typed)
        await engine.wait(for: .began(two))
        let awaiting = Task { await recalculation.answer(to: asked[0]) }
        awaiting.cancel()
        #expect(await awaiting.value == nil)
        #expect(typed.lines[0].state == .waiting(two))
        let again = await recalculation.follow(typed)
        #expect(again.map(\.request) == [two])
        await engine.release(two)
        #expect(await recalculation.answer(to: again[0]) == .result(try Self.result(#"["sqrt",2]"#)))
    }

    @Test func aWaitingLineOfTheNativeShapeIsWorkedOutNativelyAndNeverAskedOfTheEngine() async throws {
        let four = try Self.ask(#"["sqrt",4]"#)
        let engine = ScriptedEngine(script: [four: .result(try Self.result("2"))])
        let recalculation = Recalculation(EngineQueue(engine))
        let typed = try await Worksheet().typing(#"["define","a",["sqrt",4]]"#, #"["add","a",["div",1,2]]"#)
        let settled = await Self.settle(typed, recalculation)
        #expect(settled.lines[1].state == (try VariableTests.number(#"["add",2,["div",1,2]]"#)))
        #expect(await engine.events == [.began(four), .ended(four)])
    }

    @Test func whatTheNativeArithmeticAnswersIsNeverAskedAndAChangeElsewhereAsksNothingAgain() async throws {
        let engine = ScriptedEngine(script: [try Self.ask(#"["sqrt",2]"#): .result(try Self.result(#"["sqrt",2]"#))])
        let recalculation = Recalculation(EngineQueue(engine))
        let settled = await Self.settle(
            try Worksheet().typing(#"["add",["div",1,2],["div",1,3]]"#, Self.chain[0], #"["add",3,4]"#), recalculation)
        #expect(await engine.events == [.began(try Self.ask(#"["sqrt",2]"#)), .ended(try Self.ask(#"["sqrt",2]"#))])
        let edited = try settled.applying(.editLine(settled.lines[2].id, try Typed.tree(#"["add",3,5]"#)))
        #expect(edited.asking.map(\.line) == [settled.lines[2].id])
        let started = await recalculation.follow(edited)
        #expect(started.map(\.request.isNative) == [true])
        let answer = try #require(await recalculation.answer(to: started[0]))
        let again = edited.answering(started[0].line, started[0].request, with: answer)
        #expect(again.lines[2].state == (try VariableTests.number(#"["add",3,5]"#)))
        #expect(again.lines[1].state == settled.lines[1].state)
        #expect(await engine.events.count == 2)
    }

    /// The lines that ask as a slider moves are of its value, so nothing
    /// is put before the curves until it stops.
    @Test func whileASliderMovesOnlyWhatTheCurvesNeedIsStartedAndNothingIsAskedOfTheEngine() async throws {
        let engine = ScriptedEngine(script: [
            try Self.ask(#"["pow",2,["div",1,2]]"#): .result(try Self.result(#"["sqrt",2]"#)),
            try Self.ask(#"["sqrt",["div",1,2]]"#): .held(.result(try Self.result("1"))),
        ])
        let recalculation = Recalculation(EngineQueue(engine))
        // b is of the native shape, and so is c until its exponent is seen.
        let start = try await SliderTests.plotted(["a:2", "b:3a", "c:2^a", "b*x+c", "a+1"], [3])
            .typing(#"["sqrt","a"]"#)
        let half = try start.applying(.slide(start.lines[0].id, try SliderTests.number("0.5")))
        let started = await recalculation.follow(half, whileSliding: true)
        #expect(started.map(\.line) == [half.lines[1].id, half.lines[2].id])
        var moving = half
        for asked in started {
            guard let answer = await recalculation.answer(to: asked) else { continue }
            moving = moving.answering(asked.line, asked.request, with: answer)
        }
        #expect(moving.lines[1].state == (try VariableTests.number(#"["mul",3,["div",1,2]]"#)))
        #expect(moving.lines[2].state == half.lines[2].state)
        // c needs the engine, so it is left, and not started over and over.
        #expect(await recalculation.follow(moving, whileSliding: true).isEmpty)
        #expect(await engine.events.isEmpty)
        let rested = await recalculation.follow(moving)
        #expect(rested.map(\.line) == [2, 4, 5].map { moving.lines[$0].id })
        await engine.wait(for: .began(try Self.ask(#"["sqrt",["div",1,2]]"#)))
        // It moves on: what was asked for the value passed is stopped.
        let further = try moving.applying(.slide(start.lines[0].id, try SliderTests.number("4")))
        #expect(
            await recalculation.follow(further, whileSliding: true).map(\.line) == [1, 2].map { further.lines[$0].id })
        for asked in rested { _ = await recalculation.answer(to: asked) }
        #expect(await engine.events.last == .stopped(try Self.ask(#"["sqrt",["div",1,2]]"#)))
    }

    /// What a line typed as `expression`, its names replaced, asks.
    static func ask(_ expression: String) throws -> EngineRequest {
        try WorksheetModelTests.simplify(expression)
    }

    /// An exact result the engine checked, of the structure `expression`
    /// spells.
    static func result(_ expression: String) throws -> EngineResult {
        EngineResult(EngineResult.Form(try Typed.structure(expression)), check: .symbolic)
    }

    /// The worksheet once every reply to what it asks, and to what its
    /// lines then ask, is taken in, in the order asked.
    static func settle(_ worksheet: Worksheet, _ recalculation: Recalculation) async -> Worksheet {
        await Settling.settle(History(worksheet), recalculation).present
    }
}
