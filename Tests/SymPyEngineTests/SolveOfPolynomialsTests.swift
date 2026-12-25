import EngineInterface
import ExpressionCore
import Testing

/// Solve of a polynomial with rational coefficients, of a quotient of two, and
/// of a power of x equal to a number that is not rational, through the real
/// engine: every root, each checked by exact arithmetic or shown to be within
/// the digits given for it.
@Suite(.serialized, .timeLimit(.minutes(2)))
struct SolveOfPolynomialsTests {
    private static let owner = RequestOwner(1)

    private static func structure(_ expression: String) throws -> Structure {
        try Structure(encoded: Array(#"{"version":1,"expression":\#(expression)}"#.utf8))
    }

    private static func solve(_ left: String, _ right: any CustomStringConvertible) throws -> EngineRequest {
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

    @Test func aPowerOfXEqualToANumberThatIsNotRationalGivesEveryRootExactly() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let theNumberPi = #"["constant","pi"]"#
        for (exponent, number, real) in [
            (7, #"["sqrt",2]"#, #"["root",2,14]"#), (7, theNumberPi, #"["root",\#(theNumberPi),7]"#),
            (11, #"["sqrt",2]"#, #"["root",2,22]"#),
        ] {
            let result = try await queue.submit(
                try Self.solve(Self.power(exponent), number), for: Self.owner
            ).result
            #expect(result.forms.first?.isApproximate == false)
            #expect(try Self.roots(result).count == exponent, "x^\(exponent) = \(number)")
            #expect(try Self.roots(result).first == (try Self.structure(#"["eq","x",\#(real)]"#)))
        }
    }

    @Test func aPowerThatIsOrHasALogarithmGivesEveryRootExactly() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let ofLogarithm = #"["pow",["ln","x"],7]"#
        let real = try Self.structure(#"["eq","x",["exp",["mul",-1,["root",2,7]]]]"#)
        #expect(try await Self.first(of: 7, ofLogarithm, -2, in: queue) == real)
        // ln 4 is written as 2 ln 2 in its root.
        for (number, root) in [
            (#"["ln",4]"#, #"["mul",["root",2,7],["root",["ln",2],7]]"#),
            (#"["mul",-1,["ln",4]]"#, #"["mul",-1,["root",2,7],["root",["ln",2],7]]"#),
        ] {
            let expected = try Self.structure(#"["eq","x",\#(root)]"#)
            #expect(try await Self.first(of: 7, Self.power(7), number, in: queue) == expected)
        }
    }

    /// The first root of `left` = `right`, once there are `count` and all are exact.
    private static func first(
        of count: Int, _ left: String, _ right: any CustomStringConvertible, in queue: EngineQueue
    ) async throws -> Structure? {
        let result = try await queue.submit(try solve(left, right), for: owner).result
        #expect(result.forms.first?.isApproximate == false, "\(left) = \(right)")
        #expect(try roots(result).count == count, "\(left) = \(right)")
        return try roots(result).first
    }

    @Test func theRealRootOfANegativeNumberIsWrittenWithTheRootAlone() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        for (exponent, size) in [(3, 2), (5, 2), (5, 3), (7, 2), (9, 5), (11, 3), (13, 2)] {
            let real = try Self.structure(#"["eq","x",["mul",-1,["root",\#(size),\#(exponent)]]]"#)
            #expect(try await Self.first(of: exponent, Self.power(exponent), -size, in: queue) == real)
        }
    }

    @Test func aPowerOfALinearExpressionEqualToANumberGivesEveryRootExactly() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let next = #"["pow",["add","x",1],7]"#
        for (right, root) in [("2", #"["root",2,7]"#), (#"["sqrt",2]"#, #"["root",2,14]"#)] {
            let real = try Self.structure(#"["eq","x",["add",-1,\#(root)]]"#)
            #expect(try await Self.first(of: 7, next, right, in: queue) == real)
        }
        // Multiplied out, 1 is on the other side.
        let terms = [7, 21, 35, 35, 21, 7].enumerated().map { #"["mul",\#($1),["pow","x",\#(6 - $0)]]"# }
        let real = try Self.structure(#"["eq","x",["add",-1,["root",2,7]]]"#)
        let all = #"["add",\#(Self.power(7)),\#(terms.joined(separator: ","))]"#
        #expect(try await Self.first(of: 7, all, 1, in: queue) == real)
    }

    @Test func anEquationWithXInADenominatorGivesEveryRootAndNoneItDividesByZeroAt() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let one = try Self.structure(#"["eq","x",1]"#)
        // (x⁷ − 2)/x = 0, 1/(x⁵ + x) = 1, 1/x + x³ = 3 and (x⁵ + x − 2)/(x − 1) = 0,
        // whose polynomial has the root 1.
        for (left, right, count) in [
            (#"["div",["add",\#(Self.power(7)),-2],"x"]"#, 0, 7),
            (#"["div",1,["add",\#(Self.power(5)),"x"]]"#, 1, 5),
            (#"["add",["div",1,"x"],\#(Self.power(3))]"#, 3, 4),
            (#"["div",["add",\#(Self.power(5)),"x",-2],["add","x",-1]]"#, 0, 4),
        ] {
            let roots = try Self.roots(try await queue.submit(try Self.solve(left, right), for: Self.owner).result)
            #expect(roots.count == count, "\(left) = \(right)")
            #expect(!roots.contains(one), "\(left) = \(right)")
        }
        // (x² − 2)²/(x⁴ − 4) divides by 0 at each root of what it divides.
        let nowhere = try Self.solve(
            #"["div",["pow",["add",\#(Self.power(2)),-2],2],["add",\#(Self.power(4)),-4]]"#, 0)
        await #expect(throws: EngineError.failed(.noSolution)) {
            try await queue.submit(nowhere, for: Self.owner).result
        }
        // 1/x + 0/(ln 4 − 2 ln 2) = 1 divides by 0 at every x, and
        // sin(x)·(x − ln 4)/(x − 2 ln 2) = 0 at ln 4.
        let twice = #"["mul",-2,["ln",2]]"#
        let everywhere = try Self.solve(#"["add",["div",1,"x"],["div",0,["add",["ln",4],\#(twice)]]]"#, 1)
        await #expect(throws: EngineError.failed(.cannotSolve)) {
            try await queue.submit(everywhere, for: Self.owner).result
        }
        let family = try Self.solve(
            #"["div",["mul",["sin","x"],["add","x",["mul",-1,["ln",4]]]],["add","x",\#(twice)]]"#, 0)
        let members = try await queue.submit(family, for: Self.owner).result.forms.first?.expression
        #expect(members == (try Self.structure(#"["eq","x",["mul",["constant","whole-number"],["constant","pi"]]]"#)))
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
