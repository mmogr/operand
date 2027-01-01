import EngineInterface
import ExpressionCore
import Testing

/// Solve of an equation with a name in it other than the one it is solved for, through the
/// real engine: that its answer has each case of the names, with where each holds.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct SolveInEveryCaseTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ equation: String, for name: String) throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try structure(equation), arguments: [try structure(#""\#(name)""#)])
    }

    /// An answer whose cases have this encoded form, to what was asked.
    private static func answer(_ cases: String, to request: EngineRequest) throws -> EngineResult? {
        let reply = try EngineReply(
            encoded: Array(#"{"version":\#(EngineCoding.version),"cases":[\#(cases)}"#.utf8), to: request)
        guard case .result(let result) = reply else { return nil }
        return result
    }

    @Test func anEquationWithOtherNamesIsAnsweredInEveryCaseOfThem() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        func gives(_ value: String) -> String {
            #""checked":"symbolically","forms":[{"expression":["eq","x",\#(value)],"approximate":false}]"#
        }
        let (none, every) = (#""failed":"no-solution""#, #""failed":"every-number""#)
        let growth = #"["pow",["constant","e"],["mul","r","x"]]"#
        for (equation, cases) in [
            (
                #"["eq",["mul","a","x"],"b"]"#,
                #"{"where":[["ne","a",0]],\#(gives(#"["div","b","a"]"#))},"#
                    + #"{"where":[["eq","a",0],["ne","b",0]],\#(none)},"#
                    + #"{"where":[["eq","a",0],["eq","b",0]],\#(every)}]"#
            ),
            (
                #"["eq",["mul","a",["pow",["constant","e"],"x"]],0]"#,
                #"{"where":[["ne","a",0]],\#(none)},{"where":[["eq","a",0]],\#(every)}]"#
            ),
            (
                #"["eq",["div","a","x"],0]"#,
                #"{"where":[["ne","a",0]],\#(none)},"#
                    + #"{"where":[["eq","a",0]],\#(gives("0")),"remarks":["every-number-except"]}]"#
            ),
            // What is so where A/P is not above 0 is not worked out, and that is said.
            (
                #"["eq","A",["mul","P",\#(growth)]]"#,
                #"{"where":[["gt",["div","A","P"],0],["ne","r",0]],"#
                    + #"\#(gives(#"["div",["ln",["div","A","P"]],"r"]"#)),"remarks":["real-solutions-only"]},"#
                    + #"{"where":[["eq","r",0],["ne","A","P"]],\#(none)},"#
                    + #"{"where":[["eq","A","P"],["eq","r",0]],\#(every)}],"others":"not-given""#
            ),
        ] {
            let request = try Self.solve(equation, for: "x")
            let result = try await queue.submit(request, for: Self.owner).result
            #expect(result == (try Self.answer(cases, to: request)), "\(equation)")
        }
    }
}
