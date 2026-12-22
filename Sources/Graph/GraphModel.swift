import EngineInterface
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
/// sampling ends its curve is drawn, and the window and the function as
/// they are then are sampled next. So a slow sampler still draws during a
/// long gesture, and no curve is drawn after a newer one. A sampling whose
/// window shares too little with the present one to be worth drawing is
/// cancelled, and one whose curve is taken away is too.
@MainActor @Observable
public final class GraphModel {
    public private(set) var window: PlotWindow
    /// The curves, in the order they are drawn.
    public private(set) var curves: [PlottedCurve] = []
    /// The latest points there are of each curve.
    private(set) var drawn: [Int: Curve] = [:]
    private var styles: [Int: CurveStyle] = [:]
    /// The view's size in points, once it has one.
    @ObservationIgnored private var size: CGSize?
    /// What each curve was last sampled for, whether or not it gave points.
    @ObservationIgnored private var settled: [Int: Request] = [:]
    @ObservationIgnored private var underway: [Int: Sampling] = [:]
    @ObservationIgnored private var tickets = 0

    /// What a sampling is for.
    private struct Request {
        let window: PlotWindow
        let revision: Int

        func isFor(_ curve: PlottedCurve, in window: PlotWindow) -> Bool {
            revision == curve.revision && self.window == window
        }
    }

    private struct Sampling {
        let ticket: Int
        let request: Request
        let task: Task<Void, Never>
    }

    nonisolated static let signposter = OSSignposter(subsystem: "com.mattogrady.operand", category: "graph")

    public init() {
        window = Self.square
    }

    /// Ten each way from the origin, which a view's shape then makes taller
    /// or shorter.
    private static let square: PlotWindow = {
        guard let window = PlotWindow(across: -10...10, upward: -10...10) else {
            preconditionFailure("The window ten each way is one")
        }
        return window
    }()

    /// Shows `curves` and no others, each with an id of its own. One that was
    /// there keeps its style, and its points until those of its new
    /// revision come.
    public func show(_ curves: [PlottedCurve]) {
        let ids = Set(curves.map(\.id))
        for id in self.curves.map(\.id) where !ids.contains(id) {
            underway.removeValue(forKey: id)?.task.cancel()
            drawn[id] = nil
            settled[id] = nil
            styles[id] = nil
        }
        for curve in curves where styles[curve.id] == nil {
            let taken = Set(styles.values.map(\.slot))
            styles[curve.id] = CurveStyle(slot: (0...taken.count).first { !taken.contains($0) } ?? 0)
        }
        self.curves = curves
        sample()
    }

    /// How the curve `id` is drawn, or `nil` when it is not shown.
    public func style(of id: Int) -> CurveStyle? { styles[id] }

    /// Fits the window to a view of `size` points: the middle and the span
    /// of x stay, and the span of y changes so that a unit of y keeps its
    /// length beside a unit of x.
    func resize(to size: CGSize) {
        guard size != self.size, size.width > 0, size.height > 0 else { return }
        let old = self.size ?? CGSize(width: 1, height: 1)
        self.size = size
        show(Self.fitted(window, from: old, to: size))
    }

    /// Moves what is shown by `translation` points, as a finger does.
    func pan(by translation: CGSize) {
        guard let size else { return }
        let (across, upward) = Projection(window: window, size: size).lengths(of: translation)
        show(window.panned(across: -across, upward: upward))
    }

    /// Scales what is shown by `factor` about the place at `point`, which
    /// stays where it is.
    func zoom(by factor: Double, about point: CGPoint) {
        guard let size else { return }
        let fixed = Projection(window: window, size: size).place(at: point)
        show(window.zoomed(across: factor, upward: factor, about: fixed))
    }

    /// Scales what is shown by `factor` about its middle.
    func zoom(by factor: Double) {
        guard let size else { return }
        zoom(by: factor, about: CGPoint(x: size.width / 2, y: size.height / 2))
    }

    /// Shows the starting window: x from −10 to 10, and y as far as the
    /// view's shape gives with units as long up as across, 0 in the middle.
    func restore() {
        guard let size else { return }
        show(Self.fitted(Self.square, from: CGSize(width: 1, height: 1), to: size))
    }

    /// Waits until every curve is drawn for the window.
    func settle() async {
        while let sampling = underway.values.first { await sampling.task.value }
    }

    private static func fitted(_ window: PlotWindow, from old: CGSize, to size: CGSize) -> PlotWindow {
        let middle = Projection(window: window, size: size).place(at: CGPoint(x: size.width / 2, y: size.height / 2))
        return window.zoomed(
            across: 1, upward: old.height / old.width * (size.width / size.height), about: middle)
    }

    private func show(_ window: PlotWindow) {
        if window != self.window { self.window = window }
        sample()
    }

    /// Starts sampling each curve that has none for the present window and
    /// revision, unless one that is still worth drawing is running.
    private func sample() {
        guard size != nil else { return }
        for curve in curves {
            if let running = underway[curve.id] {
                if running.request.window.isWorthDrawing(in: window) { continue }
                running.task.cancel()
                underway[curve.id] = nil
            }
            if settled[curve.id]?.isFor(curve, in: window) == true { continue }
            start(curve, for: Request(window: window, revision: curve.revision))
        }
    }

    private func start(_ curve: PlottedCurve, for request: Request) {
        tickets += 1
        let ticket = tickets
        let task = Task { [weak self] in
            let interval = Self.signposter.beginInterval("Sample curve", id: Self.signposter.makeSignpostID())
            let result: Result<Curve, EngineError>
            do throws(EngineError) {
                result = .success(try await Curve.sampled(in: request.window, by: curve.sampler))
            } catch {
                result = .failure(error)
            }
            Self.signposter.endInterval("Sample curve", interval)
            self?.finish(curve.id, ticket: ticket, with: result)
        }
        underway[curve.id] = Sampling(ticket: ticket, request: request, task: task)
    }

    /// Takes in what the sampling `ticket` gave, unless it was cancelled, and
    /// samples again if the window or the function has moved on. A curve
    /// whose sampler failed is not drawn; one stopped by its sampler keeps
    /// the points it has. Neither is asked again for the same window.
    private func finish(_ id: Int, ticket: Int, with result: Result<Curve, EngineError>) {
        guard let sampling = underway[id], sampling.ticket == ticket else { return }
        underway[id] = nil
        settled[id] = sampling.request
        switch result {
        case .success(let curve): drawn[id] = curve
        case .failure(.failed): drawn[id] = nil
        case .failure(.cancelled), .failure(.superseded): break
        }
        sample()
    }
}

extension PlotWindow {
    /// Whether a curve sampled for this window is worth drawing in `other`:
    /// it covers half or more of the width, at a scale not eight times off.
    fileprivate func isWorthDrawing(in other: Self) -> Bool {
        let shared = min(across.upperBound, other.across.upperBound) - max(across.lowerBound, other.across.lowerBound)
        let width = other.across.upperBound - other.across.lowerBound
        return shared >= width / 2 && across.upperBound - across.lowerBound <= width * 8
    }
}
