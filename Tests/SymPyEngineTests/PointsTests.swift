import EngineHost
import EngineInterface
import ExpressionCore
import Testing

/// The points marked on a curve, through the real engine, and how long they
/// take. `bridge/tests/test_points.py` holds the cases; these are what
/// crosses.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct PointsTests {
    private static let places = [-3.1 ..< -1.7, -1.7 ..< -0.4, -0.4..<0.6, 0.6..<1.3, 1.3..<2.2, 2.2..<3.3]

    private static func request(_ expression: String, in places: [Range<Double>] = places) throws -> PointsRequest {
        PointsRequest(try HeightsTests.structure(expression), of: HeightsTests.nameX, in: places)
    }

    @Test func aRootIsADecimalOfThirtyDigitsAndATurningPointAtAWholeNumberIsExact() async throws {
        let found = try await EngineContractTests.engine.points(try Self.request(#"["add",["pow","x",2],-2]"#))
        #expect(found.looked == Self.places.count)
        #expect(found.points.map(\.kinds) == [[.root], [.minimum], [.root]])
        let zero = EngineResult(.init(.whole(WholeNumber(digits: "0")!)), check: .symbolic)
        #expect(found.points[1].across == zero)
        #expect(
            found.points[1].height
                == EngineResult(.init(.whole(WholeNumber(digits: "2", isNegative: true)!)), check: .symbolic))
        let root = try HeightsTests.structure(#"["decimal",141421356237309504880168872421,29]"#)
        #expect(found.points[2].across == EngineResult(.init(root, isApproximate: true), check: .numeric))
        #expect(found.points[2].height == zero)
    }

    @Test func aPoleAJumpAHoleAndAFlatStretchHaveNoneAndACornerIsATurningPoint() async throws {
        let engine = EngineContractTests.engine
        for expression in [
            #"["div",1,"x"]"#, #"["div",["abs","x"],"x"]"#, #"["div",["pow","x",2],"x"]"#, "3",
            #"["add",["abs","x"],["abs",["add","x",-1]]]"#,
            // Level between two numbers 1/500 apart, and then 2/10^20.
            #"["add",["abs",["add","x",["div",1,1000]]],["abs",["add","x",["div",-1,1000]]],["div",-1,500]]"#,
            #"["add",["abs",["add","x",["decimal",1,20]]],["abs",["add","x",["decimal",-1,20]]],["decimal",-2,20]]"#,
        ] {
            #expect(try await engine.points(try Self.request(expression)).points.isEmpty, "\(expression)")
        }
        for expression in [#"["abs","x"]"#, #"["pow","x",["div",2,3]]"#] {
            let corner = try await engine.points(try Self.request(expression))
            #expect(corner.points.map(\.kinds) == [[.root, .minimum]], "\(expression)")
        }
        let twoCorners = #"["abs",["add",["mul",6,["pow","x",2]],["mul",6,"x"],1]]"#
        let corners = try await engine.points(try Self.request(twoCorners)).points.map(\.across)
        #expect(!corners.isEmpty && Set(corners).count == corners.count)
        let inflection = try await engine.points(try Self.request(#"["pow","x",3]"#))
        #expect(inflection.points.map(\.kinds) == [[.root]])
    }

    @Test func aCurveWithNoBoundsSaysItCannotBeMarkedAndTheEngineTakesTheNext() async throws {
        let engine = EngineContractTests.engine
        for expression in [#"["gamma","x"]"#, #"["erf","x"]"#, #"["besselj",0,"x"]"#, #"["mul","a","x"]"#] {
            await #expect(throws: EngineError.failed(.cannotBeMarked), "\(expression)") {
                try await engine.points(try Self.request(expression))
            }
        }
        #expect(try await engine.points(try Self.request(#""x""#)).points.count == 1)
    }

    /// The first would take minutes if its powers were worked out exactly,
    /// and the second if 10 were raised to its places.
    @Test func numbersTooLongAreNotWorkedOut() async throws {
        let engine = EngineContractTests.engine
        let far = #"["add",1,["pow",["pow","x",999],999]]"#
        let found = try await engine.points(
            try Self.request(#"["mul",["add",["mul",100000,"x"],-99991],\#(far)]"#, in: [0.6..<1.3]))
        #expect(found.points.map(\.kinds) == [[.root]])
        #expect(found.points[0].across.forms[0].isApproximate)

        let expression = Structure.decimal(WholeNumber(digits: "1")!, scale: 30_000_000)
        await #expect(throws: EngineError.failed(.tooLarge)) {
            try await engine.points(PointsRequest(expression, of: HeightsTests.nameX, in: Self.places))
        }
        await #expect(throws: EngineError.failed(.tooLarge)) {
            try await engine.heights(HeightsRequest(expression, of: HeightsTests.nameX, at: [1]))
        }
        await #expect(throws: EngineError.failed(.tooLarge)) {
            try await engine.calculate(EngineRequest(operation: .simplify, expression: expression, arguments: []))
        }
    }

    @Test func aRequestStoppedPartwayLeavesAnEngineThatGivesTheSamePoints() async throws {
        let engine = EngineContractTests.engine
        let busy = try Self.request(#"["sin",["div",1,"x"]]"#)
        let whole = try await engine.points(busy)
        for delay in stride(from: 2, to: 60, by: 6) {
            let stopped = Task { try await engine.points(busy) }
            try await Task.sleep(for: .milliseconds(delay))
            stopped.cancel()
            _ = try? await stopped.value
            #expect(try await engine.points(busy) == whole)
        }
    }

    /// As ADR 0006's readings of `bridge/points.py`, but asked for and given
    /// back in the app: `make test-engine` prints it, and no test holds it,
    /// as a busy machine makes it longer.
    @Test func theTimeForTheSlowestRequestsFoundIsRead() async throws {
        let engine = EngineContractTests.engine
        for (name, expression) in [
            ("x² − 2", #"["add",["pow","x",2],-2]"#), ("sin(1/x)", #"["sin",["div",1,"x"]]"#),
            ("cos(5π/x²)", #"["cos",["div",["mul",5,["constant","pi"]],["pow","x",2]]]"#),
        ] {
            let request = try Self.request(expression)
            var times: [Duration] = []
            for _ in 0..<11 {
                times.append(try await ContinuousClock().measure { _ = try await engine.points(request) })
            }
            let warm = times.dropFirst().sorted()
            HeightsTests.record(
                "points of \(name) in 6 places, warm: median \(HeightsTests.text(warm[5])), "
                    + "slowest \(HeightsTests.text(warm[9]))")
        }
    }

    /// ⁷√(1/(x − √7)) − 1/⁷√(x − √7) is 0 wherever it has a value. SymPy's own
    /// test of that looks for a polynomial, for as long as it takes.
    @Test(.timeLimit(.minutes(1)))
    func aRequestEndsWhereASumOfHighRootsIsZero() async throws {
        let part = #"["add","x",["mul",-1,["sqrt",7]]]"#
        let found = try await EngineContractTests.engine.points(
            try Self.request(
                #"["add",["root",["div",1,\#(part)],7],["mul",-1,["div",1,["root",\#(part),7]]]]"#, in: [-5..<5]))
        #expect(found.looked == 1 && found.points.isEmpty)
    }
}
