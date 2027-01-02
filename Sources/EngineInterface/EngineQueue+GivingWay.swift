extension EngineQueue {
    /// What the queue knows of the requests that give way, by ticket, and of
    /// what may stop them.
    struct Yielding {
        /// The requests that give way and are in line or in the engine.
        var givingWay: [Int: Line] = [:]
        /// Those of them the engine has been given since it loaded.
        var begun: Set<Int> = []
        /// Those stopped to let another in, until each is asked again.
        var interrupted: Set<Int> = []
        /// The line of every request in one or in the engine, of any kind.
        var inLine: [Int: Line] = [:]
        /// What waits to be asked again, by the ticket it had.
        var pauses: [Int: Pause] = [:]
    }

    /// A wait to be asked again, for a `line`, and what wakes it.
    struct Pause {
        let window: CurveWindow
        let line: Line
        let wake: @Sendable () -> Void
    }

    /// Puts `ask` in `line` as a request that gives way: `stopWhatGivesWay`
    /// stops it, and it is asked again once it is `quiet`, until the engine
    /// has begun on it `mostTries` times. Each try has the whole of its
    /// `limit` on `clock`, from when the engine begins on it: the wait for its
    /// turn, and for the engine to load, is no part of it. A stop before then
    /// is no try.
    func givingWay<Value>(
        in window: CurveWindow, to line: Line, within limit: Duration, on clock: any Clock<Duration>,
        _ ask: @escaping @Sendable (any Engine) async throws(EngineError) -> Value
    ) async throws(EngineError) -> Tried<Value> {
        var tries = 0
        while true {
            let ticket = tickets + 1
            let asked = submit(in: window, to: line) { engine throws(EngineError) in
                guard await Self.hasLoaded(engine), await self.begins(ticket) else { throw .cancelled }
                return try await Self.within(limit, on: clock) { () async throws(EngineError) in try await ask(engine) }
            }
            yielding.givingWay[ticket] = line
            let outcome = await asked.outcomeForItsCaller
            yielding.givingWay[ticket] = nil
            if yielding.begun.remove(ticket) != nil { tries += 1 }
            guard yielding.interrupted.remove(ticket) != nil, case .failure(.cancelled) = outcome, !Task.isCancelled
            else {
                return try outcome.get().map(Tried.found) ?? .outOfTime
            }
            guard tries < Self.mostTries else { return .interrupted }
            try await quiet(ticket, in: window, for: line, on: clock)
        }
    }

    /// The result `request` asks for, as `submit` gives it, with the decimals of an answer
    /// of several cases or unknowns (`EngineResult.decimalsToAsk`): for a `window` made to
    /// mark a graph, and not for a line. It waits while any for a line does and gives way to
    /// one, and goes ahead of heights as a trace does; or where it `isSlow` after every
    /// other request, as slow points do. It is superseded and cancelled as those are.
    public func result(
        of request: EngineRequest, in window: CurveWindow, isSlow: Bool, within limit: Duration,
        on clock: any Clock<Duration>
    ) async throws(EngineError) -> Tried<EngineResult> {
        try begin(window)
        if let refusal = request.refusal { throw .failed(refusal) }
        return try await givingWay(
            in: window, to: isSlow ? .slowPoints : .traces, within: limit, on: clock
        ) { engine throws(EngineError) in
            let result = try await Self.result(of: request, from: engine)
            guard let decimals = result.decimalsToAsk, decimals.isWithinBounds else { return result }
            do throws(EngineError) {
                return result.taking(formsOf: try await engine.forms(decimals)) ?? result
            } catch {
                guard case .failed = error else { throw error }
                return result
            }
        }
    }

    /// How often the engine begins on a request that gives way before it is
    /// given up, and how long the requests that stop it have been quiet before
    /// it is asked again. Both are choices.
    static let mostTries = 3
    static let pause = Duration.milliseconds(250)

    /// Takes in that the engine is about to begin on `ticket`, or is `false`
    /// if it has been stopped.
    private func begins(_ ticket: Int) -> Bool {
        guard !yielding.interrupted.contains(ticket) else { return false }
        yielding.begun.insert(ticket)
        return true
    }

    /// Waits until `pause` has gone by on `clock` with no request that would
    /// stop `ticket`, which is for `line`, in line or in the engine: a curve
    /// asks for heights several times as it is sampled, and would stop slow
    /// points at each. A cancel or a newer window ends the wait at once.
    private func quiet(
        _ ticket: Int, in window: CurveWindow, for line: Line, on clock: any Clock<Duration>
    ) async throws(EngineError) {
        while true {
            let isQuiet = !yielding.inLine.values.contains { $0.stops(line) }
            let wait = Task {
                // It is woken once there is something to count from.
                guard isQuiet else { return await Self.untilCancelled() }
                try? await clock.sleep(for: Self.pause)
            }
            yielding.pauses[ticket] = Pause(window: window, line: line) { wait.cancel() }
            await withTaskCancellationHandler {
                await wait.value
            } onCancel: {
                wait.cancel()
            }
            let isWhole = yielding.pauses.removeValue(forKey: ticket) != nil
            try begin(window)
            if isQuiet, isWhole { return }
        }
    }

    /// Has each request that waits to be asked again, and that one in `line`
    /// would stop, count its pause anew.
    func wakeWhatPauses(for line: Line) {
        for (ticket, pause) in yielding.pauses where line.stops(pause.line) {
            yielding.pauses[ticket] = nil
            pause.wake()
        }
    }

    /// Stops every request that gives way to one in `line` and is in line or in
    /// the engine.
    func stopWhatGivesWay(to line: Line) {
        for (ticket, its) in yielding.givingWay where line.stops(its) {
            yielding.interrupted.insert(ticket)
            curves[ticket]?.cancel()
        }
    }
}
