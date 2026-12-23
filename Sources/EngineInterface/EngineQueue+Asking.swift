extension EngineQueue {
    /// What `ask` gives, in a task of its own, which a cancel reaches only
    /// while the engine loads, before it has begun on it.
    static func leftToEnd<Value: Sendable>(
        by engine: any Engine, _ ask: @escaping @Sendable (any Engine) async throws(EngineError) -> Value
    ) async throws(EngineError) -> Value {
        let asked = Task { await Self.outcome(of: { () async throws(EngineError) in try await ask(engine) }) }
        return try await withTaskCancellationHandler {
            await asked.value
        } onCancel: {
            Task { if await engine.state == .loading { asked.cancel() } }
        }.get()
    }

    /// Waits until `engine` has loaded, or could not; `false` if the task is
    /// cancelled first. It does not start the loading: something else must,
    /// as the app does when it opens, or it waits for a request that does.
    static func hasLoaded(_ engine: any Engine) async -> Bool {
        if await engine.state == .loading {
            for await state in await engine.states() where state != .loading { break }
        }
        return !Task.isCancelled
    }

    /// Waits until the task is cancelled.
    static func untilCancelled() async {
        let (never, held) = AsyncStream<Never>.makeStream()
        for await _ in never {}
        held.finish()
    }

    /// What `ask` gives, or `nil` if `clock` moves `limit` on before it ends,
    /// when it is cancelled.
    static func within<Value: Sendable>(
        _ limit: Duration, on clock: any Clock<Duration>,
        _ ask: @escaping @Sendable () async throws(EngineError) -> Value
    ) async throws(EngineError) -> Value? {
        let asked = Task { await Self.outcome(of: ask) }
        let timer = Task {
            guard (try? await clock.sleep(for: limit)) != nil else { return false }
            asked.cancel()
            return true
        }
        let outcome = await withTaskCancellationHandler {
            await asked.value
        } onCancel: {
            asked.cancel()
        }
        timer.cancel()
        let isLate = await timer.value
        if isLate, !Task.isCancelled, case .failure(.cancelled) = outcome { return nil }
        return try outcome.get()
    }

    private static func outcome<Value>(
        of ask: () async throws(EngineError) -> Value
    ) async -> Result<Value, EngineError> {
        do throws(EngineError) { return .success(try await ask()) } catch { return .failure(error) }
    }
}
