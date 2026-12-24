import EngineInterface
import ExpressionCore
import TestSupport
import Testing

@testable import Plotting

/// What is kept of the curves that were marked, and for how long.
@Suite(.timeLimit(.minutes(1)))
struct MarkedPointMemoryTests {
    private static let nameX = Name("x")!

    /// The updates a curve's marking gives, in a window from `low` to `high`.
    private static func marks(
        _ points: MarkedPoints, _ across: ClosedRange<Double>, for owner: RequestOwner = RequestOwner(7),
        _ function: @escaping @Sendable (Double) -> Double? = { $0 * $0 - 2 }
    ) async throws -> [[MarkedPoint]] {
        let updates = Updates<[MarkedPoint]>()
        let curve = try await ScriptedSampler.curve(across: across, function)
        await updates.add(try await points.mark(curve, of: subject(across), for: owner))
        _ = try await points.solve(for: owner) { await updates.add($0.points) }
        return await updates.all
    }

    private static func subject(_ across: ClosedRange<Double>) -> MarkedPoints.Subject {
        MarkedPoints.Subject(.name(nameX), over: nameX, in: PlotWindow(across: across, upward: -5...5)!)
    }

    /// How many times the engine began on points, of which none was asked
    /// for its exact form.
    private static func provings(_ engine: ScriptedEngine) async -> Int {
        await engine.events.count {
            if case .beganPoints(let asked) = $0 { asked.solving == nil } else { false }
        }
    }

    /// In another window the points are the same ones, exact from the start,
    /// and one the engine had no exact form for is not asked about again.
    @Test func anotherWindowOfTheCurveKeepsWhatIsKnown() async throws {
        let decimal = CurvePoint([.root], across: Marks.decimal("111"), height: Marks.whole("0"))
        let engine = Marks.engine(Marks.parabola + [Marks.Truth(point: decimal)])
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let function: @Sendable (Double) -> Double? = { ($0 * $0 - 2) * ($0 - 1.11) }
        let first = try await Self.marks(points, -4...4, function)
        #expect(first.count == 2)
        #expect(await Marks.solvings(engine) == 1)
        let moved = try await Self.marks(points, -3...5, function)
        #expect(moved == [first[1]])
        #expect(await Marks.solvings(engine) == 1)
        // One that goes out of view and comes back is still known.
        let narrow = try await Self.marks(points, 1.2...5, function)
        #expect(narrow.last?.map(\.across) == [Marks.exactRoot().across])
        #expect(try await Self.marks(points, -4...5, function) == [first[1]])
        #expect(await Marks.solvings(engine) == 1)
        // One that comes into view for the first time is asked about.
        let others = MarkedPoints(EngineQueue(engine), clock: TestClock())
        #expect(try await Self.marks(others, 1.2...5, function).count == 2)
        #expect(try await Self.marks(others, -4...5, function).count == 2)
        #expect(await Marks.solvings(engine) == 3)
    }

