import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import AppUI
@testable import Worksheet

/// A tap on solutions turns them to their decimals and the next one back,
/// against the scripted engine; and how rounded ones are read.
@MainActor @Suite(.timeLimit(.minutes(1)))
struct SolutionsSessionTests {
    private static let keys = ["x", "power", "2", "next slot", "equals", "2"]
    private static let exact = #"["list",["eq","x",2],["eq","x",["sqrt",2]]]"#
    private static let decimals = #"["list",["eq","x",2],["eq","x",["decimal",141421356237309504880168872421,29]]]"#

    @Test(
        arguments: [
            ([.realSolutionsOnly], "Only the real solutions are listed. There may be complex ones."),
            ([.notWhereItDividesByZero], "A value that makes the equation divide by 0 is not a solution."),
            ([.notWhereARootIsNegative], "A value that needs a square root to be negative is not a solution."),
            (
                [.notWhereItDividesByZero, .notWhereARootIsNegative],
                "A value that makes the equation divide by 0, or needs a square root to be negative, is not a solution."
            ),
            ([.othersLeftOut], "There are other solutions, which are not listed."),
            (
                [.othersLeftOut, .notWhereItDividesByZero],
                "There are other solutions, which are not listed. "
                    + "A value that makes the equation divide by 0 is not a solution."
            ),
        ] as [(EngineResult.Remark, String)])
    func aTapOnSolutionsShowsTheirDecimalsAndTheNextTheExactOnesAgain(
        remark: EngineResult.Remark, said: String
    ) async throws {
        let meaning = try LineTests.typed(Self.keys).tree.read()
        let solve = EngineRequest(
            operation: .solve, expression: meaning, arguments: [try SessionTests.structure(#""x""#)])
        let first = EngineResult.Form(try SessionTests.structure(Self.exact))
        let second = EngineResult.Form(try SessionTests.structure(Self.decimals), isApproximate: true)
        let engine = ScriptedEngine(
            script: [solve: .result(EngineResult(first, check: .symbolic, remark: remark))],
            forms: [
                FormsRequest(first.expression): .result(EngineResult(first, otherForms: [second], check: .unchecked))
            ])
        let session = try SessionTests.typed(Self.keys, over: engine)
        try SessionTests.selectAll(session)
        session.run(try #require(session.offers.first { $0.badge == "Solve for x" }))
        await session.settle()
        for spoken in [
            "x equals 2, x equals the square root of 2.", "x equals 2, x approximately 1 point 4 1 4 2 1 3 5 6 2.",
            "x equals 2, x equals the square root of 2.", "x equals 2, x approximately 1 point 4 1 4 2 1 3 5 6 2.",
        ] {
            let line = session.lines[1]
            let form = try #require(session.shown.form(of: line))
            #expect(AnswerView.spoken(form, remark: line.state.remark) == "\(spoken) \(said)")
            #expect(AnswerView.mark(form) == nil)
            session.turn(line)
            await session.settle()
        }
        #expect(await engine.formsAsked.count == 1)
    }

    @Test func aRoundedSolutionIsReadWithItsOwnMarkAndNoneIsBeforeThemAll() throws {
        let root = try SessionTests.structure(
            #"["eq","x",["add",1,["mul",["decimal",141421356237309504880168872421,29],["constant","i"]]]]"#)
        let result = EngineResult(EngineResult.Form(root, isApproximate: true), check: .symbolic)
        let form = try #require(result.answerForms().first)
        #expect(AnswerView.mark(form) == nil)
        #expect(AnswerView.spoken(form) == "x approximately 1 plus 1 point 4 1 4 2 1 3 5 6 2 the imaginary unit i")
    }
}
