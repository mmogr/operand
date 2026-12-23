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

    /// The same, for the one task that made the request and awaits it. That
    /// task may be cancelled before it has come to await, and the request end
    /// before the cancel can reach it: it is given nothing then either.
    var outcomeForItsCaller: Result<Value, EngineError> {
        get async {
            let outcome = await outcome
            if case .failure(.superseded) = outcome { return outcome }
            return Task.isCancelled ? .failure(.cancelled) : outcome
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

/// One window of a curve, for every request made as it is sampled, as its
/// points are marked, or for one place it is traced at:
/// `EngineQueue.window(for:to:)` makes it, newer than each made before.
public struct CurveWindow: Hashable, Sendable {
    /// What its requests are for.
    public enum Purpose: Hashable, Sendable { case drawing, marking, tracing }

    let owner: RequestOwner
    let number: Int
    let purpose: Purpose
}
