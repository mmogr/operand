import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Plotting

/// The points marked on a curve, over an engine that knows what they are: how
/// they come, first as decimals and then as their exact forms, and what
/// becomes of a wrong one. `SymPyEngineTests.MarkedPointTests` asks the real
/// engine for the same.
@Suite(.timeLimit(.minutes(1)))
struct MarkedPointTests {
    private static let nameX = Name("x")!
    private static let curve = RequestOwner(9)

    private static func subject(across: ClosedRange<Double> = -4...4) throws -> MarkedPoints.Subject {
        // The scripted engine reads nothing of the expression.
        MarkedPoints.Subject(
            .name(nameX), over: nameX, in: try #require(PlotWindow(across: across, upward: -5...5)))
    }

    /// Marks the curve in a window, once, and gives each update.
    private static func marks(
        _ points: MarkedPoints, across: ClosedRange<Double> = -4...4,
        _ function: @escaping @Sendable (Double) -> Double? = { $0 * $0 - 2 }
    ) async throws -> [[MarkedPoint]] {
        let updates = Updates<[MarkedPoint]>()
        let curve = try await ScriptedSampler.curve(across: across, function)
        try await points.mark(curve, of: subject(across: across), for: Self.curve) { await updates.add($0) }
        return await updates.all
    }

    private static func marks(
        _ engine: ScriptedEngine, _ function: @escaping @Sendable (Double) -> Double? = { $0 * $0 - 2 }
    ) async throws -> [[MarkedPoint]] {
        try await marks(MarkedPoints(EngineQueue(engine), clock: TestClock()), function)
    }

    @Test func theRootsComeAsDecimalsAndThenExactlyAndKeepTheirIdentity() async throws {
        let updates = try await Self.marks(Marks.engine(Marks.parabola))
        try #require(updates.count == 2)
        #expect(updates[0].map(\.kinds) == [[.root], [.minimum], [.root]])
        #expect(updates[0].map(\.across) == Marks.parabola.map(\.point.across))
        #expect(updates[1].map(\.across) == Marks.parabola.map { ($0.exact ?? $0.point).across })
        #expect(updates[1].map(\.height) == Marks.parabola.map(\.point.height))
        #expect(updates[0].map(\.id) == updates[1].map(\.id))
        #expect(Set(updates[1].map(\.id)).count == 3)
        #expect(updates[1].map(\.place) == updates[0].map(\.place))
        #expect(updates[1].map(\.place.across) == [-Marks.rootValue, 0, Marks.rootValue])
        #expect(updates[1].map(\.place.height) == [0, -2, 0])
        #expect(updates[1].allSatisfy { $0.curves == [Self.curve] })
    }

    /// Each is refused by what the app can tell of it. The engine holds what
    /// it gives to more (`bridge/tests/test_solved.py`).
    @Test func aWrongExactFormIsNotTaken() async throws {
        let digits = "141421356237409504880168872421"
        let wrong = [
            // Another number, one that is the same to twelve digits, and one
            // of the other sign.
            CurvePoint([.root], across: Marks.surd("3", "173205080756887729352744634151"), height: Marks.whole("0")),
            CurvePoint([.root], across: Marks.surd("2", digits), height: Marks.whole("0")),
            CurvePoint([.root], across: Marks.surd("2", Marks.rootTwo, isNegative: true), height: Marks.whole("0")),
            // Another kind, another height, no height, and no exact form.
            CurvePoint([.minimum], across: Marks.surd("2", Marks.rootTwo), height: Marks.whole("0")),
            CurvePoint([.root], across: Marks.surd("2", Marks.rootTwo), height: Marks.whole("1")),
            CurvePoint([.root], across: Marks.surd("2", Marks.rootTwo), height: nil),
            CurvePoint([.root], across: Marks.decimal(Marks.rootTwo), height: Marks.whole("0")),
        ]
        for (index, exact) in wrong.enumerated() {
            let updates = try await Self.marks(Marks.engine([Marks.Truth(point: Marks.root(), exact: exact)]))
            #expect(updates.count == 1, "\(index)")
            #expect(updates.last?.map(\.across) == [Marks.decimal(Marks.rootTwo)], "\(index)")
        }
    }

    /// Two exact forms for one point, and one for two, say nothing.
    @Test func anExactFormThatIsNotForOnePointAloneIsNotTaken() async throws {
        let near = CurvePoint(
            [.root], across: Marks.decimal("141421356237309504880168872422"), height: Marks.whole("0"))
        let two = [Marks.Truth(point: Marks.root(), exact: Marks.exactRoot()), Marks.Truth(point: near)]
        #expect(try await Self.marks(Marks.engine(two)).count == 1)
        let other = CurvePoint([.root], across: Marks.surd("8", Marks.rootTwo), height: Marks.whole("0"))
        let both = [
            Marks.Truth(point: Marks.root(), exact: Marks.exactRoot()), Marks.Truth(point: Marks.root(), exact: other),
        ]
        #expect(try await Self.marks(Marks.engine(both)).count == 1)
    }

    /// A reply that has one point twice has one, and its exact form.
    @Test func aPointThatIsGivenTwiceIsOneWithItsExactForm() async throws {
        let twice = [Marks.Truth](repeating: Marks.Truth(point: Marks.root(), exact: Marks.exactRoot()), count: 2)
        let updates = try await Self.marks(Marks.engine(twice))
        #expect(updates.map(\.count) == [1, 1])
        #expect(updates.last?.map(\.across) == [Marks.exactRoot().across])
    }

    /// (x² − 2)² turns at √2, where its height cannot be told from 0.
    @Test func aTurningPointIsARootOnceItsHeightIsShownToBeZero() async throws {
        let square: @Sendable (Double) -> Double? = { ($0 * $0 - 2) * ($0 * $0 - 2) }
        let point = CurvePoint([.minimum], across: Marks.decimal(Marks.rootTwo), height: nil)
        let exact = CurvePoint([.root, .minimum], across: Marks.surd("2", Marks.rootTwo), height: Marks.whole("0"))
        let updates = try await Self.marks(Marks.engine([Marks.Truth(point: point, exact: exact)], square), square)
        try #require(updates.count == 2)
        #expect(updates[0][0].kinds == [.minimum])
        #expect(updates[0][0].height == nil)
        // It is drawn where the curve is.
        #expect(updates[0][0].place == Curve.Point(across: Marks.rootValue, height: square(Marks.rootValue)!))
        #expect(updates[1][0].kinds == [.minimum, .root])
        #expect(updates[1][0].height == Marks.whole("0"))
        #expect(updates[1][0].id == updates[0][0].id)
        let unknown = CurvePoint([.minimum], across: Marks.surd("2", Marks.rootTwo), height: nil)
        let still = try await Self.marks(Marks.engine([Marks.Truth(point: point, exact: unknown)], square), square)
        #expect(still.last?[0].kinds == [.minimum])
        #expect(still.last?[0].height == nil)
        #expect(still.last?[0].across == unknown.across)
    }

    @Test func aPointOutsideTheWindowIsNotMarked() async throws {
        let high = CurvePoint([.maximum], across: Marks.whole("0"), height: Marks.whole("6"))
        #expect(try await Self.marks(Marks.engine([Marks.Truth(point: high)])) == [[]])
        let far = CurvePoint([.root], across: Marks.whole("5"), height: Marks.whole("0"))
        let engine = ScriptedEngine(points: { _ in .found(FoundPoints([far, Marks.least], looked: 1)) })
        #expect(try await Self.marks(engine).last?.map(\.across) == [Marks.whole("0")])
    }

    /// The engine stops after so much work, and is asked for the rest.
    @Test func thePlacesTheEngineDidNotLookInAreAskedForAgain() async throws {
        let engine = ScriptedEngine(points: { request in
            let isThere = request.places[0].contains(Marks.rootValue)
            return .found(FoundPoints(isThere ? [Marks.root()] : [], looked: 1))
        })
        let marks = try await Self.marks(engine)
        #expect(marks.last?.map(\.across) == [Marks.decimal(Marks.rootTwo)])
        let asked = await engine.events.compactMap { event -> Int? in
            if case .beganPoints(let request) = event, request.solving == nil { request.places.count } else { nil }
        }
        #expect(asked == Array((1...asked.count).reversed()) && asked.count > 2)
    }

    @Test func noMoreAreLookedForOnceThereAreSoManyOrItHasAskedSoOften() async throws {
        let wave: @Sendable (Double) -> Double? = { sine($0 * 60) }
        for (each, calls) in [(0, MarkedPoints.mostCalls), (100, 3), (256, 1)] {
            let engine = ScriptedEngine(points: { _ in
                .found(
                    FoundPoints(
                        (0..<each).map { index in
                            let across = Marks.decimal("1" + String(10_000 + index))
                            return CurvePoint([.root], across: across, height: Marks.whole("0"))
                        }, looked: 1))
            })
            _ = try await Self.marks(engine, wave)
            let asked = await engine.events.count {
                if case .beganPoints(let request) = $0 { request.solving == nil } else { false }
            }
            #expect(asked == calls)
        }
    }

    @Test func aGraphLeftAloneAsksTheEngineNothingMore() async throws {
        let engine = Marks.engine(Marks.parabola)
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let first = try await Self.marks(points)
        let asked = await engine.events.count
        for _ in 0..<3 { #expect(try await Self.marks(points) == [first[1]]) }
        #expect(await engine.events.count == asked)
    }

    /// In another window the points are the same ones, exact from the start,
    /// and one the engine had no exact form for is not asked about again.
    @Test func anotherWindowOfTheCurveKeepsWhatIsKnown() async throws {
        let decimal = CurvePoint([.root], across: Marks.decimal("111"), height: Marks.whole("0"))
        let engine = Marks.engine(Marks.parabola + [Marks.Truth(point: decimal)])
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let function: @Sendable (Double) -> Double? = { ($0 * $0 - 2) * ($0 - 1.11) }
        let first = try await Self.marks(points, function)
        #expect(first.count == 2)
        #expect(await Marks.solvings(engine) == 1)
        let moved = try await Self.marks(points, across: -3...5, function)
        #expect(moved == [first[1]])
        #expect(await Marks.solvings(engine) == 1)
        // One that goes out of view and comes back is still known.
        let narrow = try await Self.marks(points, across: 1.2...5, function)
        #expect(narrow.last?.map(\.across) == [Marks.exactRoot().across])
        #expect(try await Self.marks(points, across: -4...5, function) == [first[1]])
        #expect(await Marks.solvings(engine) == 1)
        // One that comes into view for the first time is asked about.
        let others = MarkedPoints(EngineQueue(engine), clock: TestClock())
        #expect(try await Self.marks(others, across: 1.2...5, function).count == 2)
        #expect(try await Self.marks(others, across: -4...5, function).count == 2)
        #expect(await Marks.solvings(engine) == 3)
    }

    /// The exact forms are given up after ten seconds, and are not asked for
    /// again there, nor in another window: the curve is the same.
    @Test func exactFormsThatTookTooLongAreNotAskedForAgain() async throws {
        let engine = Marks.engine(Marks.parabola, holds: Set(PointsRequest.Solving.allCases))
        let clock = TestClock()
        let points = MarkedPoints(EngineQueue(engine), clock: clock)
        async let first = Self.marks(points)
        await clock.waitUntilSleeping(1)
        await clock.move(by: MarkedPoints.limit)
        #expect(try await first.map { $0.map(\.across) } == [Marks.parabola.map(\.point.across)])
        #expect(await Marks.solvings(engine) == 1)
        #expect(try await Self.marks(points).count == 1)
        #expect(try await Self.marks(points, across: -3...5).count == 1)
        #expect(await Marks.solvings(engine) == 1)
    }

    /// Those stopped for lines are, when the curve is next marked, in the
    /// same window or another: a graph moved for a while still comes to have
    /// them.
    @Test(arguments: [-5.0...5, -3...5])
    func exactFormsThatWereStoppedAreAskedForWhenTheCurveIsNextMarked(across: ClosedRange<Double>) async throws {
        let line = EngineRequest(operation: .simplify, expression: .name(Self.nameX), arguments: [])
        let engine = Marks.engine(Marks.parabola, holds: Set(PointsRequest.Solving.allCases))
        let queue = EngineQueue(engine)
        let clock = TestClock()
        let points = MarkedPoints(queue, clock: clock)
        async let first = Self.marks(points, across: -5...5)
        for number in 1...3 {
            // A limit and a pause are begun on by turns.
            await clock.waitUntilBegun(2 * number - 1)
            _ = try? await queue.submit(line, for: RequestOwner(1)).result
            guard number < 3 else { break }
            await clock.waitUntilBegun(2 * number)
            await clock.move(by: .seconds(1))
        }
        #expect(try await first.count == 1)
        #expect(await Marks.solvings(engine) == 3)

        async let next = Self.marks(points, across: across)
        await clock.waitUntilBegun(6)
        for request in await engine.events.compactMap(Marks.solved) { await engine.release(request) }
        let whole = try await next
        #expect(whole.count == 2)
        #expect(whole.last?.map(\.across) == Marks.parabola.map { ($0.exact ?? $0.point).across })
        #expect(try await Self.marks(points, across: across).count == 1)
        #expect(await Marks.solvings(engine) == 4)
    }

    /// A curve being sampled for another window is not cut short when the
    /// points of the one before are marked.
    @Test func markingACurveLeavesASamplingOfItWhole() async throws {
        let queue = EngineQueue(Marks.engine(Marks.parabola))
        let sampler = await queue.sampler(of: .name(Self.nameX), over: Self.nameX, for: Self.curve)
        #expect(try await sampler([3]) == [7])
        _ = try await Self.marks(MarkedPoints(queue, clock: TestClock()))
        #expect(try await sampler([4]) == [14])
    }

    /// What was cut short is asked for again, and a call that was superseded
    /// gives nothing more.
    @Test func aCurveSampledAnewEndsItsMarkingAndItIsMarkedAgain() async throws {
        let engine = Marks.engine(Marks.parabola, holds: Set(PointsRequest.Solving.allCases))
        let queue = EngineQueue(engine)
        let points = MarkedPoints(queue, clock: TestClock())
        let updates = Updates<[MarkedPoint]>()
        let curve = try await ScriptedSampler.curve(across: -4...4) { $0 * $0 - 2 }
        let first = Task {
            try await points.mark(curve, of: Self.subject(), for: Self.curve) { await updates.add($0) }
        }
        try await Marks.waitForSolvings(1, engine)
        let sampler = await queue.sampler(of: .name(Self.nameX), over: Self.nameX, for: Self.curve)
        #expect(try await sampler([3]) == [7])
        await #expect(throws: EngineError.superseded) { try await first.value }
        #expect(await updates.all.count == 1)
        // The exact forms asked for the second time are the ones held the first.
        try await Marks.releaseStopped(engine)
        let second = Task {
            try await points.mark(curve, of: Self.subject(), for: Self.curve) { await updates.add($0) }
        }
        try await second.value
        #expect(await updates.all.count == 3)
    }

    @Test func aCurveThatCannotBeMarkedSaysSoAndExactFormsThatFailLeaveTheDecimals() async throws {
        let engine = ScriptedEngine(points: { _ in .failed(.cannotBeMarked) })
        await #expect(throws: EngineError.failed(.cannotBeMarked)) { try await Self.marks(engine) }
        let failing = ScriptedEngine(points: { request in
            request.solving == nil ? .found(FoundPoints([Marks.root()], looked: 64)) : .failed(.couldNotDoThis)
        })
        #expect(try await Self.marks(failing).map { $0.map(\.across) } == [[Marks.decimal(Marks.rootTwo)]])
    }

    @Test func aCurveWithNowhereToLookAsksNothing() async throws {
        let engine = Marks.engine(Marks.parabola)
        #expect(try await Self.marks(engine) { _ in 20 } == [[]])
        #expect(await engine.events.isEmpty)
    }

    @Test func theValueOfACoordinateIsTheNearestDouble() {
        let half = Structure.operation(
            .div, [.whole(WholeNumber(digits: "1", isNegative: true)!), .whole(WholeNumber(digits: "2")!)])
        #expect(EngineResult(.init(half), check: .symbolic).value == -0.5)
        #expect(Marks.surd("2", Marks.rootTwo).value == Marks.rootValue)
        #expect(Marks.whole("1" + String(repeating: "0", count: 400)).value == nil)
        #expect(EngineResult(.init(.name(Self.nameX)), check: .symbolic).value == nil)
    }
}
