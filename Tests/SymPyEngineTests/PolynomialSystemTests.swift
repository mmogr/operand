import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// Polynomial equations in several unknowns, asked of the real engine: each
/// solution comes back as the engine wrote it, or a sentence does, and one that
/// takes seconds is stopped by a cancel.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct PolynomialSystemTests {
    private static let owner = RequestOwner(1)
    private static let circle = #"["add",["pow","x",2],["pow","y",2]]"#
    private static let product = #"["eq",["mul","x","y"],2]"#

    private static func request(_ rows: [String]) throws -> EngineRequest {
        let asked = #""expression":["system",\#(rows.joined(separator: ","))],"arguments":[["list","x","y"]]"#
        return try EngineRequest(encoded: Array(#"{"version":6,"operation":"solve",\#(asked)}"#.utf8))
    }

    /// The reply that lists some solutions, each two values.
    private static func reply(_ solutions: [(Int, Int)], to request: EngineRequest) throws -> EngineReply {
        let each = solutions.map { #"["system",["eq","x",\#($0.0)],["eq","y",\#($0.1)]]"# }.joined(separator: ",")
        let form = #"{"expression":["list",\#(each)],"approximate":false}"#
        let said = #"{"version":6,"cases":[{"checked":"symbolically","forms":[\#(form)]}]}"#
        return try EngineReply(encoded: Array(said.utf8), to: request)
    }

    @Test func polynomialsInSeveralUnknownsComeBackWithEverySolutionOrASentence() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let four = try Self.request([#"["eq",\#(Self.circle),5]"#, Self.product])
        let result = try await queue.submit(four, for: Self.owner).result
        #expect(.result(result) == (try Self.reply([(-2, -1), (-1, -2), (1, 2), (2, 1)], to: four)))
        // x³ + y = 2 and y³ + x = 1 have nine, and only decimals are short.
        let nine = try Self.request([
            #"["eq",["add",["pow","x",3],"y"],2]"#, #"["eq",["add",["pow","y",3],"x"],1]"#,
        ])
        let rounded = try await queue.submit(nine, for: Self.owner).result
        #expect(rounded.cases.count == 1)
        let refused: [(String, Sentence)] = [
            (#"["eq",\#(Self.circle),0]"#, .noEndOfSolutions),
            (#"["eq",["sin","x"],["mul","x","y"]]"#, .cannotSolve),
            (#"["eq",["mul","a","x","y"],1]"#, .cannotSolve),
        ]
        for (row, sentence) in refused {
            let request = try Self.request([row, #"["eq",["mul",0,"x"],0]"#])
            await #expect(throws: EngineError.failed(sentence), "\(row)") {
                try await queue.submit(request, for: Self.owner).result
            }
        }
    }

    /// Two equations with each term up to degree 5 have 25 solutions and take
    /// seconds: a cancel stops them, and the engine takes the next request, in
    /// less than a second of the processor's time.
    @Test func twoEquationsOfDegreeFiveAreStoppedByACancelWithinASecond() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        var state = 7
        let rows = (0..<2).map { _ in
            let terms = (0..<6).flatMap { ofX in
                (0..<(6 - ofX)).map { ofY in
                    state = state * 75 % 65_537
                    return #"["mul",\#(state % 900 + 100),["pow","x",\#(ofX)],["pow","y",\#(ofY)]]"#
                }
            }
            return #"["eq",["add",\#(terms.joined(separator: ","))],0]"#
        }
        let long = try ExamplesAfterCancelTests.Slow(try Self.request(rows))
        for depth in [Duration.milliseconds(50), .milliseconds(400)] {
            let cancelled = try await ExamplesAfterCancelTests.cancel(long, at: depth, in: queue)
            let after = try Self.request([#"["eq",\#(Self.circle),5]"#, Self.product])
            let next = try await queue.submit(after, for: Self.owner).result
            #expect(next.cases.count == 1)
            #expect(ProcessorTime.ofProcess - cancelled < .seconds(1), "\(depth)")
        }
    }
}
