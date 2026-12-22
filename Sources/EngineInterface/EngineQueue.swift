import Operations

/// Every request to the engine, from every part of the app. The engine is
/// given them one at a time, in the order they were submitted, but for
/// requests for a curve's heights, which go after all others.
///
/// - A request for a result, or for its other forms, supersedes its owner's
///   earlier one, if that has not ended. The earlier one's result throws
///   `.superseded`. If the engine had not been given it, it never is, and
///   the result throws without waiting for the requests before it; if the
///   engine had it, the result throws once the engine has stopped it.
/// - A request for a result's other forms (`FormsRequest`) gives way: a
///   request for a result, for any owner, supersedes every one that has not
///   ended. So a slow one never holds up what a line waits for.
/// - A request for heights (`HeightsRequest`) waits while any other request
///   does, so a line goes ahead of a curve; what waits keeps its place, and
///   is sampled once the lines have their results. One the engine has begun
///   is left to end, for a result, a newer window or a cancel: the engine
///   bounds its work, and putting its state back after an interrupt takes
///   longer than most. Its caller still gets `.superseded` or `.cancelled`.
/// - A request for heights is for one window of a curve (`CurveWindow`), and
///   supersedes only those for older windows of it. Once a newer window has
///   asked, an older one's next request throws `.superseded` at once.
///   Requests for heights and for results never supersede one another,
///   whatever their owners.
/// - A cancelled request's result throws `.cancelled`, on the same terms.
/// - A request with an expression or an argument past the encoded form's
///   bounds throws `.failed(.tooLarge)` at once, and one without an argument
///   for each of its operation's parameters `.failed(.argumentsDoNotFit)`;
///   the engine never sees either. Each still supersedes its owner's
///   earlier request.
/// - The engine is given a request once it has ended every request it was
///   given before. A request it was given ends when the engine's method
///   returns or throws, so it has stopped a superseded or cancelled request before it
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
    /// The requests for heights not yet given to the engine, likewise.
    private(set) var samplings: [Int] = []
    /// The requests in `pending` or `samplings` that are waiting for their
    /// turn.
    private var waiting: [Int: CheckedContinuation<Bool, Never>] = [:]
    /// The request the engine has, if any.
    private var running: Int?
    /// Each owner's latest request, but for heights, that has not ended.
    private var latest: [RequestOwner: (ticket: Int, cancel: @Sendable () -> Void)] = [:]
    /// The requests for heights that have not ended, by ticket.
    private var curves: [Int: (window: CurveWindow, cancel: @Sendable () -> Void)] = [:]
    /// The number of each curve's newest window that has asked for heights.
    private var newest: [RequestOwner: Int] = [:]
    /// How many windows have been made.
    private var windows = 0
    /// Requests superseded before they ended.
    private var superseded: Set<Int> = []
    /// The requests for other forms that have not ended, by ticket.
    private var fetches: [Int: Task<Result<EngineResult, EngineError>, Never>] = [:]
    private var tickets = 0

    public init(_ engine: any Engine) {
        self.engine = engine
    }

    public var state: EngineState {
        get async { await engine.state }
    }

    /// Puts `request` in line for the engine, after every request submitted
    /// before it but those for other forms, which it supersedes.
    public func submit(_ request: EngineRequest, for owner: RequestOwner) -> Calculation {
        var refusal: Sentence?
        if !request.fitsItsOperation {
            refusal = .argumentsDoNotFit
        } else if !request.isWithinBounds {
            refusal = .tooLarge
        }
        if refusal == nil {
            for (ticket, fetch) in fetches {
                superseded.insert(ticket)
                fetch.cancel()
            }
        }
        return enqueue(for: owner, refusal: refusal) { engine throws(EngineError) in
            let result = try await engine.calculate(request)
            // An answer that could not be confirmed is not given.
            if result.check == .unchecked, Self.mustBeChecked.contains(request.operation) {
                throw .failed(.checkFailed)
            }
            return result
        }
    }

    /// Puts a request for the other forms of a result in line, as `submit`
    /// does a request for a result. It supersedes its owner's earlier
    /// request; its owner's next, and a request for a result for any owner,
    /// supersede it.
    public func submit(_ request: FormsRequest, for owner: RequestOwner) -> Calculation {
        let refusal: Sentence? = request.isWithinBounds ? nil : .tooLarge
        let fetch = enqueue(for: owner, refusal: refusal) { engine throws(EngineError) in
            try await engine.forms(request)
        }
        if refusal == nil { fetches[tickets] = fetch.task }
        return fetch
    }

    /// The next window of the curve `owner`, newer than each made before it.
    /// Make one each time the curve is sampled anew, for another window, a
    /// new value or a change of the line, and use it for every request of
    /// that sampling. The windows before it are left alone until it asks.
    public func window(for owner: RequestOwner) -> CurveWindow {
        windows += 1
        return CurveWindow(owner: owner, number: windows)
    }

    /// The heights `request` asks for, for one `window` of a curve, once
    /// every request of another kind has ended. It supersedes those of the
    /// curve's older windows, and throws `.superseded` if a newer one has
    /// asked. Cancelling the task that awaits it cancels it, and one made by
    /// a cancelled task changes nothing.
    public func heights(_ request: HeightsRequest, in window: CurveWindow) async throws(EngineError) -> [Double?] {
        guard !Task.isCancelled else { throw .cancelled }
        guard window.number >= newest[window.owner] ?? 0 else { throw .superseded }
        newest[window.owner] = window.number
        for (ticket, older) in curves where older.window.owner == window.owner && older.window.number < window.number {
            superseded.insert(ticket)
            older.cancel()
        }
        guard (try? request.encoded()) != nil else { throw .failed(.tooLarge) }
        tickets += 1
        samplings.append(tickets)
        let sampling = start(tickets) { engine throws(EngineError) in try await Self.leftToEnd(request, by: engine) }
        curves[tickets] = (window, sampling.cancel)
        return try await sampling.result
    }

    /// The heights, in a task of their own, which a cancel reaches only while
    /// the engine loads, before it has begun on them.
    private static func leftToEnd(
        _ request: HeightsRequest, by engine: any Engine
    ) async throws(EngineError) -> [Double?] {
        let asked = Task {
            do throws(EngineError) {
                return Result<[Double?], EngineError>.success(try await engine.heights(request))
            } catch {
                return .failure(error)
            }
        }
        return try await withTaskCancellationHandler {
            await asked.value
        } onCancel: {
            Task { if await engine.state == .loading { asked.cancel() } }
        }.get()
    }

    /// Puts `ask` in line for `owner`, superseding the owner's earlier
    /// request, or refuses it at once with `refusal`.
    private func enqueue(
        for owner: RequestOwner, refusal: Sentence?,
        _ ask: @escaping @Sendable (any Engine) async throws(EngineError) -> EngineResult
    ) -> Calculation {
        if let earlier = latest.removeValue(forKey: owner) {
            superseded.insert(earlier.ticket)
            earlier.cancel()
        }
        if let refusal { return Calculation(task: Task { .failure(.failed(refusal)) }) }
        tickets += 1
        pending.append(tickets)
        let calculation = start(tickets, for: owner, ask)
        latest[owner] = (tickets, calculation.cancel)
        return calculation
    }

    /// Starts the task that asks the engine once `ticket`, which is in line,
    /// has its turn.
    private func start<Value>(
        _ ticket: Int, for owner: RequestOwner? = nil,
        _ ask: @escaping @Sendable (any Engine) async throws(EngineError) -> Value
    ) -> Submission<Value> {
        Submission(task: Task { await self.work(ask, ticket: ticket, owner: owner) })
    }

    private func work<Value>(
        _ ask: @Sendable (any Engine) async throws(EngineError) -> Value, ticket: Int, owner: RequestOwner?
    ) async -> Result<Value, EngineError> {
        var outcome: Result<Value, EngineError> = .failure(.cancelled)
        if await turn(ticket) {
            if !Task.isCancelled {
                do throws(EngineError) {
                    outcome = .success(try await ask(engine))
                } catch {
                    outcome = .failure(error)
                }
            }
            running = nil
            advance()
        }
        if let owner, latest[owner]?.ticket == ticket { latest[owner] = nil }
        fetches[ticket] = nil
        curves[ticket] = nil
        if superseded.remove(ticket) != nil { return .failure(.superseded) }
        return Task.isCancelled ? .failure(.cancelled) : outcome
    }

    /// The operations whose results are checked before they are given: a
    /// solution or an eigenvalue substituted back, an antiderivative
    /// differentiated.
    static let mustBeChecked: Set<OperationID> = [.solve, .integrate, .eigenvalues]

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
        if let index = pending.firstIndex(of: ticket) {
            pending.remove(at: index)
        } else if let index = samplings.firstIndex(of: ticket) {
            samplings.remove(at: index)
        } else {
            return
        }
        waiting.removeValue(forKey: ticket)?.resume(returning: false)
        advance()
    }

    /// Gives the engine the first request in line, or the first for heights
    /// when there is no other, if the engine is free and that request is
    /// waiting for its turn.
    private func advance() {
        guard running == nil, let first = pending.first ?? samplings.first,
            let turn = waiting.removeValue(forKey: first)
        else { return }
        if pending.isEmpty { samplings.removeFirst() } else { pending.removeFirst() }
        running = first
        turn.resume(returning: true)
    }
}
