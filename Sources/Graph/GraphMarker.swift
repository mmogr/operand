import EngineInterface
import ExpressionCore
import Plotting

/// Asks for the points of a graph's curves once the graph has been still for
/// `rest`: once every curve on it is sampled for the window and none has
/// changed since. It asks nothing while the graph moves, nor while it is off
/// the screen, nor a second time while it is as it was, so a graph left alone
/// leaves the engine idle.
///
/// What is soon done comes first: the points of each curve, then where each
/// two of the first `mostCurvesMet` meet, and then the exact forms of all of
/// them, one curve at a time (`MarkedPoints`). A change ends all of it, and
/// what was found is not asked for again. Exact forms given up to let the
/// lines' requests in, and points that something else asked of the curve cut
/// short, are asked for again once the graph is next given its curves, as it
/// is after each answer.
@MainActor
final class GraphMarker {
    /// How long the graph is still before it asks, which is a choice.
    static let rest = Duration.milliseconds(250)
    /// The curves, in the order they are drawn, whose meetings are marked:
    /// 15 pairs of them, each sampled and asked about on its own.
    static let mostCurvesMet = 6

    /// A graph that is still: its window, and each curve drawn in it.
    struct Still: Equatable {
        let window: PlotWindow
        let curves: [Sampled]
    }

    /// A curve as it is drawn.
    struct Sampled: Equatable {
        let id: Int
        let height: PlottedCurve.Height
        let samples: Curve

        /// The samples are those of the height in the window.
        static func == (one: Self, other: Self) -> Bool { one.id == other.id && one.height == other.height }
    }

    /// What is given of a curve, or of two: the points, and the spans along
    /// which two are shown to be the same.
    typealias Update = @MainActor ([Int], [GraphPoint], [Range<Double>]) -> Void

    /// What was last asked for.
    private struct Asked {
        let still: Still
        let task: Task<Void, Never>
        /// Whether it ended with more to ask for.
        var isGivenUp = false
    }

    /// What has its exact forms looked for: a curve, or two where they meet.
    private struct Group {
        let owner: RequestOwner
        let curves: [Sampled]

        /// The name the points are over: the first curve's, or the other's
        /// when that is level.
        var name: Name? { curves.lazy.compactMap(\.height.variable).first }

        var isApproximate: Bool { curves.contains(where: \.height.isApproximate) }

        @MainActor func point(_ marked: MarkedPoint) -> GraphPoint {
            GraphPoint(
                marked, on: curves.map(\.id), over: name ?? GraphModel.usualName,
                isApproximate: isApproximate)
        }
    }

    private let points: MarkedPoints
    private let clock: any Clock<Duration>
    private var asked: Asked?
    /// The owner each two curves' requests are asked as. Lines, and so
    /// curves, have no number below 0.
    private var pairs: [[Int]: RequestOwner] = [:]
    /// The heights now drawn that the engine cannot mark, alone or two.
    private var unmarkable: Set<[PlottedCurve.Height]> = []

    init(_ queue: EngineQueue, clock: any Clock<Duration>) {
        points = MarkedPoints(queue, clock: clock)
        self.clock = clock
    }

    /// The graph is as `still` says, or is moving or off the screen when that
    /// is `nil`. `update` is given what is found of a curve, or of two, by their
    /// ids, as it is, and never once the graph has changed.
    func follow(_ still: Still?, update: @escaping Update) {
        if let asked, asked.still == still, !asked.isGivenUp { return }
        asked?.task.cancel()
        asked = nil
        guard let still, !still.curves.isEmpty else { return }
        let task = Task { [weak self, clock] in
            guard (try? await clock.sleep(for: Self.rest)) != nil else { return }
            let isWhole = await self?.ask(still, update: update) ?? true
            if !Task.isCancelled { self?.asked?.isGivenUp = !isWhole }
        }
        asked = Asked(still: still, task: task)
    }

    /// Asks for everything. It is `false` if there is more to ask for later.
    private func ask(_ still: Still, update: @escaping Update) async -> Bool {
        let heights = still.curves.map(\.height)
        unmarkable = unmarkable.filter { $0.allSatisfy(heights.contains) }
        let met = still.curves.prefix(Self.mostCurvesMet)
        let two = met.indices.flatMap { first in met[(first + 1)...].map { [met[first], $0] } }
        var groups: [Group] = []
        var isWhole = true
        for curves in still.curves.map({ [$0] }) + two {
            // To ask at all would end what the next task asks.
            guard !Task.isCancelled else { return false }
            let group = Group(owner: owner(of: curves), curves: curves)
            do throws(EngineError) {
                guard let found = try await mark(group, in: still.window) else { continue }
                guard !Task.isCancelled else { return false }
                update(curves.map(\.id), found.points.map(group.point), found.same)
                groups.append(group)
            } catch {
                if error == .failed(.cannotBeMarked) { unmarkable.insert(curves.map(\.height)) }
                // Something else asked of the curve, and this graph is as it was.
                if error == .superseded || error == .cancelled { isWhole = false }
            }
        }
        // One of an approximate height has none.
        for group in groups where !group.isApproximate {
            guard !Task.isCancelled else { return false }
            let isSolved = try? await points.solve(for: group.owner) { found in
                await MainActor.run {
                    if !Task.isCancelled {
                        update(group.curves.map(\.id), found.points.map(group.point), found.same)
                    }
                }
            }
            isWhole = isWhole && isSolved == true
        }
        return isWhole
    }

    /// The points of a curve, or of two, as soon as they can be had; `nil`
    /// where there is nothing to ask: a level curve has no root and turns
    /// nowhere, two are apart or the same, and what cannot be marked alone
    /// cannot be with another. Two level curves are not said to be the same.
    private func mark(_ group: Group, in window: PlotWindow) async throws(EngineError) -> Meeting? {
        let heights = group.curves.map(\.height)
        guard let name = group.name, !unmarkable.contains(heights), heights.allSatisfy({ !unmarkable.contains([$0]) })
        else { return nil }
        let subjects = heights.map { MarkedPoints.Subject($0.expression, over: $0.variable ?? name, in: window) }
        guard subjects.count == 2 else {
            let own = try await points.mark(group.curves[0].samples, of: subjects[0], for: group.owner)
            return Meeting(points: own, same: [])
        }
        let curves = group.curves.map { RequestOwner($0.id) }
        return try await points.meet(subjects[0], subjects[1], of: curves, as: group.owner)
    }

    private func owner(of curves: [Sampled]) -> RequestOwner {
        guard curves.count == 2 else { return RequestOwner(curves[0].id) }
        let ids = curves.map(\.id)
        if let owner = pairs[ids] { return owner }
        let owner = RequestOwner(-1 - pairs.count)
        pairs[ids] = owner
        return owner
    }
}
