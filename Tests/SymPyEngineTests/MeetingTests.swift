import EngineInterface
import ExpressionCore
import Testing

/// Where two curves meet, through the queue and the real engine:
/// `bridge/tests/test_meets.py` holds the cases, and these are what crosses.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct MeetingTests {
    private static func found(
        _ first: String, _ second: String, in places: [Range<Double>], solving: PointsRequest.Solving? = nil
    ) async throws -> FoundPoints {
        let request = PointsRequest(
            try HeightsTests.structure(first), meeting: try HeightsTests.structure(second), of: HeightsTests.nameX,
            in: places, solving: solving)
        return try await EngineContractTests.engine.points(request)
    }

    @Test func aParabolaAndALineMeetAtADecimalAndThenAtASquareRoot() async throws {
        let square = #"["pow","x",2]"#
        let two = EngineResult(.init(.whole(WholeNumber(digits: "2")!)), check: .symbolic)
        let points = try await Self.found(square, "2", in: [0.6..<3.3])
        #expect(points.points.map(\.kinds) == [[.intersection]])
        #expect(points.points.map(\.height) == [two])
        #expect(points.points.map(\.across.forms[0].isApproximate) == [true])
        let exact = try await Self.found(square, "2", in: [0.6..<3.3], solving: .roots)
        #expect(try exact.points.map(\.across.forms[0].expression) == [HeightsTests.structure(#"["sqrt",2]"#)])
        #expect(exact.points.map(\.height) == [two])
        #expect(exact.same.isEmpty)
    }

    @Test func curvesThatAreTheSameAlongAStretchAreSaidToBeAndHaveNoPointThere() async throws {
        let places = [-3.0 ..< -1, 1..<3]
        #expect(try await Self.found(#"["abs","x"]"#, #""x""#, in: places) == FoundPoints([], looked: 2, same: [1]))
        let double = #"["sin",["mul",2,"x"]]"#
        let product = #"["mul",2,["sin","x"],["cos","x"]]"#
        #expect(try await Self.found(double, product, in: places, solving: .roots).same == [0, 1])
    }

    /// Stopped while SymPy simplifies the difference of two curves that are
    /// the same, which it begins on in a tenth of a second and takes far
    /// longer over than any test waits.
    @Test func aCheckOfTwoCurvesThatIsStoppedLeavesAnEngineThatGivesTheSame() async throws {
        let engine = EngineContractTests.engine
        await engine.load()
        let square = #"["pow","x",2]"#
        let double = #"["sin",["mul",2,"x"]]"#
        let product = #"["mul",2,["sin","x"],["cos","x"]]"#
        let before = try await Self.found(square, "2", in: [0.6..<3.3], solving: .roots)
        let queue = EngineQueue(engine)
        let slow = PointsRequest(
            try HeightsTests.structure(#"["pow",["add",["sinh","x"],["cosh","x"],["sin","x"]],7]"#),
            meeting: try HeightsTests.structure(#"["pow",["add",["exp","x"],["sin","x"]],7]"#),
            of: HeightsTests.nameX, in: [1.1..<1.4], solving: .roots)
        let given = try await queue.slowPoints(
            slow, in: queue.window(for: RequestOwner(1)), within: .seconds(2), on: ContinuousClock())
        #expect(given == .outOfTime)
        #expect(try await Self.found(square, "2", in: [0.6..<3.3], solving: .roots) == before)
        #expect(try await Self.found(double, product, in: [1..<3], solving: .roots).same == [0])
    }
}
