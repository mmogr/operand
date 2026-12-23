import EngineInterface
import ExpressionCore

/// Marks the points of curves: finds from a curve's samples where to look,
/// and has the engine prove what is there, through its queue. A curve is
/// marked once its window is still, by `mark`.
///
/// The points come at once as decimals, but for those at rational numbers,
/// and are given again as the engine finds their exact forms, which it does
/// when nothing else wants it. That is given up once it has taken `limit`,
/// which is a choice and not a measured bound, or has been stopped for
/// another request three times (`EngineQueue.slowPoints(_:in:within:on:)`).
/// What was found, and what ran out of time, is kept as it is learned, though
/// the marking be cut short, and the engine is not asked again of a curve in
/// the same window: what was stopped is asked for again when the curve is
/// next marked. In another window of the same
/// expression a point has its exact form from the start if it had one, and is
/// not asked about again if the engine had none, or ran out of time. So a
/// graph that is left alone leaves the engine idle.
///
/// The points marked are not all there are, and nothing here says that some
/// may be missing. No more are looked for once a window has `mostPoints` of
/// them, or has asked `mostCalls` times: so many could not be told apart.
public actor MarkedPoints {
    /// How long the engine may take over the exact forms of one kind of a
    /// curve's points.
    static let limit = Duration.seconds(10)
    /// The points of a window after which no more are looked for: the last
    /// request may take it past.
    static let mostPoints = 256
    /// The most requests a window makes to have its points proved.
    static let mostCalls = 48
    /// The most points of one expression whose exact forms, or their having
    /// none, are remembered: past it, those of the present window alone are.
    static let mostSettled = 1_024
    /// The most curves, and pairs of them, of which anything is: past it, the
    /// one marked longest ago is forgotten.
    static let mostCurves = 128

    /// A curve as it is marked: the height of `expression` over `variable`,
    /// every other name's value put in it exactly, as sampled in `window`.
    public struct Subject: Hashable, Sendable {
        let expression: Structure
        let variable: Name
        let window: PlotWindow

        public init(_ expression: Structure, over variable: Name, in window: PlotWindow) {
            self.expression = expression
            self.variable = variable
            self.window = window
        }
    }

    /// What is looked for: the points of a curve, or where it and another
    /// over the same variable meet.
    struct Question: Hashable {
        let subject: Subject
        var meeting: Structure?

        /// Whether it is of the same curves, in any window.
        func isOfTheSame(as other: Self) -> Bool {
            subject.expression == other.subject.expression && subject.variable == other.subject.variable
                && meeting == other.meeting
        }
    }

    /// Where to look: the places a point may be in, in order, and those of
    /// them along which two curves may be the same.
    struct Places {
        var all: [Range<Double>]
        var stretches: Set<Range<Double>> = []
    }

    /// What may take the engine long, each asked for in requests of its own,
    /// so that none costs another what it finds.
    enum Slow: Hashable {
        /// The exact forms of the points of one kind.
        case exactForms(PointsRequest.Solving)
        /// Whether two curves are the same along a stretch.
        case stretches

        /// How the engine is asked: it is shown with the roots of the
        /// difference that two curves are the same.
        var solving: PointsRequest.Solving { if case .exactForms(let solving) = self { solving } else { .roots } }
    }

    /// What is known of a curve, or of two: the points in the last window it
    /// was marked in, where two are the same, and, for the expressions, what
    /// ran out of time and each point whose exact form is known, or known not
    /// to be had, as it came to be.
    struct Marked {
        /// What it is asked and kept for: the curve, or the pair.
        let owner: RequestOwner
        let question: Question
        let curves: [RequestOwner]
        /// Which marking it is of, in the order they began.
        var turn = 0
        var points: [MarkedPoint] = []
        var same: [Range<Double>] = []
        var slow: Set<Slow> = []
        var settled: [MarkedPoint.Identity: MarkedPoint] = [:]
        /// Whether there is no more to ask in the window.
        var isWhole = false

        /// Takes in that `points` have the exact forms they will have.
        mutating func settle(_ points: [MarkedPoint]) {
            for point in points { settled[point.id] = point }
            guard settled.count > MarkedPoints.mostSettled else { return }
            let present = Set(self.points.map(\.id))
            settled = settled.filter { present.contains($0.key) }
        }
    }

    let queue: EngineQueue
    private let clock: any Clock<Duration>
    private var marked: [RequestOwner: Marked] = [:]
    /// The owners in `marked`, from the one marked longest ago.
    private var owners: [RequestOwner] = []
    /// How many markings have begun.
    private var turns = 0

    public init(_ queue: EngineQueue, clock: any Clock<Duration>) {
        self.queue = queue
        self.clock = clock
    }

    /// Finds the points to mark on `curve`, the samples of `subject`, for the
    /// curve `owner`, and gives them to `update` from left to right: first as
    /// they are proved, then all of them again each time some have their
    /// exact forms. A point keeps its `id`.
    ///
    /// It asks in a window of its own, made as it starts (`CurveWindow`): it
    /// supersedes an earlier call for the curve, and no sampling of it, and
    /// throws `.superseded` once the curve is sampled or marked again.
    /// Cancelling the task cancels it.
    /// What no point can be marked on throws `.failed(.cannotBeMarked)`.
    public func mark(
        _ curve: Curve, of subject: Subject, for owner: RequestOwner,
        update: @Sendable ([MarkedPoint]) async -> Void
    ) async throws(EngineError) {
        let question = Question(subject: subject)
        if let known = finished(question, for: owner) { return await update(known.points) }
        let places = Places(all: curve.places(in: subject.window))
        try await look(for: Marked(owner: owner, question: question, curves: [owner]), in: places) {
            await update($0.points)
        }
    }

    /// What is known of `question` for `owner`, if there is no more to ask.
    func finished(_ question: Question, for owner: RequestOwner) -> Marked? {
        guard let known = marked[owner], known.question == question, known.isWhole else { return nil }
        keep(known)
        return known
    }

    /// Asks the engine for all of `new` that is not known, and keeps it as it
    /// is learned, giving it to `update` as `mark` says.
    func look(for new: Marked, in places: Places, update: @Sendable (Marked) async -> Void) async throws(EngineError) {
        let known = marked[new.owner].flatMap { $0.question.isOfTheSame(as: new.question) ? $0 : nil }
        var now = new
        turns += 1
        now.turn = turns
        let window = await queue.window(for: new.owner, to: .marking)
        now.slow = known?.slow ?? []
        now.settled = known?.settled ?? [:]
        if let known, known.question == new.question {
            now.points = known.points
            now.same = known.same
        } else {
            try await prove(&now, in: places.all, of: window)
        }
        keep(now)
        await update(now)
        let all: [Slow] =
            new.question.meeting == nil
            ? PointsRequest.Solving.allCases.map(Slow.exactForms) : [.exactForms(.roots), .stretches]
        for slow in all where !now.slow.contains(slow) {
            guard try await solve(&now, slow, in: places, of: window, update: update) else { return }
        }
        now.isWhole = true
        keep(now)
    }

    /// Keeps what is known of a curve, or of two, for the next time, unless a
    /// marking that began later has.
    private func keep(_ now: Marked) {
        guard now.turn >= marked[now.owner]?.turn ?? 0 else { return }
        marked[now.owner] = now
        owners.removeAll { $0 == now.owner }
        owners.append(now.owner)
        if owners.count > Self.mostCurves { marked[owners.removeFirst()] = nil }
    }

    /// Asks for the exact forms of the points of one kind that have none and
    /// were not found to have none, or whether two curves are the same along
    /// the stretches they were not shown to be. It is `false` if that was
    /// given up to let other requests in.
    private func solve(
        _ now: inout Marked, _ slow: Slow, in places: Places, of window: CurveWindow,
        update: @Sendable (Marked) async -> Void
    ) async throws(EngineError) -> Bool {
        let solving = slow.solving
        let unsolved =
            slow == .stretches ? [] : now.points.filter { $0.isUnsolved(solving) && now.settled[$0.id] == nil }
        let stretches = slow == .stretches ? places.stretches.subtracting(now.same) : []
        let left = places.all.filter { place in
            stretches.contains(place) || unsolved.contains { place.contains($0.place.across) }
        }
        for first in stride(from: 0, to: left.count, by: PointsRequest.maximumPlaces) {
            let request = now.question.request(
                in: left[first..<min(left.count, first + PointsRequest.maximumPlaces)], solving: solving)
            let outcome = try await exactForms(request, in: window)
            guard case .found(let found) = outcome else {
                guard outcome == .outOfTime else { return false }
                now.slow.insert(slow)
                keep(now)
                return true
            }
            let before = now.points
            let ids = Set(
                unsolved.filter { point in request.places.contains { $0.contains(point.place.across) } }.map(\.id))
            now.points = Self.solve(before, with: found.points, solving)
            now.settle(now.points.filter { ids.contains($0.id) })
            now.same += found.same.map { request.places[$0] }
            keep(now)
            if now.points != before || !found.same.isEmpty { await update(now) }
        }
        return true
    }

    /// Adds the points proved in `places` that are in the window, each once
    /// and with its exact form if that is known, and the places two curves
    /// are the same in.
    private func prove(
        _ now: inout Marked, in places: [Range<Double>], of window: CurveWindow
    ) async throws(EngineError) {
        let subject = now.question.subject
        var found: [CurvePoint] = []
        var left = places[...]
        var calls = 0
        while !left.isEmpty, found.count < Self.mostPoints, calls < Self.mostCalls {
            calls += 1
            let request = now.question.request(in: left.prefix(PointsRequest.maximumPlaces))
            let reply = try await queue.points(request, in: window)
            found += reply.points
            now.same += reply.same.map { request.places[$0] }
            left = left.dropFirst(max(1, reply.looked))
        }
        let across = found.compactMap { point in point.across.value.map { (point, $0) } }
        // A height the engine does not know to be 0 or not is drawn where the
        // curve is.
        let unknown = across.filter { $0.0.height?.value == nil }.map(\.1)
        var drawn: [Double: Double] = [:]
        if !unknown.isEmpty {
            let heights = try await queue.heights(
                HeightsRequest(subject.expression, of: subject.variable, at: unknown), in: window)
            for (place, height) in zip(unknown, heights) { drawn[place] = height }
        }
        let (curves, settled) = (now.curves, now.settled)
        now.points = across.reduce(into: []) { points, next in
            let (point, place) = next
            guard let height = point.height?.value ?? drawn[place], subject.window.across.contains(place),
                subject.window.upward.contains(height), points.last?.across != point.across
            else { return }
            points.append(MarkedPoint(point, on: curves, at: Curve.Point(across: place, height: height)))
        }
        .map { settled[$0.id] ?? $0 }
    }

    /// What became of `request`: none is found if the engine cannot give any.
    private func exactForms(
        _ request: PointsRequest, in window: CurveWindow
    ) async throws(EngineError) -> Tried<FoundPoints> {
        do throws(EngineError) {
            return try await queue.slowPoints(request, in: window, within: Self.limit, on: clock)
        } catch {
            guard case .failed = error else { throw error }
            return .found(FoundPoints([], looked: request.places.count))
        }
    }

    /// The points with the exact coordinates `found` has for them. A point
    /// that two different ones were found for, or that shares one with
    /// another, is left as it is. One found twice is found.
    private static func solve(
        _ points: [MarkedPoint], with found: [CurvePoint], _ solving: PointsRequest.Solving
    ) -> [MarkedPoint] {
        let solved = points.map { point in
            point.isUnsolved(solving) ? Set(found.compactMap { point.solved(as: $0, solving) }) : []
        }
        let shared = solved.joined().map(\.across)
        return zip(points, solved).map { point, solved in
            guard let only = solved.first, solved.count == 1, shared.count(where: { $0 == only.across }) == 1 else {
                return point
            }
            return only
        }
    }
}

extension MarkedPoints.Question {
    /// The request for its points in `places`.
    fileprivate func request(
        in places: ArraySlice<Range<Double>>, solving: PointsRequest.Solving? = nil
    ) -> PointsRequest {
        PointsRequest(
            subject.expression, meeting: meeting, of: subject.variable, in: Array(places), solving: solving)
    }
}