    /// A marking ended while the turning points are solved, by a sampling of
    /// the curve, has kept the points and the exact forms of the roots.
    @Test func aMarkingCutShortKeepsWhatItLearned() async throws {
        let turn = CurvePoint([.maximum], across: Marks.decimal("111"), height: Marks.whole("1"))
        let function: @Sendable (Double) -> Double? = { ($0 * $0 - 2) * ($0 - 1.11) }
        let truths = [
            Marks.Truth(point: turn), Marks.Truth(point: Marks.root(), exact: Marks.exactRoot()),
        ]
        let engine = Marks.engine(truths, holds: [.turns])
        let queue = EngineQueue(engine)
        let points = MarkedPoints(queue, clock: TestClock())
        let updates = Updates<[MarkedPoint]>()
        let curve = try await ScriptedSampler.curve(across: -4...4, function)
        let first = Task {
            await updates.add(try await points.mark(curve, of: Self.subject(-4...4), for: RequestOwner(7)))
            _ = try await points.solve(for: RequestOwner(7)) { await updates.add($0.points) }
        }
        try await Marks.waitForSolvings(2, engine)
        #expect(await updates.all[1].map(\.across) == [turn.across, Marks.exactRoot().across])
        let sampler = await queue.sampler(of: .name(Self.nameX), over: Self.nameX, for: RequestOwner(7))
        #expect(try await sampler([3]) == [7])
        await #expect(throws: EngineError.superseded) { try await first.value }
        let provings = await Self.provings(engine)

        try await Marks.releaseStopped(engine)
        let again = Task { try await Self.marks(points, -4...4, function) }
        // In the same window neither the points nor the roots are asked for.
        #expect(try await again.value.map { $0.map(\.across) } == [[turn.across, Marks.exactRoot().across]])
        #expect(await Self.provings(engine) == provings)
        let solved = await engine.events.compactMap(Marks.solved).map(\.solving)
        #expect(solved.count { $0 == .roots } == 1)
        // In another the root is exact from the start.
        #expect(
            try await Self.marks(points, -3...4, function).map { $0.map(\.across) }.first?.last
                == Marks.exactRoot().across)
        #expect(await engine.events.compactMap(Marks.solved).count == solved.count)
    }

    /// A call whose last points are still being taken when another marking of
    /// the curve ends changes nothing of what that one learned.
    @Test func anOlderMarkingChangesNothingOfANewerOne() async throws {
        let engine = Marks.engine(Marks.parabola)
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let curve = try await ScriptedSampler.curve(across: -4...4) { $0 * $0 - 2 }
        _ = try await points.mark(curve, of: Self.subject(-4...4), for: RequestOwner(7))
        _ = try await points.solve(for: RequestOwner(7)) { _ in _ = try? await Self.marks(points, -3...5) }
        let asked = await engine.events.count
        #expect(try await Self.marks(points, -3...5).count == 1)
        #expect(await engine.events.count == asked)
    }

    @Test func theCurveMarkedLongestAgoIsForgottenPastSoMany() async throws {
        let engine = Marks.engine(Marks.parabola)
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        for number in 0..<MarkedPoints.mostCurves {
            _ = try await Self.marks(points, -4...4, for: RequestOwner(number))
        }
        var asked = await engine.events.count
        #expect(try await Self.marks(points, -4...4, for: RequestOwner(0)).count == 1)
        #expect(await engine.events.count == asked)
        _ = try await Self.marks(points, -4...4, for: RequestOwner(MarkedPoints.mostCurves))
        asked = await engine.events.count
        #expect(try await Self.marks(points, -4...4, for: RequestOwner(1)).count == 2)
        #expect(await engine.events.count > asked)
    }

    /// A graph moved along a curve of many points forgets those that are not
    /// in the window, once there are so many.
    @Test func thePointsOfACurveAreNotRememberedWithoutEnd() async throws {
        // A root just past every thousandth.
        let engine = ScriptedEngine(points: { request in
            let found = request.places.flatMap { place in
                (Int((place.lowerBound * 1_000).rounded(.up))..<Int((place.upperBound * 1_000).rounded(.up)))
                    .map { CurvePoint([.root], across: Marks.decimal("\($0)1"), height: Marks.whole("0")) }
            }
            return .found(FoundPoints(found, looked: request.places.count))
        })
        let points = MarkedPoints(EngineQueue(engine), clock: TestClock())
        let wave: @Sendable (Double) -> Double? = { sine($0 * 200) }
        var known = try #require(try await Self.marks(points, 1...2, wave).last?.count)
        let first = await Marks.solvings(engine)
        known += try #require(try await Self.marks(points, 2...3, wave).last?.count)
        let second = await Marks.solvings(engine)
        #expect(second > first)
        #expect(known < MarkedPoints.mostSettled)
        _ = try await Self.marks(points, 1...2, wave)
        #expect(await Marks.solvings(engine) == second)
        for whole in 3..<9 {
            known += try #require(
                try await Self.marks(points, Double(whole)...Double(whole + 1), wave).last?.count)
        }
        #expect(known > MarkedPoints.mostSettled)
        let last = await Marks.solvings(engine)
        _ = try await Self.marks(points, 1...2, wave)
        #expect(await Marks.solvings(engine) > last)
    }
}
