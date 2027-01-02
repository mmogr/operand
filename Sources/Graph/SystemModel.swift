import EngineInterface
import Observation
import Plotting

/// The systems a graph shows, whose rows cross where Solve's solutions are
/// (`EngineQueue.crossings`). Each is asked for once it is on the screen, and again
/// once a change of it has rested for `GraphMarker.rest`, as while a slider moves or
/// a row is typed. An answer is kept while the system is as it was, whatever the window,
/// so a graph left alone leaves the engine idle.
@MainActor @Observable
final class SystemModel {
    /// What is given of a system once it is answered: its marks.
    typealias Update = @MainActor (PlottedSystem, [GraphPoint]) -> Void

    /// Why not every solution of a system is marked, by its id.
    private(set) var said: [Int: String] = [:]
    @ObservationIgnored private var asked: [Int: Asked] = [:]
    @ObservationIgnored private let queue: EngineQueue?
    @ObservationIgnored private let clock: any Clock<Duration>

    private struct Asked {
        let system: PlottedSystem
        let task: Task<Void, Never>
        var isAnswered = false
    }

    /// `queue` is `nil` for a graph that marks none.
    init(_ queue: EngineQueue?, clock: any Clock<Duration>) { (self.queue, self.clock) = (queue, clock) }

    /// Whether each of `systems` has its answer.
    func isSettled(_ systems: [PlottedSystem]) -> Bool {
        queue == nil || systems.allSatisfy { asked[$0.id]?.isAnswered == true && asked[$0.id]?.system == $0 }
    }

    /// The graph shows `systems`, or is off the screen where it does not show them: then
    /// nothing is asked for, and what was is given up. `update` is given each answer.
    func follow(_ systems: [PlottedSystem], isShown: Bool, update: @escaping Update) {
        guard let queue else { return }
        let changed = Set(systems.filter { system in asked[system.id].map { $0.system != system } ?? false }.map(\.id))
        for (id, old) in asked where !systems.contains(old.system) || !old.isAnswered && !isShown {
            old.task.cancel()
            asked[id] = nil
            if said[id] != nil { said[id] = nil }
        }
        guard isShown else { return }
        for system in systems where asked[system.id] == nil {
            let task = Task { [weak self, clock] in
                if changed.contains(system.id) {
                    guard (try? await clock.sleep(for: GraphMarker.rest)) != nil else { return }
                }
                let found = await queue.crossings(
                    system.request, over: (GraphModel.usualName, GraphModel.upwardName),
                    on: system.curves.map { RequestOwner($0) }, as: RequestOwner(system.id), clock: clock)
                if !Task.isCancelled { self?.take(found, of: system, update) }
            }
            asked[system.id] = Asked(system: system, task: task)
        }
    }

    /// Takes in what was `found` of the system, or that it was given up, so that it is
    /// asked for the next time the graph is given its curves.
    private func take(_ found: Crossings?, of system: PlottedSystem, _ update: Update) {
        guard let found else { return asked[system.id] = nil }
        asked[system.id]?.isAnswered = true
        if said[system.id] != found.sentence { said[system.id] = found.sentence }
        update(
            system,
            found.points.map {
                GraphPoint($0, on: system.curves, over: GraphModel.usualName, isApproximate: false)
            })
    }
}
