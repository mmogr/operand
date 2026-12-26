import EngineInterface
import ExpressionCore
import Testing

/// Solve of an equation of which SymPy lists no solution, through the real
/// engine: that "no solution" is not said of one that has a solution.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct NoSolutionIsShownTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ equation: String) throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try structure(equation), arguments: [try structure(#""x""#)])
    }

    @Test func noSolutionIsNotSaidOfAnEquationThatHasOne() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let logarithm = #"["ln","x"]"#
        for equation in [
            // (ln x + 1)⁷ = 2 has seven solutions, and (ln x)⁹ + ln x = 1 has nine.
            #"["eq",["pow",["add",\#(logarithm),1],7],2]"#,
            #"["eq",["add",["pow",\#(logarithm),9],\#(logarithm)],1]"#,
            #"["eq",["pow",["add",\#(logarithm),"b"],7],"c"]"#,
        ] {
            await #expect(throws: EngineError.failed(.cannotSolve), "\(equation)") {
                try await queue.submit(try Self.solve(equation), for: Self.owner).result
            }
        }
        for equation in [
            #"["eq",["add",\#(logarithm),1],\#(logarithm)]"#,
            #"["eq",["pow",["constant","e"],"x"],0]"#,
            #"["eq",\#(logarithm),["ln",["add","x",1]]]"#,
            #"["eq",["sec","x"],0]"#,
        ] {
            await #expect(throws: EngineError.failed(.noSolution), "\(equation)") {
                try await queue.submit(try Self.solve(equation), for: Self.owner).result
            }
        }
    }
}
