import EngineInterface
import Observation
import Plotting

/// The drawings of the equations and inequalities in x and y a graph shows,
/// each from the latest pass over it there is.
///
/// A coarse pass is asked for as soon as the window or the expression has
/// changed, and a fine one once a coarse one has ended with neither changed
/// since. One pass of each runs at a time. A window that comes and goes while a
/// coarse one runs is never looked at, so a slow engine still draws during a
/// long gesture, and a fine one is stopped by any change, as it is long.
///
/// A drawing is values of x and y, so it moves with the window until the next
/// one comes. A pass that gives nothing leaves the drawing there was, and
/// nothing is said of it unless the pass was a fine one.
@MainActor @Observable
final class PlaneModel {
    /// What a pass is for.
    struct Request: Equatable {
        let window: PlotWindow
        let plane: PlottedCurve.Plane
        let pass: PlaneCurve.Pass
    }

    /// The latest drawing there is of each.
    private(set) var drawn: [Int: (curve: PlaneCurve, plane: PlottedCurve.Plane)] = [:]
    /// Those the last fine pass had too much to look at for, whose sentence
    /// stays until a fine pass gives a drawing, so that it does not come and go
    /// under a finger.
    private var tooDetailed: Set<Int> = []
    /// Why each that the engine could not work out was not.
    private var failures: [Int: Sentence] = [:]
    /// What the last pass over each was for, whatever it gave.
    @ObservationIgnored private var settled: [Int: Request] = [:]
    @ObservationIgnored private var underway: [Int: Underway] = [:]
    @ObservationIgnored private var tickets = 0
    /// Makes the sampler for one pass over the plane with the id.
    @ObservationIgnored private let sampler: @Sendable (PlottedCurve.Plane, Int) async -> PlaneSampler
    /// A pass has ended.
    @ObservationIgnored var ended: @MainActor () -> Void = {}

    private struct Underway {
        let ticket: Int
        let request: Request
        let task: Task<Void, Never>
    }

    init(sampler: @escaping @Sendable (PlottedCurve.Plane, Int) async -> PlaneSampler) { self.sampler = sampler }

    /// Said where a fine pass had too much to look at.
    static let detailed = "This is too detailed to draw in this window."

    /// Why the plane `id` is not drawn, or not for this window, if it is not.
    func sentence(of id: Int) -> String? {
        failures[id]?.text ?? (tooDetailed.contains(id) ? Self.detailed : nil)
    }

    /// What `sentence(of:)` says of each plane it says something of, by its id.
    var said: [Int: String] {
        tooDetailed.reduce(into: failures.mapValues(\.text)) { said, id in
            if said[id] == nil { said[id] = Self.detailed }
        }
    }

    /// Whether nothing can be drawn of the plane `id`, as far as is known.
    func isMissing(_ id: Int) -> Bool { sentence(of: id) != nil && drawn[id] == nil }

    var isIdle: Bool { underway.isEmpty }

    /// The task of a pass that runs, if any does.
    var task: Task<Void, Never>? { underway.values.first?.task }

    /// Takes away what there is of the plane `id`.
    func remove(_ id: Int) {
        underway.removeValue(forKey: id)?.task.cancel()
        settled[id] = nil
        if drawn[id] != nil { drawn[id] = nil }
        if failures[id] != nil { failures[id] = nil }
        if tooDetailed.contains(id) { tooDetailed.remove(id) }
    }

    /// Asks for the next pass over the plane `id` in `window`, unless one that
    /// is still worth its time runs or there is none left to ask for.
    func look(at plane: PlottedCurve.Plane, _ id: Int, in window: PlotWindow) {
        if let running = underway[id] {
            let isNewest = running.request.window == window && running.request.plane == plane
            if isNewest || running.request.pass == .coarse && running.request.window.isPlaneWorthDrawing(in: window) {
                return
            }
            running.task.cancel()
            underway[id] = nil
        }
        let last = settled[id].flatMap { $0.window == window && $0.plane == plane ? $0.pass : nil }
        guard last != .fine else { return }
        start(id, for: Request(window: window, plane: plane, pass: last == nil ? .coarse : .fine))
    }

    private func start(_ id: Int, for request: Request) {
        tickets += 1
        let ticket = tickets
        let sampler = sampler
        let task = Task { [weak self] in
            let signposter = GraphModel.signposter
            let interval = signposter.beginInterval("Sample plane", id: signposter.makeSignpostID())
            let result: Result<PlaneCurve, EngineError>
            do throws(EngineError) {
                result = .success(
                    try await PlaneCurve.sampled(
                        in: request.window, request.pass, fills: request.plane.comparison != nil,
                        by: await sampler(request.plane, id)))
            } catch {
                result = .failure(error)
            }
            signposter.endInterval("Sample plane", interval)
            self?.finish(id, ticket: ticket, with: result)
        }
        underway[id] = Underway(ticket: ticket, request: request, task: task)
    }

    /// Takes in what the pass `ticket` gave, unless it was stopped for a newer
    /// one.
    private func finish(_ id: Int, ticket: Int, with result: Result<PlaneCurve, EngineError>) {
        guard let ran = underway[id], ran.ticket == ticket else { return }
        let request = ran.request
        underway[id] = nil
        settled[id] = request
        switch result {
        case .success(let curve):
            var isTooDetailed = tooDetailed.contains(id)
            if curve.isWhole {
                drawn[id] = (curve, request.plane)
                if request.pass == .fine { isTooDetailed = false }
            } else if request.pass == .fine {
                isTooDetailed = true
                // One of another value is not what the line says.
                if drawn[id]?.plane != request.plane { drawn[id] = nil }
            }
            say(nil, tooDetailed: isTooDetailed, of: id)
        case .failure(.failed(let sentence)):
            drawn[id] = nil
            say(sentence, tooDetailed: false, of: id)
            // A fine pass would be told the same.
            settled[id] = Request(window: request.window, plane: request.plane, pass: .fine)
        case .failure(.cancelled), .failure(.superseded): break
        }
        ended()
    }

    /// Has `sentence(of:)` say of the plane `id` that the engine could not work it
    /// out, with `failure`, or not, and whether it `isTooDetailed`. What is said
    /// changes only where it differs, so whoever follows it is told of nothing as
    /// a pass ends that leaves it as it was.
    private func say(_ failure: Sentence?, tooDetailed isTooDetailed: Bool, of id: Int) {
        if failures[id] != failure { failures[id] = failure }
        guard tooDetailed.contains(id) != isTooDetailed else { return }
        if isTooDetailed { tooDetailed.insert(id) } else { tooDetailed.remove(id) }
    }
}
