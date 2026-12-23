/// A request for a result submitted to `EngineQueue`.
public typealias Calculation = Submission<EngineResult>

/// A request submitted to `EngineQueue`, for a `Value`.
public struct Submission<Value: Sendable>: Sendable {
    let task: Task<Result<Value, EngineError>, Never>

    /// What the engine gave, or why there is nothing. Every await gives the
    /// same. Cancelling a task that awaits it cancels the request.
    public var result: Value {
        get async throws(EngineError) { try await outcome.get() }
    }

    /// The same, as a value.
    var outcome: Result<Value, EngineError> {
        get async {
            let task = task
            return await withTaskCancellationHandler {
                await task.value
            } onCancel: {
                task.cancel()
            }
        }
    }

    /// Cancels the request, unless it has ended.
    public func cancel() {
        task.cancel()
    }
}

/// What became of a request that gives way to others.
public enum Tried<Value: Sendable>: Sendable {
    case found(Value)
    /// It took the engine longer than it was given.
    case outOfTime
    /// It was stopped to let another request in, as often as it may be. Asked
    /// for again when less else is asked, it may be found.
    case interrupted
}

extension Tried: Equatable where Value: Equatable {}

/// One window of a curve, for every request made as it is sampled, or as its
/// points are marked: `EngineQueue.window(for:to:)` makes it, newer than each
/// made before.
public struct CurveWindow: Hashable, Sendable {
    /// What its requests are for.
    public enum Purpose: Hashable, Sendable { case drawing, marking }

    let owner: RequestOwner
    let number: Int
    let purpose: Purpose
}
