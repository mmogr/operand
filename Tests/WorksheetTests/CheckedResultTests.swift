import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Worksheet

/// A solution or an antiderivative is shown only once the engine says how
/// it checked it: a result of solve or integrate that says it was not
/// checked, as a wrong one put in the engine's place does, is not given,
/// and its line says the answer could not be confirmed.
@Suite(.timeLimit(.minutes(1)))
struct CheckedResultTests {
    private static let one = RequestOwner(1)

    private static func solve() throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try Typed.structure(#"["eq",["pow","x",2],4]"#),
            arguments: [try Typed.structure(#""x""#)])
    }

    private static func integrate() throws -> EngineRequest {
        EngineRequest(
            operation: .integrate, expression: try Typed.structure(#"["pow","x",2]"#),
            arguments: [try Typed.structure(#""x""#)])
    }

    /// A wrong root of x² = 4, as a broken engine might give it.
    private static func wrongRoot(_ check: EngineResult.Check) throws -> EngineResult {
        EngineResult(EngineResult.Form(try Typed.structure(#"["eq","x",3]"#)), check: check)
    }

    @Test func aSolutionOrAnAntiderivativeTheEngineDidNotCheckIsNotGiven() async throws {
        let antiderivative = EngineResult(EngineResult.Form(try Typed.structure(#"["pow","x",3]"#)), check: .unchecked)
        let engine = ScriptedEngine(script: [
            try Self.solve(): .result(try Self.wrongRoot(.unchecked)), try Self.integrate(): .result(antiderivative),
        ])
        let queue = EngineQueue(engine)
        for request in [try Self.solve(), try Self.integrate()] {
            await #expect(throws: EngineError.failed(.checkFailed), "\(request.operation)") {
                try await queue.submit(request, for: Self.one).result
            }
        }
        #expect(Sentence.checkFailed.text == "The answer could not be confirmed, so it is not shown.")
    }

    @Test func eigenvaluesTheEngineDidNotCheckAreNotGiven() async throws {
        let request = EngineRequest(
            operation: .eigenvalues, expression: try Typed.structure(#"["matrix",[2,1],[0,2]]"#), arguments: [])
        let twice = EngineResult(EngineResult.Form(try Typed.structure(#"["list",2,2]"#)), check: .unchecked)
        let queue = EngineQueue(ScriptedEngine(script: [request: .result(twice)]))
        await #expect(throws: EngineError.failed(.checkFailed)) {
            try await queue.submit(request, for: Self.one).result
        }
    }

    @Test func aResultCheckedSymbolicallyOrNumericallyIsGivenWithHowItWasChecked() async throws {
        for check in [EngineResult.Check.symbolic, .numeric] {
            let root = EngineResult(EngineResult.Form(try Typed.structure(#"["eq","x",2]"#)), check: check)
            let queue = EngineQueue(ScriptedEngine(script: [try Self.solve(): .result(root)]))
            #expect(try await queue.submit(try Self.solve(), for: Self.one).result.check == check)
        }
    }

    /// The other forms of a checked antiderivative are of a value already
    /// checked, and come unchecked; and the line's next request supersedes
    /// a request for them.
    @Test func theOtherFormsOfACheckedResultAreGivenUncheckedAndSupersededByTheLinesNext() async throws {
        let cube = try Typed.structure(#"["div",["pow","x",3],3]"#)
        let forms = EngineResult(
            EngineResult.Form(cube),
            otherForms: [EngineResult.Form(try Typed.structure(#"["mul",["div",1,3],["pow","x",3]]"#))],
            check: .unchecked)
        let engine = ScriptedEngine(forms: [FormsRequest(cube): .result(forms)])
        let queue = EngineQueue(engine)
        #expect(try await queue.submit(FormsRequest(cube), for: Self.one).result == forms)
        let held = ScriptedEngine(forms: [FormsRequest(cube): .held(.result(forms))])
        let line = EngineQueue(held)
        let asked = await line.submit(FormsRequest(cube), for: Self.one)
        _ = await line.submit(try Self.integrate(), for: Self.one)
        await #expect(throws: EngineError.superseded) { try await asked.result }
    }

    @Test func anOperationThatIsNotCheckedIsGivenUnchecked() async throws {
        let request = EngineRequest(
            operation: .differentiate, expression: try Typed.structure(#"["pow","x",2]"#),
            arguments: [try Typed.structure(#""x""#)])
        let derivative = EngineResult(
            EngineResult.Form(try Typed.structure(#"["mul",2,"x"]"#)), check: .unchecked)
        let queue = EngineQueue(ScriptedEngine(script: [request: .result(derivative)]))
        #expect(try await queue.submit(request, for: Self.one).result == derivative)
    }

    @Test func aLineSolvedWithAnUncheckedRootSaysTheAnswerCouldNotBeConfirmed() async throws {
        let typed = try await Worksheet().typing(#"["eq",["pow","x",2],4]"#)
        let source = typed.lines[0]
        let origin = Origin(operation: .solve, arguments: [try Typed.structure(#""x""#)], source: source.id)
        let worksheet = try typed.applying(
            .insertLine(source.expression, origin: origin, section: typed.sections[0].id, index: 1))
        let engine = ScriptedEngine(script: [try Self.solve(): .result(try Self.wrongRoot(.unchecked))])
        let settled = await RecalculationTests.settle(worksheet, Recalculation(EngineQueue(engine)))
        #expect(settled.lines[1].state == .answered(.failed(.checkFailed), for: try Self.solve()))
        #expect(settled.lines[1].state.sentence == "The answer could not be confirmed, so it is not shown.")
        #expect(settled.lines[1].state.forms.isEmpty)
    }
}
