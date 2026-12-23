/// A request for a result submitted to `EngineQueue`.
public typealias Calculation = Submission<EngineResult>

/// A request submitted to `EngineQueue`, for a `Value`.
public struct Submission<Value: Sendable>: Sendable {
    let task: Task<Result<Value, EngineError>, Never>

    /// What the engine gave, or why there is nothing. Every await gives the
    /// same. Cancelling a task that awaits it cancels the request.
    public var result: Value {
        get async throws(EngineError) {
            let task = task
            return try await withTaskCancellationHandler {
                await task.value
            } onCancel: {
                task.cancel()
            }.get()
        }
    }

    /// Cancels the request, unless it has ended.
    public func cancel() {
        task.cancel()
    }
}

/// One window of a curve, for every request for heights its sampling makes:
/// `EngineQueue.window(for:)` makes it, newer than each made before.
public struct CurveWindow: Hashable, Sendable {
    let owner: RequestOwner
    let number: Int
}
