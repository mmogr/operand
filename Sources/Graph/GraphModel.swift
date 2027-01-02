import EngineInterface
import ExpressionCore
import Intervals
import Observation
import Plotting
import SwiftUI
import os

/// What a graph shows: the window, which a gesture moves at once, and the
/// curves, each drawn from the latest samples of it there are.
///
/// Drawing never waits for a sampler. A curve's points are values of x and
/// y, so what is drawn moves and scales with the window while points for
/// the newest window are asked for. One sampling of a curve runs at a time.
/// A window that comes and goes while it runs is never sampled: when the
/// sampling ends its curve is drawn, and the window and the height as they
/// are then are sampled next. So a slow sampler still draws during a long
/// gesture, and no curve is drawn after a newer one. A sampling whose window
/// shares too little with the present one to be worth drawing is cancelled.
///
/// A curve whose line is edited goes at once, and its sampling is cancelled,
/// as for one taken away. One whose line stands while a value it uses changes
/// stays until it is sampled with the new value, so a value changed every
/// frame does not make it flicker.
///
/// Once the graph is still its points are asked for (`GraphMarker`).
///
/// Each sampling has a sampler of its own, as the engine's queue orders a
/// curve's windows by them (`EngineQueue.sampler(of:over:values:for:)`).
@MainActor @Observable
public final class GraphModel {
    public private(set) var window: PlotWindow
    /// The curves, in the order they are drawn.
    public private(set) var curves: [PlottedCurve] = []
    /// The systems whose rows are among them.
    private(set) var systems: [PlottedSystem] = []
    /// What is asked of those, and what is said of them.
    let solutions: SystemModel
    /// The latest points there are of each curve that has a height.
    private(set) var drawn: [Int: Drawn] = [:]
    /// The equations and inequalities in x and y among the curves.
    let planes: PlaneModel
    /// Why each curve that could not be sampled was not.
    private var failures: [Int: Sentence] = [:]
    /// The point followed along a curve, if one is.
    var trace: Trace?
    /// Finds the height a trace shows.
    @ObservationIgnored let reader: TraceReader
    /// The points marked that are true of the curves as they are drawn, from
    /// left to right: a curve's go as soon as its height changes. They are
    /// values of x and y, so what is drawn of them moves with the window.
    public private(set) var points: [GraphPoint] = []
    /// Where they are, each place once.
    private(set) var places: [MarkedPlace] = []
    /// Those of each curve, of each two that meet, and of each system, by their ids.
    @ObservationIgnored private var marks: [[Int]: [GraphPoint]] = [:]
    /// Where each two curves are shown to be the same, by their ids: what
    /// `likeness(of:)` says. It is true wherever the window is, so it goes only
    /// with the height of either.
    private(set) var alike: [[Int]: [Range<Double>]] = [:]
    /// The point tapped, if any. It is found among `points` by its id, so it
    /// takes its exact form as they do, and is none once it is not among them.
    var selection: GraphPoint.ID?
    /// Whether that is the starting window (`starting(for:in:)`).
    @ObservationIgnored var start = Start.opening
    /// The view's size in points, once it has one.
    @ObservationIgnored private(set) var size: CGSize?
    /// What each curve was last sampled for, whether or not it gave points.
    @ObservationIgnored private var settled: [Int: Request] = [:]
    @ObservationIgnored private var underway: [Int: Sampling] = [:]
    @ObservationIgnored private var tickets = 0
    /// Makes the sampler for one sampling of the curve with the id.
    @ObservationIgnored private let sampler: @Sendable (PlottedCurve.Height, Int) async -> PointSampler
    /// Asks for the points, unless the graph marks none.
    @ObservationIgnored private let marker: GraphMarker?
    /// How many views show the graph: two for a moment as one takes the
    /// other's place.
    @ObservationIgnored private var views = 0

    /// A curve's points, and what they were sampled for.
    struct Drawn {
        let curve: Curve
        let request: Request

        /// The name they are drawn over, if they depend on one.
        var variable: Name? { request.height.variable }
    }

    /// What a sampling is for.
    struct Request: Equatable {
        let window: PlotWindow
        let height: PlottedCurve.Height
    }

    private struct Sampling {
        let ticket: Int
        let request: Request
        let task: Task<Void, Never>
    }

    /// `Sample plane`, a signpost alone.
    nonisolated static let signposter = OSSignposter(subsystem: "com.mattogrady.operand", category: "graph")
    /// `Redraw` and `Sample curve`, which a debug build also writes to the
    /// app's log.
    nonisolated static let signposts = Signposts(category: "graph")
    /// The clock those two are timed on.
    @ObservationIgnored let clock: any Clock<Duration>

