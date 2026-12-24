import EngineInterface
import Plotting

/// Finds the height a trace shows, for the newest number alone. One question
/// is with the engine at a time. When it ends the newest is asked, and those
/// passed while it ran never are. One still running a tenth of a second after
/// it was passed is stopped: most take less, and stopping the engine costs
/// more than they do.
@MainActor final class TraceReader {
    typealias Source = @Sendable (Question) async throws(EngineError) -> TracedHeight

    /// The height of a curve at a number, and a distance too short to see
    /// there.
    struct Question: Hashable, Sendable {
        /// The curve's id.
        let curve: Int
        let height: PlottedCurve.Height
        let across: DecimalText
        let hair: Double

        /// What the engine is asked.
        var request: TraceRequest {
            TraceRequest(
                height.expression, of: height.variable ?? GraphModel.usualName, at: across.structure,
                near: across.value, hair: hair)
        }

        /// How long the engine may take over it, once it has begun.
        static let limit = Duration.seconds(2)

        /// The height `queue` gives, or that it is not known, as when the
        /// engine takes too long. One given up because lines kept stopping it
        /// is asked again, until it is no longer wanted.
        func answer(
            from queue: EngineQueue, on clock: any Clock<Duration>
        ) async throws(EngineError) -> TracedHeight {
            while true {
                let window = await queue.window(for: RequestOwner(curve), to: .tracing)
                switch try await queue.trace(request, in: window, within: Self.limit, on: clock) {
                case .found(let height): return height
                case .outOfTime: return .notKnown
                case .interrupted: continue
                }
            }
        }
    }

    private struct Asking {
        let ticket: Int
        let question: Question
        let task: Task<Void, Never>
    }

    static let patience = Duration.milliseconds(100)

    private let source: Source
    /// Whether a line of the worksheet goes before what is asked.
    private let isBehindALine: @Sendable () async -> Bool
    private let clock: any Clock<Duration>
    /// The question whose answer is wanted, until it comes.
    private var wanted: Question?
    private var asking: Asking?
    private var hurry: Task<Void, Never>?
    /// Counts from when the height wanted was last there, until one comes.
    private var wait: Task<Void, Never>?
    private var tickets = 0
    /// What is told each answer that is still wanted.
    var answered: (Question, TracedHeight) -> Void = { _, _ in }
    /// What is told why none has come, once none has for `TraceDelay.limit`,
    /// whatever number is wanted by then.
    var delayed: (TraceDelay) -> Void = { _ in }

    init(
        _ source: @escaping Source, isBehindALine: @escaping @Sendable () async -> Bool, clock: any Clock<Duration>
    ) {
        self.source = source
        self.isBehindALine = isBehindALine
        self.clock = clock
    }

    /// Asks `question` in place of any before it.
    func ask(_ question: Question) {
        guard question != wanted else { return }
        wanted = question
        if wait == nil { startWaiting() }
        guard let asking else { return next() }
        guard asking.question != question, hurry == nil else { return }
        hurry = Task { [weak self, clock] in
            try? await clock.sleep(for: Self.patience)
            if !Task.isCancelled { self?.stopIfPassed(asking.ticket) }
        }
    }

    /// Wants no answer, and stops the question the engine has.
    func stop() {
        wanted = nil
        endWaiting()
        stopAsking()
    }

    /// Waits until no answer is wanted.
    func settle() async {
        while let asking { await asking.task.value }
    }

    private func startWaiting() {
        wait = Task { [weak self, clock, isBehindALine] in
            guard (try? await clock.sleep(for: TraceDelay.limit)) != nil else { return }
            let delay: TraceDelay = await isBehindALine() ? .line : .engine
            if !Task.isCancelled { self?.delayed(delay) }
        }
    }

    private func endWaiting() {
        wait?.cancel()
        wait = nil
    }

    private func next() {
        guard let wanted else { return }
        tickets += 1
        let ticket = tickets
        let task = Task { [weak self, source] in
            let height: TracedHeight
            do throws(EngineError) {
                height = try await source(wanted)
            } catch {
                height = .notKnown
            }
            self?.finish(ticket, with: height)
        }
        asking = Asking(ticket: ticket, question: wanted, task: task)
    }

    private func finish(_ ticket: Int, with height: TracedHeight) {
        guard let asking, asking.ticket == ticket else { return }
        self.asking = nil
        hurry?.cancel()
        hurry = nil
        if asking.question == wanted {
            wanted = nil
            endWaiting()
            answered(asking.question, height)
        }
        next()
    }

    private func stopIfPassed(_ ticket: Int) {
        hurry = nil
        guard let asking, asking.ticket == ticket, asking.question != wanted else { return }
        stopAsking()
        next()
    }

    private func stopAsking() {
        asking?.task.cancel()
        asking = nil
        hurry?.cancel()
        hurry = nil
    }
}
