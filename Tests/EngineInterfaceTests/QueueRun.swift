import TestSupport

@testable import EngineInterface

struct Diverged: Error, CustomStringConvertible {
    let description: String
}

/// One queue with its engine, clock and model. Each thing done to the queue is
/// done to the model too, and then all must be as the model says.
final class QueueRun {
    typealias Window = (real: CurveWindow, model: QueueModel.Window)

    let name: String
    let engine = SteppedEngine()
    let clock = TestClock()
    let queue: EngineQueue
    let outcomes = Outcomes()
    var model = QueueModel()
    var cancels: [Int: @Sendable () -> Void] = [:]
    var windows: [Window] = []
    var log: [String] = []

    init(_ name: String) {
        self.name = name
        queue = EngineQueue(engine)
    }

    var trail: String { "\(name)\nlast steps:\n" + log.suffix(45).joined(separator: "\n") }

    /// What is not as the model says, or `nil`.
    func mismatch() async -> String? {
        if let mismatch = await mismatchInTheEngine() { return mismatch }
        let lines = await queue.lines
        let counts = EngineQueue.Line.allCases.map { lines[$0, default: []].count }
        if counts != model.lines.map(\.count) { return "the lines hold \(counts), the model's \(model.lines)" }
        let sleeping = await clock.sleeping
        if sleeping != model.sleepers { return "\(sleeping) sleeps on the clock, the model \(model.sleepers)" }
        let got = await outcomes.all
        for (number, request) in model.requests.enumerated() {
            var expected: String?
            if case .done(let outcome) = request.status { expected = outcome }
            if got[number] != expected {
                return "\(request.kind) \(number) came to \(got[number] ?? "nothing"), the model \(request.status)"
            }
        }
        return nil
    }

    private func mismatchInTheEngine() async -> String? {
        let open = await engine.open
        guard open.count <= 1 else { return "the engine has \(open.count) calls at once: \(open)" }
        if let call = open.first { model.reconcile(with: call.key) }
        guard let call = open.first, let running = model.running else {
            let isIdle = open.isEmpty && model.running == nil
            return isIdle ? nil : "the engine has \(open), the model \(model.running.map(String.init) ?? "none")"
        }
        let kind = model.requests[running].kind
        let isTheSame = call.key == running && call.kind == kind.inTheEngine && call.told == model.isTold(running)
        return isTheSame ? nil : "the engine has \(call), the model \(kind) \(running)"
    }

    /// Waits until all is as the model says, and still is a moment later.
    func settle() async throws {
        let end = ContinuousClock.now + .seconds(45)
        var held = 0
        var turns = 0
        while held < 3 {
            if let mismatch = await mismatch() {
                held = 0
                if ContinuousClock.now > end { throw Diverged(description: "\(mismatch)\n\(trail)") }
            } else {
                held += 1
            }
            turns += 1
            if turns.isMultiple(of: 20) || held == 2 {
                try? await Task.sleep(for: .microseconds(300))
            } else {
                await Task.yield()
            }
        }
    }

    func window(of owner: Int, to purpose: QueueModel.Purpose = .drawing) async -> Window {
        let real = await queue.window(for: RequestOwner(owner), to: purpose.inTheQueue)
        let made = (real, QueueModel.Window(owner: owner, number: windows.count + 1, purpose: purpose))
        windows.append(made)
        return made
    }

    @discardableResult
    func line(for owner: Int, refused: Bool = false) async throws -> Int {
        let number = model.line(owner: owner, refused: refused)
        log.append("\(number): \(refused ? "refused " : "")line for \(owner)")
        let outcomes = outcomes
        if refused {
            let calculation = await queue.submit(Numbered.refused(number), for: RequestOwner(owner))
            Task {
                do throws(EngineError) {
                    _ = try await calculation.result
                    await outcomes.record(number, "WRONG ANSWER")
                } catch {
                    await outcomes.record(
                        number, error == .failed(.argumentsDoNotFit) ? "failed(argumentsDoNotFit)" : "\(error)")
                }
            }
        } else {
            let calculation = await queue.submit(Numbered.line(number), for: RequestOwner(owner))
            cancels[number] = { calculation.cancel() }
            Task { await outcomes.record(number, await Numbered.outcome(of: calculation, number)) }
        }
        try await settle()
        return number
    }

    @discardableResult
    func forms(for owner: Int) async throws -> Int {
        let number = model.forms(owner: owner)
        log.append("\(number): forms for \(owner)")
        let outcomes = outcomes
        let calculation = await queue.submit(Numbered.forms(number), for: RequestOwner(owner))
        cancels[number] = { calculation.cancel() }
        Task { await outcomes.record(number, await Numbered.outcome(of: calculation, number)) }
        try await settle()
        return number
    }

