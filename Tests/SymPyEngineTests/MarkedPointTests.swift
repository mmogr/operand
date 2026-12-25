import EngineInterface
import ExpressionCore
import Testing

/// The exact forms of the points marked on a curve, through the queue and the
/// real engine: `bridge/tests/test_solved.py` holds the cases, and these are
/// what crosses, and what a stop leaves. `PlottingTests.MarkedPointTests`
/// holds what a graph is given.
@Suite(.serialized, .timeLimit(.minutes(5)))
struct MarkedPointTests {
    private static let curve = RequestOwner(9)
    private static let places = [-3.1 ..< -0.4, -0.4..<0.6, 0.6..<3.3]
    /// Its slope takes the engine far longer to solve than any test waits.
    private static let slow =
        #"["add",["sqrt",["add",["pow","x",4],"x",9]],["sqrt",["add",["pow","x",2],"x",3]],"#
        + #"["sqrt",["add","x",4]],["mul",-1,"x"]]"#

    private static func request(_ expression: String, _ solving: PointsRequest.Solving?) throws -> PointsRequest {
        PointsRequest(try HeightsTests.structure(expression), of: HeightsTests.nameX, in: places, solving: solving)
    }

    private static func exactForms(
        of expression: String, _ solving: PointsRequest.Solving, in queue: EngineQueue,
        within limit: Duration = .seconds(60)
    ) async throws -> Tried<FoundPoints> {
        try await queue.slowPoints(
            request(expression, solving), in: queue.window(for: curve), within: limit, on: ContinuousClock())
    }

    private static func points(in outcome: Tried<FoundPoints>) throws -> [CurvePoint] {
        guard case .found(let found) = outcome else { throw GivenUp() }
        return found.points
    }

    private struct GivenUp: Error {}

    private static func root(isNegative: Bool) throws -> [EngineResult.Form] {
        let sign = isNegative ? "-" : ""
        let exact = isNegative ? #"["mul",-1,["sqrt",2]]"# : #"["sqrt",2]"#
        return [
            .init(try HeightsTests.structure(exact)),
            .init(
                try HeightsTests.structure(#"["decimal",\#(sign)141421356237309504880168872421,29]"#),
                isApproximate: true),
        ]
    }

    @Test func theRootsOfAParabolaAreDecimalsAndThenSquareRootsExactly() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let parabola = #"["add",["pow","x",2],-2]"#
        let points = try await queue.points(try Self.request(parabola, nil), in: queue.window(for: Self.curve))
        #expect(points.points.map(\.kinds) == [[.root], [.minimum], [.root]])
        let exact = try Self.points(in: await Self.exactForms(of: parabola, .roots, in: queue))
        #expect(exact.map(\.kinds) == [[.root], [.root]])
        #expect(try exact.map(\.across.forms) == [Self.root(isNegative: true), Self.root(isNegative: false)])
        #expect(exact.map(\.across.check) == [.symbolic, .symbolic])
        // The decimals after them are the ones first given.
        #expect(exact.map(\.across.forms[1]) == [points.points[0], points.points[2]].map(\.across.forms[0]))
    }

    @Test func aTurningPointWhoseHeightIsShownToBeZeroIsARoot() async throws {
        let queue = EngineQueue(EngineContractTests.engine)
        let square = #"["pow",["add",["pow","x",2],-2],2]"#
        let points = try await queue.points(try Self.request(square, nil), in: queue.window(for: Self.curve))
        #expect(points.points.map(\.kinds) == [[.minimum], [.maximum], [.minimum]])
        #expect(points.points.map { $0.height == nil } == [true, false, true])
        let exact = try Self.points(in: await Self.exactForms(of: square, .turns, in: queue))
        #expect(exact.map(\.kinds) == [[.root, .minimum], [.maximum], [.root, .minimum]])
        #expect(exact[2].height == EngineResult(.init(.whole(WholeNumber(digits: "0")!)), check: .symbolic))
        #expect(try exact[2].across.forms == Self.root(isNegative: false))
    }

    /// Whether they ran out of time or were stopped for a line three times.
    @Test func exactFormsGivenUpLeaveAnEngineThatGivesTheSame() async throws {
        await EngineContractTests.engine.load()
        let queue = EngineQueue(EngineContractTests.engine)
        let before = try await Self.exactForms(of: #"["sin","x"]"#, .turns, in: queue)
        #expect(try Self.points(in: before).count == 2)
        #expect(try await Self.exactForms(of: Self.slow, .turns, in: queue, within: .milliseconds(300)) == .outOfTime)
        #expect(try await Self.exactForms(of: #"["sin","x"]"#, .turns, in: queue) == before)
        let line = EngineRequest(operation: .simplify, expression: .name(HeightsTests.nameX), arguments: [])
        async let exact = Self.exactForms(of: Self.slow, .turns, in: queue)
        // Lines at intervals, as nothing says when the engine has begun on it,
        // and longer than the quarter of a second without one after which it
        // is asked again: with any shorter it never would be.
        let lines = Task {
            while !Task.isCancelled {
                try await Task.sleep(for: .milliseconds(600))
                _ = try await queue.submit(line, for: RequestOwner(1)).result
            }
        }
        #expect(try await exact == .interrupted)
        lines.cancel()
        #expect(try await Self.exactForms(of: #"["sin","x"]"#, .turns, in: queue) == before)
    }
}
