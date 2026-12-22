import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A tap on a result the engine gave alone asks the engine for its other
/// forms, once, and turns to the next when they come; against the scripted
/// engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct FormsSessionTests {
    /// An engine that answers `x² − 1` as itself, alone, and says `forms`
    /// when it is asked for its other forms.
    private static func engine(forms: ScriptedEngine.Reply) throws -> ScriptedEngine {
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        let simplify = EngineRequest(operation: .simplify, expression: meaning, arguments: [])
        return ScriptedEngine(
            script: [simplify: .result(EngineResult(EngineResult.Form(meaning), check: .unchecked))],
            forms: [FormsRequest(meaning): forms])
    }

    /// `x² − 1` typed over that engine.
    private static func squareLessOne(forms: ScriptedEngine.Reply) throws -> (Session, ScriptedEngine) {
        let engine = try engine(forms: forms)
        return (try SessionTests.typed(SessionTests.squareLessOne, over: engine), engine)
    }

    /// `(x − 1)(x + 1)`.
    private static func factors() throws -> ExpressionTree {
        try SessionTests.tree(#"["mul",["add","x",-1],["add","x",1]]"#)
    }

    private static func factored() throws -> EngineResult {
        let first = EngineResult.Form(try SessionTests.structure(#"["add",["pow","x",2],-1]"#))
        let factors = EngineResult.Form(try SessionTests.structure(#"["mul",["add","x",-1],["add","x",1]]"#))
        return EngineResult(first, otherForms: [factors], check: .unchecked)
    }

    @Test func aTapOnAResultGivenAloneAsksForItsFormsAndTurnsToTheNext() async throws {
        let (session, engine) = try Self.squareLessOne(forms: .result(try Self.factored()))
        await session.settle()
        #expect(session.lines[0].state.forms.count == 1)
        session.turn(session.lines[0])
        await session.settle()
        #expect(await engine.formsAsked.count == 1)
        #expect(session.lines[0].state.forms.count == 2)
        #expect(
            session.shown.form(of: session.lines[0])?.content
                == .maths(try Self.factors()))
        session.turn(session.lines[0])
        #expect(await engine.formsAsked.count == 1)
    }

    @Test func aSecondTapWhileTheFormsAreOnTheirWayAsksNothing() async throws {
        let (session, engine) = try Self.squareLessOne(forms: .held(.result(try Self.factored())))
        await session.settle()
        session.turn(session.lines[0])
        session.turn(session.lines[0])
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        await engine.release(FormsRequest(meaning))
        await session.settle()
        #expect(await engine.formsAsked.count == 1)
        #expect(session.lines[0].state.forms.count == 2)
    }

    @Test func formsThatDoNotComeLeaveTheAnswerAndTheNextTapAsksAgain() async throws {
        let (session, engine) = try Self.squareLessOne(forms: .failure(.couldNotDoThis))
        await session.settle()
        let before = session.lines[0].state
        session.turn(session.lines[0])
        await session.settle()
        #expect(session.lines[0].state == before)
        #expect(session.lines[0].state.sentence == nil)
        session.turn(session.lines[0])
        await session.settle()
        #expect(await engine.formsAsked.count == 2)
    }

    @Test func theFormsTakenInAreSavedAndTheNextLaunchTurnsToThemWithoutAsking() async throws {
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        let engine = try Self.engine(forms: .result(try Self.factored()))
        let store = MemoryStore()
        let first = Session(.started, engine: engine, saving: store)
        for name in SessionTests.squareLessOne { first.press(try LineTests.key(name)) }
        await first.settle()
        first.turn(first.lines[0])
        await first.settle()

        let later = ScriptedEngine(forms: [FormsRequest(meaning): .failure(.couldNotDoThis)])
        let second = Session(try await store.opening(), engine: later, saving: MemoryStore())
        #expect(second.lines[0].state == first.lines[0].state && second.lines[0].state.forms.count == 2)
        second.turn(second.lines[0])
        await second.settle()
        #expect(second.shown.form(of: second.lines[0]) == first.shown.form(of: first.lines[0]))
        #expect(await later.formsAsked.isEmpty)
    }

    @Test func aResultUndoGivesBackWithoutItsFormsAsksForThemAgain() async throws {
        let (session, engine) = try Self.squareLessOne(forms: .result(try Self.factored()))
        await session.settle()
        session.press(.keypad(.execute))
        session.press(try LineTests.key("7"))
        await session.settle()
        session.turn(session.lines[0])
        await session.settle()
        #expect(session.lines[0].state.forms.count == 2)
        session.undo()
        await session.settle()
        #expect(session.lines[0].state.forms.count == 1)
        session.turn(session.lines[0])
        await session.settle()
        #expect(session.lines[0].state.forms.count == 2)
        #expect(await engine.formsAsked.count == 2)
        #expect(session.shown.form(of: session.lines[0])?.content == .maths(try Self.factors()))
    }

    @Test func twoLinesWithTheSameResultEachTakeItsForms() async throws {
        let (session, engine) = try Self.squareLessOne(forms: .held(.result(try Self.factored())))
        session.press(.keypad(.execute))
        for name in SessionTests.squareLessOne { session.press(try LineTests.key(name)) }
        await session.settle()
        session.turn(session.lines[0])
        session.turn(session.lines[1])
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        await engine.release(FormsRequest(meaning))
        await session.settle()
        #expect(session.lines.map(\.state.forms.count) == [2, 2])
        for line in session.lines { #expect(session.shown.form(of: line)?.content == .maths(try Self.factors())) }
    }

    @Test func anAnswerTypedAgainAsksForItsFormsAgain() async throws {
        let (session, engine) = try Self.squareLessOne(forms: .result(try Self.factored()))
        await session.settle()
        session.turn(session.lines[0])
        await session.settle()
        session.press(try LineTests.key("2"))
        session.press(try LineTests.key("backspace"))
        await session.settle()
        #expect(session.lines[0].state.forms.count == 1)
        session.turn(session.lines[0])
        await session.settle()
        #expect(await engine.formsAsked.count == 2)
        #expect(session.shown.form(of: session.lines[0])?.content == .maths(try Self.factors()))
    }

    /// The forms come after the line has changed, from an engine that never
    /// looks for a cancel.
    @Test func formsThatComeOnceTheLineHasChangedAreSetAside() async throws {
        let (session, engine) = try Self.squareLessOne(forms: .heldPastCancel(.result(try Self.factored())))
        await session.settle()
        session.turn(session.lines[0])
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        while await engine.formsAsked.isEmpty { await Task.yield() }
        session.press(try LineTests.key("2"))
        let changed = session.lines[0].expression
        await engine.release(FormsRequest(meaning))
        await session.settle()
        #expect(session.lines[0].expression == changed && session.lines[0].state.forms.isEmpty)
        #expect(session.shown == ShownForms())
    }

    /// The engine writes the form it was asked about another way, or has no
    /// other: the answer stays, and no later tap asks.
    @Test func aReplyWithNoFormToTakeInLeavesTheAnswerAndIsNotAskedForAgain() async throws {
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        let rewritten = EngineResult(
            EngineResult.Form(try SessionTests.structure(#"["add",-1,["pow","x",2]]"#)),
            otherForms: [EngineResult.Form(try SessionTests.structure(#"["mul",["add","x",-1],["add","x",1]]"#))],
            check: .unchecked)
        for reply in [rewritten, EngineResult(EngineResult.Form(meaning), check: .unchecked)] {
            let (session, engine) = try Self.squareLessOne(forms: .result(reply))
            await session.settle()
            let before = session.lines[0].state
            for _ in 0..<2 {
                session.turn(session.lines[0])
                await session.settle()
            }
            #expect(session.lines[0].state == before)
            #expect(await engine.formsAsked.count == 1)
        }
    }

    /// A slow request for forms has no working mark and no Cancel, so it
    /// gives way to what another line waits for.
    @Test func aSlowRequestForFormsGivesWayToAnotherLinesAndTheNextTapAsksAgain() async throws {
        let meaning = try LineTests.typed(SessionTests.squareLessOne).tree.read()
        let other = try WorkingSessionTests.request()
        let engine = ScriptedEngine(
            script: [
                EngineRequest(operation: .simplify, expression: meaning, arguments: []):
                    .result(EngineResult(EngineResult.Form(meaning), check: .unchecked)),
                other: .result(try WorkingSessionTests.result()),
            ],
            forms: [FormsRequest(meaning): .held(.result(try Self.factored()))])
        let session = try SessionTests.typed(SessionTests.squareLessOne, over: engine)
        await session.settle()
        session.turn(session.lines[0])
        while await engine.formsAsked.isEmpty { await Task.yield() }
        session.press(.keypad(.execute))
        for name in WorkingSessionTests.keys { session.press(try LineTests.key(name)) }
        await session.settle()
        #expect(session.lines[1].state == .answered(.result(try WorkingSessionTests.result()), for: other))
        #expect(session.lines[0].state.forms.count == 1)
        await engine.release(FormsRequest(meaning))
        session.turn(session.lines[0])
        await session.settle()
        #expect(session.lines[0].state.forms.count == 2)
    }
}
