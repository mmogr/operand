import EngineInterface
import ExpressionCore
import Operations
import Testing

@testable import Worksheet

/// A limit from one side on a line of a worksheet: its own variable is not
/// given a value, the line is saved and opens again with its side, and its
/// worked example is shown.
@Suite(.timeLimit(.minutes(1)))
struct OneSidedLimitTests {
    @Test func theVariableOfALimitFromOneSideIsItsOwnAndItsTargetTakesAValue() async throws {
        let worksheet = try await Worksheet().typing(
            #"["define","x",3]"#, #"["limit-left",["div",1,"x"],"x","x"]"#, #"["limit-right",["mul","x","a"],"x",0]"#)
        #expect(
            worksheet.lines.dropFirst().map(\.state) == [
                .waiting(try WorksheetModelTests.simplify(#"["limit-left",["div",1,"x"],"x",3]"#)),
                .waiting(try WorksheetModelTests.simplify(#"["limit-right",["mul","x","a"],"x",0]"#)),
            ])
    }

    @Test func aLineWithALimitFromOneSideIsSavedAndOpensAgainWithItsSide() async throws {
        let typed = try await Worksheet().typing(
            #"["limit-right",["div",1,"x"],"x",0]"#, #"["limit-left",["div",1,"x"],"x",0]"#)
        let request = try WorksheetModelTests.simplify(#"["limit-right",["div",1,"x"],"x",0]"#)
        let infinity = EngineResult(EngineResult.Form(.constant(.infinity)), check: .unchecked)
        let answered = typed.answering(typed.lines[0].id, request, with: .result(infinity))
        #expect(answered.lines[0].state == .answered(.result(infinity), for: request))
        let opened = try Worksheet(saved: try answered.saved())
        #expect(opened.lines.map(\.expression) == answered.lines.map(\.expression))
        #expect(try opened.lines[0].expression.read() == request.expression)
        #expect(try opened.lines[1].expression.read() == (try Typed.structure(#"["limit-left",["div",1,"x"],"x",0]"#)))
        // The answer saved for the limit from the right is still its answer.
        #expect(await Settling.natively(opened).lines[0].state == answered.lines[0].state)
    }

    @Test func theLimitOperationsExamplesShowALimitFromBothSidesAndOneFromTheRight() throws {
        let limit = try #require(OperationTable.operations.first { $0.id == .limit })
        #expect(limit.target == .limit)
        let inputs = limit.examples.map(\.input)
        #expect(
            inputs == [
                try Typed.structure(#"["limit",["div",["sin","x"],"x"],"x",0]"#),
                try Typed.structure(#"["limit-right",["div",1,"x"],"x",0]"#),
            ])
        #expect(limit.examples.map(\.result) == [try Typed.structure("1"), .constant(.infinity)])
    }
}