    /// A graph whose curves' heights the engine gives through `queue`, each
    /// asked for as the owner whose value is the curve's id. It marks their
    /// points once it has been still on `clock`, by which the time a trace
    /// takes is told too.
    public convenience init(_ queue: EngineQueue, clock: any Clock<Duration>) {
        let tracer: TraceReader.Source = { question throws(EngineError) in
            try await question.answer(from: queue, on: clock)
        }
        self.init(
            marker: GraphMarker(queue, clock: clock), solutions: SystemModel(queue, clock: clock), tracer: tracer,
            isBehindALine: { await queue.isWorkingALineOut }, clock: clock,
            plane: { plane, id in
                await queue.sampler(
                    of: plane.expression, over: Self.usualName, and: Self.upwardName, for: RequestOwner(id))
            },
            sampler: { height, id in
                await queue.sampler(
                    of: height.expression, over: height.variable ?? Self.usualName, for: RequestOwner(id))
            })
    }

    init(
        marker: GraphMarker? = nil, solutions: SystemModel? = nil,
        tracer: @escaping TraceReader.Source = { _ in .notKnown },
        isBehindALine: @escaping @Sendable () async -> Bool = { false }, clock: any Clock<Duration> = ContinuousClock(),
        plane: @escaping @Sendable (PlottedCurve.Plane, Int) async -> PlaneSampler = { _, _ in { $0.map { _ in nil } }
        },
        sampler: @escaping @Sendable (PlottedCurve.Height, Int) async -> PointSampler
    ) {
        self.sampler = sampler
        self.marker = marker
        self.solutions = solutions ?? SystemModel(nil, clock: clock)
        self.clock = clock
        planes = PlaneModel(sampler: plane)
        window = Self.square
        reader = TraceReader(tracer, isBehindALine: isBehindALine, clock: clock)
        reader.answered = { [weak self] question, height in
            guard self?.trace?.across == question.across else { return }
            self?.trace?.height = question.height.isApproximate ? height.approximate : height
            self?.trace?.delay = nil
        }
        planes.ended = { [weak self] in self?.sample() }
        reader.delayed = { [weak self] in self?.trace?.delay = $0 }
    }

    /// Shows `curves` and no others, each with an id of its own. One that was
    /// there keeps its points, until it is sampled again, if its line is the
    /// same. `systems` are those whose rows are among them; the marks of one go as soon
    /// as it changes.
    public func show(_ curves: [PlottedCurve], systems: [PlottedSystem] = []) {
        for old in self.curves where !curves.contains(where: { $0.id == old.id && $0.line == old.line }) {
            forget(old.id)
            planes.remove(old.id)
        }
        // A line that stands can come to have a height, or no longer to, as a
        // function it uses changes.
        for curve in curves {
            if curve.plane != nil { forget(curve.id) }
            if curve.height != nil { planes.remove(curve.id) }
        }
        for old in self.curves where !curves.contains(where: { $0.id == old.id && $0.height == old.height }) {
            if trace?.curve.id == old.id { endTrace() }
            unmark(old.id)
        }
        if curves != self.curves { self.curves = curves }
        let stands = self.systems.contains { old in systems.contains { $0.id == old.id } }
        for old in self.systems where !systems.contains(old) { take { $0[[old.id]] = nil } }
        self.systems = systems
        if start != .left, drawn.isEmpty, !stands { start = .opening }
        sample()
    }

    /// Takes away the samples there are of the height of the curve `id`.
    private func forget(_ id: Int) {
        underway.removeValue(forKey: id)?.task.cancel()
        settled[id] = nil
        if drawn[id] != nil { drawn[id] = nil }
        if failures[id] != nil { failures[id] = nil }
    }

    /// Why the curve `id` is not drawn, or not for this window, once that is
    /// known, or `nil`.
    public func sentence(of id: Int) -> String? { failures[id]?.text ?? planes.sentence(of: id) }

    /// What is said of each curve that something is said of, by its id: what
    /// `sentence(of:)` says of it, or else that it is the same as one drawn before
    /// it (`likeness(of:)`); and by its own, of each system. It reads the curves only
    /// where two are the same, so whoever follows it is told of nothing as a curve
    /// nothing is said of moves.
    public var said: [Int: String] {
        var said = planes.said.merging(failures.mapValues(\.text)) { _, failed in failed }
        said.merge(solutions.said) { row, _ in row }
        for id in Set(alike.keys.joined()) where said[id] == nil { said[id] = likeness(of: id) }
        return said
    }

    /// Whether nothing of the curve `id` can be drawn, as far as is known.
    public func isMissing(_ id: Int) -> Bool { failures[id] != nil || planes.isMissing(id) }

    /// A view shows the graph: its points are asked for while one does.
    func appear() {
        views += 1
        follow()
    }

    /// A view that showed the graph no longer does.
    func disappear() {
        views -= 1
        follow()
    }

    /// Fits the window to a view of `size` points: the middle and the span
    /// of x stay, and the span of y changes so that a unit of y keeps its
    /// length beside a unit of x. A starting window is found again where the
    /// size is another one (`Start.isWorn(in:)`).
    func resize(to size: CGSize) {
        guard size != self.size, size.width > 0, size.height > 0 else { return }
        let old = self.size ?? CGSize(width: 1, height: 1)
        self.size = size
        if start.isWorn(in: size) { return restore() }
        show(Self.fitted(window, from: old, to: size))
    }

