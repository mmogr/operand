import Operations

/// Every request to the engine, from every part of the app. The engine is
/// given them one at a time, in the order they were submitted.
///
/// - A request for an owner supersedes that owner's earlier request, if the
///   earlier one has not ended. The earlier one's result throws
///   `.superseded`. If the engine had not been given it, it never is, and
///   the result throws without waiting for the requests before it; if the
///   engine had it, the result throws once the engine has stopped it.
/// - A cancelled request's result throws `.cancelled`, on the same terms.
/// - A request with an expression or an argument past the encoded form's
///   bounds throws `.failed(.tooLarge)` at once, and one without an argument
///   for each of its operation's parameters `.failed(.argumentsDoNotFit)`;
///   the engine never sees either. Each still supersedes its owner's
///   earlier request.
/// - The engine is given a request once it has ended every request it was
///   given before. A request it was given ends when `calculate` returns or
///   throws, so it has stopped a superseded or cancelled request before it
///   is given the next.
/// - Otherwise the result is the engine's result or its sentence, but a
///   result of an operation that is checked (`mustBeChecked`) that says it
///   was not throws `.failed(.checkFailed)`: an answer that could not be
///   confirmed is not given. A request cancelled or superseded before it
///   ended is never given a result, even one the engine finished.
public actor EngineQueue {
    private let engine: any Engine
    /// The requests not yet given to the engine, by ticket, in the order
    /// they were submitted.
    private var pending: [Int] = []
    /// The requests in `pending` that are waiting for their turn.
    private var waiting: [Int: CheckedContinuation<Bool, Never>] = [:]
    /// The request the engine has, if any.
    private var running: Int?
    /// Each owner's latest request that has not ended.
    private var latest: [RequestOwner: (ticket: Int, task: Task<Result<EngineResult, EngineError>, Never>)] = [:]
    /// Requests superseded before they ended.
    private var superseded: Set<Int> = []
    private var tickets = 0

    public init(_ engine: any Engine) {
        self.engine = engine
    }

    public var state: EngineState {
        get async { await engine.state }
    }

    /// Puts `request` in line for the engine, after every request submitted
    /// before it.
    public func submit(_ request: EngineRequest, for owner: RequestOwner) -> Calculation {
        if let earlier = latest.removeValue(forKey: owner) {
            superseded.insert(earlier.ticket)
            earlier.task.cancel()
        }
        guard request.fitsItsOperation else { return Calculation(task: Task { .failure(.failed(.argumentsDoNotFit)) }) }
        guard request.isWithinBounds else { return Calculation(task: Task { .failure(.failed(.tooLarge)) }) }
        tickets += 1
        let ticket = tickets
        pending.append(ticket)
        let task = Task { await self.work(request, ticket: ticket, owner: owner) }
        latest[owner] = (ticket, task)
        return Calculation(task: task)
    }

    private func work(
        _ request: EngineRequest, ticket: Int, owner: RequestOwner
    ) async -> Result<
        EngineResult, EngineError
    > {
        var outcome: Result<EngineResult, EngineError> = .failure(.cancelled)
        if await turn(ticket) {
            if !Task.isCancelled {
                do throws(EngineError) {
                    let result = try await engine.calculate(request)
                    // An answer that could not be confirmed is not given.
                    if result.check == .unchecked, Self.mustBeChecked.contains(request.operation) {
                        throw .failed(.checkFailed)
                    }
                    outcome = .success(result)
                } catch {
                    outcome = .failure(error)
                }
            }
            running = nil
            advance()
        }
        if latest[owner]?.ticket == ticket { latest[owner] = nil }
        if superseded.remove(ticket) != nil { return .failure(.superseded) }
        return Task.isCancelled ? .failure(.cancelled) : outcome
    }

    /// The operations whose results are checked before they are given: a
    /// solution substituted back, an antiderivative differentiated.
    static let mustBeChecked: Set<OperationID> = [.solve, .integrate]

    /// Waits until the engine is free and every request before this one
    /// has been given to it or has left the line; `false` if the task is
    /// cancelled first.
    private func turn(_ ticket: Int) async -> Bool {
        await withTaskCancellationHandler {
            await withCheckedContinuation { (turn: CheckedContinuation<Bool, Never>) in
                waiting[ticket] = turn
                if Task.isCancelled { leave(ticket) } else { advance() }
            }
        } onCancel: {
            Task { await self.leave(ticket) }
        }
    }

    /// Takes a request that has not been given to the engine out of the
    /// line.
    private func leave(_ ticket: Int) {
        guard let index = pending.firstIndex(of: ticket) else { return }
        pending.remove(at: index)
        waiting.removeValue(forKey: ticket)?.resume(returning: false)
        advance()
    }

    /// Gives the engine the first request in line, if the engine is free
    /// and that request is waiting for its turn.
    private func advance() {
        guard running == nil, let first = pending.first, let turn = waiting.removeValue(forKey: first) else { return }
        pending.removeFirst()
        running = first
        turn.resume(returning: true)
    }
}

/// A request submitted to `EngineQueue`.
public struct Calculation: Sendable {
    let task: Task<Result<EngineResult, EngineError>, Never>

    /// The engine's result, or why there is none. Every await gives the
    /// same. Cancelling a task that awaits it cancels the request.
    public var result: EngineResult {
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