    @discardableResult
    func curve(_ kind: QueueModel.Kind, in window: Window) async throws -> Int {
        let number = model.curve(kind, in: window.model)
        log.append("\(number): \(kind) in \(window.model)")
        let (queue, outcomes, clock, real) = (queue, outcomes, clock, window.real)
        let task = Task {
            switch kind {
            case .heights: await outcomes.record(number, await Numbered.heights(number, in: real, queue))
            case .trace:
                await outcomes.record(
                    number, await Numbered.trace(number, in: real, queue, within: QueueModel.limit, on: clock))
            case .points: await outcomes.record(number, await Numbered.points(number, in: real, queue))
            default:
                await outcomes.record(
                    number, await Numbered.slow(number, in: real, queue, within: QueueModel.limit, on: clock))
            }
        }
        cancels[number] = { task.cancel() }
        try await settle()
        return number
    }

    func cancel(_ number: Int) async throws {
        log.append("cancel \(number), \(model.requests[number].status.name)")
        model.cancel(number)
        cancels[number]?()
        try await settle()
    }

    /// The engine's call ends: stopped, if it was told to stop and `stopping`,
    /// or with its answer.
    func engineEnds(stopping: Bool = true) async throws {
        guard let running = model.running else { return }
        guard let answered = await engine.step(stopping: stopping) else {
            throw Diverged(description: "the engine holds no call\n\(trail)")
        }
        log.append("the engine ends \(running), \(answered ? "with its answer" : "stopped")")
        model.engineEnds(answered: answered)
        try await settle()
    }

    /// Ends what the engine has, if it has been told to stop.
    func endStopped() async throws {
        if let running = model.running, model.isTold(running) { try await engineEnds() }
    }

    func move(_ duration: Duration) async throws {
        log.append("the clock moves \(duration)")
        await clock.move(by: duration)
        model.clock(duration)
        try await settle()
    }

    func outcome(_ number: Int) async -> String? { await outcomes.all[number] }

    func drain() async throws {
        var turns = 0
        while !model.requests.allSatisfy(\.isDone) {
            turns += 1
            if turns > 5_000 { throw Diverged(description: "it never drained\n\(trail)") }
            if model.running != nil { try await engineEnds() } else { try await move(QueueModel.pause) }
        }
    }

    /// The newest window made of each curve for each purpose.
    var current: [Int: [QueueModel.Purpose: Window]] = [:]

    /// A window drawn from `random`: mostly the curve's newest for the purpose,
    /// now and then a new one, or any old one.
    func drawnWindow(_ random: inout SplitMix, churn: Int, for kind: QueueModel.Kind) async -> Window {
        let owner = random.below(churn > 20 ? 2 : 4)
        let purpose: QueueModel.Purpose =
            switch kind {
            case .trace: .tracing
            case .heights: .drawing
            default: random.below(2) == 0 ? .marking : .drawing
            }
        let draw = random.below(100)
        if draw < 4, !windows.isEmpty { return windows[random.below(windows.count)] }
        if draw >= 4 + churn, let window = current[owner]?[purpose] { return window }
        let made = await window(of: owner, to: purpose)
        current[owner, default: [:]][purpose] = made
        return made
    }

    /// One thing drawn from `random`. `churn` is how often, in a hundred, a
    /// request for a curve is in a new window.
    func step(_ random: inout SplitMix, churn: Int) async throws {
        let draw = random.below(100)
        if draw < 50 {
            let kinds: [QueueModel.Kind] = [
                .line, .forms, .trace, .trace, .heights, .heights, .points, .slow, .slow,
            ]
            return try await ask(kinds[random.below(kinds.count)], &random, churn: churn)
        }
        if draw < 58 {
            let open = cancels.keys.sorted().filter { !model.requests[$0].isDone }
            return open.isEmpty ? () : try await cancel(open[random.below(open.count)])
        }
        if draw < 86 { return try await engineEnds(stopping: random.below(4) != 0) }
        try await move(.milliseconds([50, 125, 250, 250, 500, 1_000][random.below(6)]))
    }

    private func ask(_ kind: QueueModel.Kind, _ random: inout SplitMix, churn: Int) async throws {
        switch kind {
        case .line: try await line(for: 100 + random.below(3), refused: random.below(8) == 0)
        case .forms: try await forms(for: 100 + random.below(3))
        default:
            try await curve(kind, in: await drawnWindow(&random, churn: churn, for: kind))
        }
    }
}

extension QueueModel.Kind {
    fileprivate var inTheEngine: SteppedEngine.Kind {
        switch self {
        case .line: .line
        case .forms: .forms
        case .trace: .trace
        case .heights: .heights
        case .points, .slow: .points
        }
    }
}

extension QueueModel.Purpose {
    fileprivate var inTheQueue: CurveWindow.Purpose {
        switch self {
        case .drawing: .drawing
        case .marking: .marking
        case .tracing: .tracing
        }
    }
}

extension QueueModel.Request {
    var isDone: Bool { if case .done = status { true } else { false } }
}
