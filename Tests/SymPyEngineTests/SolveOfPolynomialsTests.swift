import EngineInterface
import ExpressionCore
import Testing

/// Solve of a polynomial with rational coefficients, through the real
/// engine: every root, each checked by exact arithmetic or shown to be within
/// the digits given for it.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct SolveOfPolynomialsTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ left: String, _ right: Int) throws -> EngineRequest {
        EngineRequest(
            operation: .solve, expression: try structure(#"["eq",\#(left),\#(right)]"#),
            arguments: [try structure(#""x""#)])
    }

    private static func power(_ exponent: Int) -> String { #"["pow","x",\#(exponent)]"# }

    /// The equations of `result`'s first form.
    private static func roots(_ result: EngineResult) throws -> [Structure] {
        let first = try #require(result.forms.first)
        guard case .operation(.list, let roots) = first.expression else {
            Issue.record("the roots are not a list")
            return []
        }
        return roots
    }

    @Test func aPowerOfXEqualToANumberGivesEveryRoot() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for exponent in 2...15 {
            for number in [2, -2] {
                let request = try Self.solve(Self.power(exponent), number)
                let result = try await queue.submit(request, for: Self.owner).result
                #expect(try Self.roots(result).count == exponent, "x^\(exponent) = \(number)")
            }
        }
        // The real root is exact, and first.
        let eleventh = try await queue.submit(try Self.solve(Self.power(11), 2), for: Self.owner).result
        #expect(eleventh.forms.first?.isApproximate == false)
        #expect(try Self.roots(eleventh).first == (try Self.structure(#"["eq","x",["root",2,11]]"#)))
    }

    @Test func otherPolynomialsGiveEveryRoot() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for number in -5...5 {
            let request = try Self.solve(#"["add",\#(Self.power(4)),"x"]"#, number)
            let roots = try Self.roots(try await queue.submit(request, for: Self.owner).result)
            #expect(roots.count == 4, "x⁴ + x = \(number)")
            #expect(try roots.contains(Self.structure(#"["eq","x",1]"#)) == (number == 2), "x⁴ + x = \(number)")
        }
        // In even powers alone, x⁶ − 4x² + 1; and at whose roots a decimal of 30
        // digits leaves more than 10⁻²⁰, (x − 100)(x − 200)…(x − 500) − 1.
        let sextic = #"["add",\#(Self.power(6)),["mul",-4,\#(Self.power(2))],1]"#
        let terms = [(-1500, 4), (850_000, 3), (-225_000_000, 2)].map { #"["mul",\#($0),\#(Self.power($1))]"# }
        let steep =
            #"["add",\#(Self.power(5)),\#(terms.joined(separator: ",")),["mul",27400000000,"x"],-1200000000001]"#
        for (left, count) in [(sextic, 6), (steep, 5)] {
            let result = try await queue.submit(try Self.solve(left, 0), for: Self.owner).result
            #expect(result.forms.first?.isApproximate == true)
            #expect(try Self.roots(result).count == count, "\(left)")
        }
    }

    /// Those of x¹⁰⁰ + x = 3 take longer to find than the last depth.
    @Test func theRootsOfAPolynomialAreGivenAfterASolveOfOneIsCancelled() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let slow = try ExamplesAfterCancelTests.Slow(try Self.solve(#"["add",\#(Self.power(100)),"x"]"#, 3))
        let requests = [
            try Self.solve(Self.power(11), 2), try Self.solve(#"["add",\#(Self.power(5)),"x"]"#, 1),
        ]
        var before: [EngineResult] = []
        for request in requests { before.append(try await queue.submit(request, for: Self.owner).result) }
        for depth in [5, 20, 80, 320, 1280] {
            try await ExamplesAfterCancelTests.cancel(slow, at: .milliseconds(depth), in: queue)
            for (request, expected) in zip(requests, before) {
                let result = try await queue.submit(request, for: Self.owner).result
                #expect(result == expected, "after \(depth) ms")
            }
        }
    }
}
