import EngineInterface
import ExpressionCore
import Testing

/// SymPy takes some numbers that are not 0 for 0, from 2 digits of them:
/// through the real engine no answer follows from it.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct TakenForZeroTests {
    private static let owner = RequestOwner(1)
    // 0.9999999999 and 1.0000000001, which are 1 to 2 digits.
    private static let below = #"["decimal",9999999999,10]"#
    private static let above = #"["decimal",10000000001,10]"#
    private static let belowAsWritten = #"["div",9999999999,10000000000]"#
    private static let aboveAsWritten = #"["div",10000000001,10000000000]"#

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    @Test func noAnswerIsZeroBecauseSymPyTakesANumberForZero() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let acos = #"["acos",\#(Self.belowAsWritten)]"#
        let name = try Self.structure(#""x""#)
        for (request, found) in [
            // atanh(0.9999999999) is about 11.86 and acosh(1.0000000001)
            // about 0.000014: SymPy's simplify of each is 0.
            (
                EngineRequest(
                    operation: .simplify, expression: try Self.structure(#"["atanh",\#(Self.below)]"#), arguments: []),
                #"["atanh",\#(Self.belowAsWritten)]"#
            ),
            (
                EngineRequest(
                    operation: .simplify, expression: try Self.structure(#"["acosh",\#(Self.above)]"#), arguments: []),
                #"["acosh",\#(Self.aboveAsWritten)]"#
            ),
            // The integral of acos(0.9999999999) was 0, and said to be checked.
            (
                EngineRequest(
                    operation: .integrate, expression: try Self.structure(#"["acos",\#(Self.below)]"#),
                    arguments: [name]),
                #"["mul","x",\#(acos)]"#
            ),
            // acos(0.9999999999)·x = 1 was said to have no solution.
            (
                EngineRequest(
                    operation: .solve, expression: try Self.structure(#"["eq",["mul",["acos",\#(Self.below)],"x"],1]"#),
                    arguments: [name]),
                #"["eq","x",["div",1,\#(acos)]]"#
            ),
        ] {
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result.forms.first?.expression == (try Self.structure(found)), "\(found)")
        }
        // x + acosh(1.0000000001) = x, which the engine said it cannot solve.
        await #expect(throws: EngineError.failed(.noSolution)) {
            let equation = try Self.structure(#"["eq",["add","x",["acosh",\#(Self.above)]],"x"]"#)
            let request = EngineRequest(operation: .solve, expression: equation, arguments: [name])
            return try await queue.submit(request, for: Self.owner).result
        }
    }
}
