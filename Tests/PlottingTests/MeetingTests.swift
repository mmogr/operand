import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Plotting

/// Where two curves meet, over an engine that knows. The scripted engine's
/// curve is their difference. `SymPyEngineTests.MeetingTests` asks the real
/// engine for the same.
@Suite(.timeLimit(.minutes(1)))
struct MeetingTests {
    private static let nameX = Name("x")!
    private static let curves = [RequestOwner(1), RequestOwner(2)]
    private static let two = Marks.whole("2")

    private actor Updates {
        private(set) var all: [Meeting] = []
        func add(_ meeting: Meeting) { all.append(meeting) }
    }

    private static func subject(
        _ expression: Structure, over name: Name = nameX, across: ClosedRange<Double> = -4...4
    ) throws -> MarkedPoints.Subject {
        MarkedPoints.Subject(expression, over: name, in: try #require(PlotWindow(across: across, upward: -5...5)))
    }

    private static func meetings(
        _ points: MarkedPoints, second: Name = nameX, across: ClosedRange<Double> = -4...4
    ) async throws -> [Meeting] {
        let updates = Updates()
        try await points.meet(
            subject(.name(nameX), across: across), subject(.name(second), over: second, across: across), of: curves,
            as: RequestOwner(3)
        ) { await updates.add($0) }
        return await updates.all
    }

    private static func crossing(_ across: EngineResult, height: EngineResult? = two) -> CurvePoint {
        CurvePoint([.intersection], across: across, height: height)
    }

    /// y = x² and y = 2.
    private static func engine(exact: Bool = true) -> ScriptedEngine {
        ScriptedEngine(
            curve: { $0 * $0 - 2 },
            points: { request in
                let found = [true, false].compactMap { isNegative -> CurvePoint? in
                    guard request.places.contains(where: { $0.contains((isNegative ? -1 : 1) * Marks.rootValue) })
                    else { return nil }
                    return crossing(
                        request.solving != nil && exact
                            ? Marks.surd("2", Marks.rootTwo, isNegative: isNegative)
                            : Marks.decimal(Marks.rootTwo, isNegative: isNegative))
                }
                return .found(FoundPoints(found, looked: request.places.count))
            })
    }

    @Test func whereTheyMeetIsGivenAsDecimalsAndThenExactlyOnBothCurves() async throws {
        let engine = Self.engine()
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let updates = try await Self.meetings(points)
        try #require(updates.count == 2)
        #expect(updates[0].points.map(\.place) == [-1, 1].map { .init(across: $0 * Marks.rootValue, height: 2) })
        #expect(updates[0].points.map(\.across.forms.count) == [1, 1])
        #expect(
            updates[1].points.map(\.across)
                == [Marks.surd("2", Marks.rootTwo, isNegative: true), Marks.surd("2", Marks.rootTwo)])
        #expect(updates[1].points.map(\.id) == updates[0].points.map(\.id))
        #expect(updates[1].points.allSatisfy { $0.kinds == [.intersection] && $0.curves == Self.curves })
        #expect(updates[1].points.allSatisfy { $0.height == Self.two })
        #expect(updates.allSatisfy { $0.same.isEmpty })
        // Nothing more is asked in the same window.
        let asked = await engine.events.count
        #expect(try await Self.meetings(points) == [updates[1]])
        #expect(await engine.events.count == asked)
        // In another the points are exact from the start.
        #expect(try await Self.meetings(points, across: -3...5) == [updates[1]])
    }

    @Test func eachRequestIsOfBothCurvesOverTheFirstsVariable() async throws {
        let engine = Self.engine(exact: false)
        let other = try #require(Name("t"))
        _ = try await Self.meetings(MarkedPoints(EngineQueue(engine), clock: TestClock()), second: other)
        let asked = await engine.events.compactMap { event -> PointsRequest? in
            if case .beganPoints(let request) = event { request } else { nil }
        }
        #expect(asked.map(\.solving) == [nil, .roots])
        #expect(asked.allSatisfy { $0.meeting == .name(Self.nameX) && $0.variable == Self.nameX })
        // The turning points of the difference are no place to look.
        #expect(asked.allSatisfy { !$0.places.contains { $0.contains(0) } })
    }

