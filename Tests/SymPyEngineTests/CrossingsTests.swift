import EngineInterface
import ExpressionCore
import TestSupport
import Testing

/// Where two lines cross, asked of the real engine as a graph asks it: held to Cramer's
/// rule in whole numbers, which nothing in the app or the engine is given.
/// `PlottingTests.CrossingsTests` holds what is marked of the same answers.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct CrossingsTests {
    private struct GivenUp: Error {}

    private static func result(_ request: EngineRequest, in queue: EngineQueue) async throws -> EngineResult {
        let outcome = try await queue.result(
            of: request, in: queue.window(for: RequestOwner(3), to: .marking), isSlow: false,
            within: .seconds(60), on: ContinuousClock())
        guard case .found(let result) = outcome else { throw GivenUp() }
        return result
    }

    @Test func twoHundredAndFortyPairsOfLinesAreSolvedWhereTheyCross() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for pair in LinePair.drawn {
            let result = try await Self.result(pair.request, in: queue)
            #expect(result.cases.count == 1 && result.isWhole && result.cases[0].condition == nil, "\(pair)")
            guard case .forms(let forms, let check, _) = result.cases[0].content else {
                #expect(result.cases[0].content == .sentence(.noSolution) && pair.meeting == .apart, "\(pair)")
                continue
            }
            #expect(check == .symbolic && result.numbers.free == (pair.meeting == .endless ? 1 : 0), "\(pair)")
            guard case .crossing(let across, let upward) = pair.meeting else {
                #expect(pair.meeting == .endless, "\(pair)")
                continue
            }
            let solved = #"["system",["eq","x",\#(across.encoded)],["eq","y",\#(upward.encoded)]]"#
            #expect(forms.first?.expression == (try HeightsTests.structure(solved)), "\(pair)")
            // A fraction has no decimal to give, as on the line that Solve makes.
            #expect(forms.count == 1, "\(pair)")
        }
    }

    /// x + y = √2 and x = y: the decimals come after the exact form, in the same answer.
    @Test func aCrossingAtARootComesWithItsDecimals() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let rows = #"["system",["eq",["add","x","y"],["sqrt",2]],["eq","x","y"]]"#
        let request = EngineRequest(
            operation: .solve, expression: try HeightsTests.structure(rows),
            arguments: [try HeightsTests.structure(#"["list","x","y"]"#)])
        let result = try await Self.result(request, in: queue)
        guard case .forms(let forms, _, _) = result.cases[0].content else { throw GivenUp() }
        #expect(forms.map(\.isApproximate) == [false, true])
    }
}