    /// Waits until every curve is drawn for the window.
    func settle() async {
        while let task = underway.values.first?.task ?? planes.task { await task.value }
    }

    func show(_ window: PlotWindow) {
        if window != self.window {
            endTrace()
            self.window = window
        }
        sample()
    }

    func endTrace() {
        reader.stop()
        trace = nil
    }

    /// Starts sampling each curve that has not been for the present window and
    /// its height, unless a sampling still worth drawing is running.
    private func sample() {
        guard size != nil else { return }
        for curve in curves {
            if let plane = curve.plane { planes.look(at: plane, curve.id, in: window) }
            if let running = underway[curve.id] {
                if running.request.window.isWorthDrawing(in: window) { continue }
                running.task.cancel()
                underway[curve.id] = nil
            }
            guard let height = curve.height else { continue }
            let request = Request(window: window, height: height)
            if settled[curve.id] != request { start(curve.id, for: request) }
        }
        follow()
    }

    /// Tells the marker how the graph is.
    private func follow() {
        solutions.follow(systems, isShown: views > 0 && size != nil) { [weak self] system, points in
            self?.take { $0[[system.id]] = points }
            self?.open()
        }
        guard let marker else { return }
        guard views > 0, underway.isEmpty, planes.isIdle else { return marker.follow(nil) { _, _, _ in } }
        let sampled = curves.compactMap { curve -> GraphMarker.Sampled? in
            guard let height = curve.height, let drawn = drawn[curve.id],
                drawn.request == Request(window: window, height: height)
            else { return nil }
            return GraphMarker.Sampled(id: curve.id, height: height, samples: drawn.curve)
        }
        marker.follow(GraphMarker.Still(window: window, curves: sampled)) { [weak self] curves, points, same in
            self?.take { $0[curves] = points }
            self?.liken(curves, along: same)
        }
    }

    /// Takes in that two curves are the same along `spans`, if there are any:
    /// what was shown before is still true where nothing new is.
    func liken(_ curves: [Int], along spans: [Range<Double>]) {
        if !spans.isEmpty, alike[curves] != spans { alike[curves] = spans }
    }

    /// Takes away the points of the curve `id`, and those where it meets
    /// another, and where it is the same as one.
    private func unmark(_ id: Int) {
        if alike.keys.contains(where: { $0.contains(id) }) { alike = alike.filter { !$0.key.contains(id) } }
        take { marks in marks = marks.filter { !$0.key.contains(id) } }
    }

    func take(_ change: (inout [[Int]: [GraphPoint]]) -> Void) {
        change(&marks)
        let points = marks.values.joined().sorted { one, other in
            (one.place.across, one.place.height, one.curves.count, one.curves[0])
                < (other.place.across, other.place.height, other.curves.count, other.curves[0])
        }
        guard points != self.points else { return }
        self.points = points
        places = MarkedPlace.places(of: points)
        // A trace on a point that is no longer marked has a height of its own
        // to show.
        if let trace, selection != nil, selected == nil { follow(trace) }
    }

    private func start(_ id: Int, for request: Request) {
        tickets += 1
        let ticket = tickets
        let sampler = sampler
        let task = Task { [weak self, clock] in
            let interval = Self.signposts.begin("Sample curve", on: clock)
            let result: Result<Curve, EngineError>
            do throws(EngineError) {
                result = .success(try await Curve.sampled(in: request.window, by: await sampler(request.height, id)))
            } catch {
                result = .failure(error)
            }
            Self.signposts.end(interval)
            self?.finish(id, ticket: ticket, with: result)
        }
        underway[id] = Sampling(ticket: ticket, request: request, task: task)
    }

    /// Takes in what the sampling `ticket` gave, unless it was cancelled, and
    /// samples again if the window or the height has moved on. A curve
    /// whose sampler failed is not drawn; one stopped by its sampler keeps
    /// the points it has. Neither is asked again for the same window.
    private func finish(_ id: Int, ticket: Int, with result: Result<Curve, EngineError>) {
        guard let sampling = underway[id], sampling.ticket == ticket else { return }
        underway[id] = nil
        settled[id] = sampling.request
        if failures[id] != nil { failures[id] = nil }
        switch result {
        case .success(let curve): drawn[id] = Drawn(curve: curve, request: sampling.request)
        case .failure(.failed(let sentence)):
            drawn[id] = nil
            if trace?.curve.id == id { endTrace() }
            unmark(id)
            failures[id] = sentence
        case .failure(.cancelled), .failure(.superseded): break
        }
        // In the same turn, so the curves are first drawn where they stay.
        open()
        sample()
    }

    /// Finds the starting window, if there is none yet, once every curve with a height is
    /// sampled and every system answered, where there is one of either.
    private func open() {
        let isSampled = curves.allSatisfy { curve in
            curve.height.map { settled[curve.id] == Request(window: window, height: $0) } ?? true
        }
        guard start == .opening, isSampled, solutions.isSettled(systems), !drawn.isEmpty || !systems.isEmpty else {
            return
        }
        restore()
    }
}