    /// The two are the same where x is not negative.
    @Test(arguments: [true, false])
    func aStretchAlongWhichTheyAreTheSameIsSaidOnceItIsShown(atOnce: Bool) async throws {
        let engine = ScriptedEngine(
            curve: { abs($0) - $0 },
            points: { request in
                let isShown = atOnce || request.solving != nil
                let same = request.places.indices.filter { request.places[$0].lowerBound >= 0 && isShown }
                return .found(FoundPoints([], looked: request.places.count, same: same))
            })
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let updates = try await Self.meetings(points)
        #expect(updates.count == (atOnce ? 1 : 2))
        #expect(updates.first?.same.isEmpty == !atOnce)
        let last = try #require(updates.last)
        #expect(last.points.isEmpty)
        let same = try #require(last.same.first)
        #expect(last.same.count == 1)
        #expect((0..<0.1).contains(same.lowerBound) && (3.9...4).contains(same.upperBound))
        #expect(await Marks.solvings(engine) == (atOnce ? 0 : 1))
        #expect(try await Self.meetings(points) == [last])
    }

    /// Whether two are the same is asked once the points have their exact
    /// forms, and given up without them: nothing is said of the two, and it is
    /// not asked again.
    @Test func aStretchThatTakesTooLongCostsThePointsNothing() async throws {
        let root = -Marks.rootValue
        let engine = ScriptedEngine(
            curve: { $0 < 0 ? $0 * $0 - 2 : 0 }, holdsPoints: { $0.solving != nil && $0.places[0].lowerBound >= 0 },
            points: { request in
                guard request.places.contains(where: { $0.contains(root) }) else {
                    return .found(FoundPoints([], looked: request.places.count))
                }
                let across =
                    request.solving == nil
                    ? Marks.decimal(Marks.rootTwo, isNegative: true)
                    : Marks.surd("2", Marks.rootTwo, isNegative: true)
                return .found(FoundPoints([Self.crossing(across)], looked: request.places.count))
            })
        let clock = TestClock()
        let points = MarkedPoints(EngineQueue(engine), clock: clock)
        async let first = Self.meetings(points)
        try await Marks.waitForSolvings(2, engine)
        await clock.waitUntilSleeping(1)
        await clock.move(by: MarkedPoints.limit)
        let updates = try await first
        #expect(updates.map { $0.points.map(\.across.forms.count) } == [[1], [2]])
        #expect(updates.allSatisfy { $0.same.isEmpty })
        #expect(try await Self.meetings(points) == [updates[1]])
        #expect(try await Self.meetings(points, across: -3...5) == [updates[1]])
        #expect(await Marks.solvings(engine) == 2)
    }

    /// Two that are drawn as one are not said to be the same.
    @Test func curvesThatAreOnlyNearAreNotSaidToBeTheSame() async throws {
        let engine = ScriptedEngine(
            curve: { _ in 1e-12 }, points: { .found(FoundPoints([], looked: $0.places.count)) })
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let expected = [Meeting(points: [], same: [])]
        #expect(try await Self.meetings(points) == expected)
        #expect(try await Self.meetings(points) == expected)
        #expect(await Marks.solvings(engine) == 1)
    }

    /// x² − 2 and 2 − x² meet at a height that is 0, which is known once the
    /// place is.
    @Test func aHeightThatIsShownToBeZeroIsGiven() async throws {
        let engine = ScriptedEngine(
            curve: { $0 - Marks.rootValue },
            points: { request in
                let isExact = request.solving != nil
                let point = Self.crossing(
                    isExact ? Marks.surd("2", Marks.rootTwo) : Marks.decimal(Marks.rootTwo),
                    height: isExact ? Marks.whole("0") : nil)
                return .found(FoundPoints([point], looked: request.places.count))
            })
        let updates = try await Self.meetings(MarkedPoints(EngineQueue(engine), clock: TestClock()))
        #expect(updates.map { $0.points.map(\.height) } == [[nil], [Marks.whole("0")]])
        #expect(updates.last?.points.map(\.kinds) == [[.intersection]])
    }
}
