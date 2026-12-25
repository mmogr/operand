import EngineInterface
import Worksheet

/// What a waiting line shows on the session, and Cancel. Each line that
/// waits has its delay measured on the session's clock, once for each
/// request it waits for, so a request asked again unchanged does not start
/// the delay again; once `LineProgress.delay` has passed and the line still
/// waits for it, the line is overdue (`Overdue`). Every rule of what the
/// line then shows is the model's.
extension Session {
    /// What `line` shows while it waits, or `nil` (`Overdue.progress`).
    public func progress(of line: Worksheet::Line) -> LineProgress? {
        overdue.progress(of: line, engine: engineState)
    }

    /// Cancels what the line `id` waits for: the line shows no value and
    /// asks nothing until it changes (`History.stopping(_:_:)`), and what
    /// it was started on is cancelled. No step is made.
    public func cancel(_ id: LineID) {
        guard case .waiting(let request) = history.present.line(id)?.state else { return }
        history = history.stopping(id, request)
        follow()
    }

    /// Starts measuring the delay of each line that waits for something it
    /// is not measured for, and stops measuring each line that no longer
    /// waits for what it was measured for.
    func measure() {
        let worksheet = history.present
        overdue.follow(worksheet)
        let waits = Dictionary(uniqueKeysWithValues: worksheet.asking.map { ($0.line, $0.request) })
        for (line, delay) in delays where waits[line] != delay.request {
            delay.sleep.cancel()
            delays[line] = nil
        }
        for (line, request) in waits where delays[line] == nil {
            let clock = clock
            let sleep = Task { [weak self] in
                do {
                    try await clock.sleep(for: LineProgress.delay)
                } catch {
                    return
                }
                self?.passed(line, request)
            }
            delays[line] = (request, sleep)
        }
    }

    /// The delay has passed for the line `id`, measured from when it began
    /// to wait for `request`.
    private func passed(_ id: LineID, _ request: EngineRequest) {
        takingIn { overdue.passed(id, request, in: history.present) }
    }

    /// Follows the engine's state, for as long as the session is kept.
    func watch(_ engine: any Engine) {
        Task { [weak self] in
            for await state in await engine.states() {
                guard let self else { return }
                self.takingIn { self.engineState = state }
            }
        }
    }
}
