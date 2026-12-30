import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// √2, which the engine gives back as it was typed, is shown as its decimal, which
/// is asked for with no tap and holds up no line; against the scripted engine.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct DecimalSessionTests {
    private static let keys = ["square root", "2"]

    private static func root() throws -> Structure { try SessionTests.structure(#"["sqrt",2]"#) }

    private static func simplified(_ expression: Structure) -> (EngineRequest, ScriptedEngine.Reply) {
        (
            EngineRequest(operation: .simplify, expression: expression, arguments: []),
            .result(EngineResult(EngineResult.Form(expression), check: .unchecked))
        )
    }

    private static func withDecimal() throws -> EngineResult {
        let decimal = try SessionTests.structure(#"["decimal",141421356237309504880168872421,29]"#)
        return EngineResult(
            EngineResult.Form(try root()), otherForms: [EngineResult.Form(decimal, isApproximate: true)],
            check: .unchecked)
    }

    private static let shown = AnswerForm(content: .text("1.414213562"), isApproximate: true)

    /// An engine that gives √2 back, and says `forms` when it is asked for its others.
    private static func engine(
        forms: ScriptedEngine.Reply, and others: [EngineRequest: ScriptedEngine.Reply] = [:]
    ) throws -> ScriptedEngine {
        let (request, reply) = simplified(try root())
        return ScriptedEngine(
            script: others.merging([request: reply]) { $1 }, forms: [FormsRequest(try root()): forms])
    }

    @Test func theRootOfTwoIsShownAsItsDecimalWithNoTapAndTheNextLaunchHasIt() async throws {
        let engine = try Self.engine(forms: .result(try Self.withDecimal()))
        let store = MemoryStore()
        let session = Session(.started, engine: engine, saving: store)
        for name in Self.keys { session.press(try LineTests.key(name)) }
        await session.settle()
        #expect(session.shown.form(of: session.lines[0]) == Self.shown)
        #expect(session.said(of: session.lines[0]) == "approximately 1.414213562")
        #expect(await engine.formsAsked.count == 1)

        let later = ScriptedEngine()
        let next = Session(try await store.opening(), engine: later, saving: MemoryStore())
        next.start()
        await next.settle()
        #expect(next.shown.form(of: next.lines[0]) == Self.shown)
        #expect(await later.formsAsked.isEmpty)
    }

    /// The mark stays until the decimal comes, and what another line asks goes ahead of
    /// it, after which it is asked for again.
    @Test func anotherLineGoesAheadOfADecimalWhichIsAskedForAgainAfterIt() async throws {
        let other = try WorkingSessionTests.request()
        let engine = try Self.engine(
            forms: .held(.result(try Self.withDecimal())), and: [other: .result(try WorkingSessionTests.result())])
        let session = try SessionTests.typed(Self.keys, over: engine)
        while await engine.formsAsked.isEmpty { await Task.yield() }
        #expect(session.lines[0].answerRepeatsTheLine)
        session.press(.keypad(.execute))
        for name in WorkingSessionTests.keys { session.press(try LineTests.key(name)) }
        while await engine.formsAsked.count < 2 { await Task.yield() }
        #expect(session.lines[1].state == .answered(.result(try WorkingSessionTests.result()), for: other))
        #expect(session.lines[0].answerRepeatsTheLine)
        await engine.release(FormsRequest(try Self.root()))
        await session.settle()
        #expect(session.shown.form(of: session.lines[0]) == Self.shown)
    }

    /// As of a number whose parts are rational, or one the engine fails on.
    @Test func aNumberWithNoDecimalKeepsTheMarkAndDoesNotAskAgain() async throws {
        let alone = EngineResult(EngineResult.Form(try Self.root()), check: .unchecked)
        for forms in [ScriptedEngine.Reply.result(alone), .failure(.couldNotDoThis)] {
            let engine = try Self.engine(forms: forms)
            let session = try SessionTests.typed(Self.keys + ["execute", "7"], over: engine)
            await session.settle()
            session.press(try LineTests.key("8"))
            await session.settle()
            #expect(session.lines[0].answerRepeatsTheLine)
            #expect(await engine.formsAsked.count == 1)
        }
    }
}
