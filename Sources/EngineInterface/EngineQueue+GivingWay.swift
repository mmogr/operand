extension EngineQueue {
    /// What the queue knows of the requests that give way, by ticket, and of
    /// those that stop them.
    struct Yielding {
        /// The requests that give way and are in line or in the engine.
        var givingWay: Set<Int> = []
        /// Those of them the engine has been given since it loaded.
        var begun: Set<Int> = []
        /// Those stopped to let another in, until each is asked again.
        var interrupted: Set<Int> = []
        /// The requests that stop those and have not ended.
        var stopping: Set<Int> = []
        /// What waits to be asked again, by the ticket it had, and what wakes it.
        var pauses: [Int: (window: CurveWindow, wake: @Sendable () -> Void)] = [:]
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
            yielding.givingWay.insert(ticket)
            let outcome = await asked.outcome
            yielding.givingWay.remove(ticket)
            if yielding.begun.remove(ticket) != nil { tries += 1 }
            guard yielding.interrupted.remove(ticket) != nil, case .failure(.cancelled) = outcome, !Task.isCancelled
            else {
                return try outcome.get().map(Tried.found) ?? .outOfTime
            }
            guard tries < Self.mostTries else { return .interrupted }
            try await quiet(ticket, in: window, on: clock)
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
    /// stop `ticket` in line or in the engine: a curve asks for heights
    /// several times as it is sampled, and would stop it at each. A cancel or
    /// a newer window ends the wait at once.
    private func quiet(_ ticket: Int, in window: CurveWindow, on clock: any Clock<Duration>) async throws(EngineError) {
        while true {
            let isQuiet = yielding.stopping.isEmpty
            let wait = Task {
                // It is woken once there is something to count from.
                guard isQuiet else { return await Self.untilCancelled() }
                try? await clock.sleep(for: Self.pause)
            }
            yielding.pauses[ticket] = (window, { wait.cancel() })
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

    /// Has each request that waits to be asked again count its pause anew.
    func wakeWhatPauses() {
        let woken = yielding.pauses.values
        yielding.pauses = [:]
        for pause in woken { pause.wake() }
    }

    /// Stops every request that gives way and is in line or in the engine.
    func stopWhatGivesWay() {
        for ticket in yielding.givingWay {
            yielding.interrupted.insert(ticket)
            curves[ticket]?.cancel()
        }
    }
}
