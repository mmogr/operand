import Operations

/// Every request to the engine, from every part of the app. The engine is
/// given them one at a time, in the order they were submitted, but that
/// requests of a kind that can wait go after every one of a kind that cannot
/// (`Line`).
///
/// - A request for a result, or for its other forms, supersedes its owner's
///   earlier one, if that has not ended. The earlier one's result throws
///   `.superseded`. If the engine had not been given it, it never is, and
///   the result throws without waiting for the requests before it; if the
///   engine had it, the result throws once the engine has stopped it.
/// - A request for a result's other forms (`FormsRequest`) gives way: a
///   request for a result, for any owner, supersedes every one that has not
///   ended. So a slow one never holds up what a line waits for.
/// - A request for heights (`HeightsRequest`) waits while any for a result or
///   its other forms does, so a line goes ahead of a curve; what waits keeps its place, and
///   is sampled once the lines have their results. One the engine has begun
///   is left to end, for a result, a newer window or a cancel: the engine
///   bounds its work, and putting its state back after an interrupt takes
///   longer than most. Its caller still gets `.superseded` or `.cancelled`.
/// - A request for the height a trace shows (`trace(_:in:within:on:)`) waits
///   while any for a result or its other forms does, and goes ahead of any for
///   heights, but that heights which wait go before a second trace: a finger
///   moving along a curve asks for one after another, and would keep every
///   curve waiting. It gives way to one for a result or its other forms as
///   slow points do, and heights go before it while it waits for `pause`.
/// - A request for a result that is for the graph
///   (`result(of:in:isSlow:within:on:)`) is one for a trace to all of these, or for
///   slow points where it `isSlow`: so it gives way to every line.
/// - A request for the points marked on a curve (`PointsRequest`) waits while
///   any for a result, a trace or heights does, for as long as they are asked
///   for: a finger that keeps moving along a curve keeps it waiting. It is
///   left to end as one for heights is: the engine bounds its work too. One
///   that may take long (`slowPoints(_:in:within:on:)`) waits while any other
///   does, and gives way: a request of any other kind but for points stops one
///   the engine has, and takes one that waits out of the line. What gives way
///   is asked again once none of those that stop it has been in line or in the
///   engine for `pause`.
/// - A request for heights or for points is for one window of a curve
///   (`CurveWindow`), and supersedes only those for older windows of it. One
///   made to mark the curve supersedes none made to draw it. Once a newer
///   window has asked, an older one's next request throws `.superseded` at
///   once.
///   Requests for a curve and for results never supersede one another,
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
    /// The lines that requests wait in, in order of which goes first: the
    /// engine is given the first request of the first line that has one, and
    /// `allCases` is read for that order. A case is added where its requests
    /// go.
    enum Line: CaseIterable {
        /// Those for a result and for its other forms.
        case results
        case traces, heights, points, slowPoints

        /// Whether its requests stop those in `other` that give way. Those of
        /// each line before `other` do, but for points.
        func stops(_ other: Line) -> Bool {
            self != .points && Self.allCases.prefix { $0 != other }.contains(self)
        }
    }
    /// The requests not yet given to the engine, by ticket, in the order
    /// they were submitted.
    private(set) var lines: [Line: [Int]] = [:]
    /// The requests in `lines` that are waiting for their turn.
    private var waiting: [Int: CheckedContinuation<Bool, Never>] = [:]
    /// The request the engine has, if any.
    private var running: Int?
    /// Whether the last request the engine was given was a trace.
    private var followsTrace = false
    /// Each owner's latest request, but for heights and points, that has not
    /// ended.
    private var latest: [RequestOwner: (ticket: Int, cancel: @Sendable () -> Void)] = [:]
    /// The requests for a curve that have not ended, by ticket.
    private(set) var curves: [Int: (window: CurveWindow, cancel: @Sendable () -> Void)] = [:]
    /// The requests that give way, and those that stop them.
    var yielding = Yielding()
    /// The number of each curve's newest window that has asked, to draw it and
    /// to mark it.
    private var newest: [RequestOwner: [CurveWindow.Purpose: Int]] = [:]
    /// How many windows have been made.
    private var windows = 0
    /// Requests superseded before they ended.
    private var superseded: Set<Int> = []
    /// The requests for other forms that have not ended, by ticket.
    private var fetches: [Int: Task<Result<EngineResult, EngineError>, Never>] = [:]
    private(set) var tickets = 0

    public init(_ engine: any Engine) {
        self.engine = engine
    }

    public var state: EngineState {
        get async { await engine.state }
    }

    /// Whether a request for a result, or for its other forms, is in line or in
    /// the engine: every request for a curve goes after it.
    public var isWorkingALineOut: Bool { self.yielding.inLine.values.contains(.results) }

    /// Puts `request` in line for the engine, after every request submitted
    /// before it but those for other forms, which it supersedes.
    public func submit(_ request: EngineRequest, for owner: RequestOwner) -> Calculation {
        let refusal = request.refusal
        if refusal == nil {
            for (ticket, fetch) in fetches {
                superseded.insert(ticket)
                fetch.cancel()
            }
        }
        return enqueue(for: owner, refusal: refusal) { engine throws(EngineError) in
            try await Self.result(of: request, from: engine)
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
    /// that sampling, and likewise one for `marking` each time its points are
    /// marked. The windows before it are left alone until it asks.
    public func window(for owner: RequestOwner, to purpose: CurveWindow.Purpose = .drawing) -> CurveWindow {
        windows += 1
        return CurveWindow(owner: owner, number: windows, purpose: purpose)
    }

    /// The heights `request` asks for, for one `window` of a curve, once
    /// every request for a result or its other forms has ended. It supersedes
    /// those of the curve's older windows, and throws `.superseded` if a newer
    /// one has asked. Cancelling the task that awaits it cancels it, and one
    /// made by a cancelled task changes nothing.
    public func heights(_ request: HeightsRequest, in window: CurveWindow) async throws(EngineError) -> [Double?] {
        try begin(window)
        guard (try? request.encoded()) != nil else { throw .failed(.tooLarge) }
        return try await submit(in: window, to: .heights) { engine throws(EngineError) in
            try await Self.leftToEnd(by: engine) { engine throws(EngineError) in try await engine.heights(request) }
        }.outcomeForItsCaller.get()
    }

    /// The height `request` asks for, for a `window` made to trace the curve,
    /// once every request for a result or its other forms has ended, or why it
    /// was given up (`Tried`). It supersedes that for the last place traced,
    /// and is cancelled as `heights` is, but that the engine stops it.
    public func trace(
        _ request: TraceRequest, in window: CurveWindow, within limit: Duration, on clock: any Clock<Duration>
    ) async throws(EngineError) -> Tried<TracedHeight> {
        try begin(window)
        guard request.isWithinBounds else { throw .failed(.tooLarge) }
        return try await givingWay(
            in: window, to: .traces, within: limit, on: clock
        ) { engine throws(EngineError) in try await engine.trace(request) }
    }

    /// The points `request` asks for, for one `window` of a curve, once every
    /// request for a result, a trace or heights has ended. It supersedes and
    /// is cancelled as `heights` does and is.
    public func points(_ request: PointsRequest, in window: CurveWindow) async throws(EngineError) -> FoundPoints {
        try begin(window)
        guard (try? request.encoded()) != nil else { throw .failed(.tooLarge) }
        return try await submit(in: window, to: .points) { engine throws(EngineError) in
            try await Self.leftToEnd(by: engine) { engine throws(EngineError) in try await engine.points(request) }
        }.outcomeForItsCaller.get()
    }

    /// The points `request` asks for, which may take the engine long, once
    /// every other request has ended, or why they were given up (`Tried`). It
    /// supersedes and is cancelled as `heights` does and is, but that the
    /// engine stops it.
    public func slowPoints(
        _ request: PointsRequest, in window: CurveWindow, within limit: Duration, on clock: any Clock<Duration>
    ) async throws(EngineError) -> Tried<FoundPoints> {
        try begin(window)
        guard (try? request.encoded()) != nil else { throw .failed(.tooLarge) }
        return try await givingWay(
            in: window, to: .slowPoints, within: limit, on: clock
        ) { engine throws(EngineError) in try await engine.points(request) }
    }

    /// Takes in that `window` asks, which supersedes its curve's older ones,
    /// or throws if it cannot. One for drawing supersedes those of every
    /// purpose, and one for another, which is of the curve as it was drawn,
    /// those of its own alone.
    func begin(_ window: CurveWindow) throws(EngineError) {
        guard !Task.isCancelled else { throw .cancelled }
        let asked = newest[window.owner] ?? [:]
        let ended = Set([.drawing, window.purpose])
        guard ended.allSatisfy({ window.number >= asked[$0] ?? 0 }) else { throw .superseded }
        newest[window.owner, default: [:]][window.purpose] = window.number
        let isEnded = { (older: CurveWindow) in
            older.owner == window.owner && older.number < window.number
                && (window.purpose == .drawing || older.purpose == window.purpose)
        }
        for (ticket, older) in curves where isEnded(older.window) {
            superseded.insert(ticket)
            older.cancel()
        }
        for older in yielding.pauses.values where isEnded(older.window) { older.wake() }
    }

    /// Puts the newest ticket in `line`.
    private func join(_ line: Line) {
        lines[line, default: []].append(tickets)
        yielding.inLine[tickets] = line
        stopWhatGivesWay(to: line)
        wakeWhatPauses(for: line)
    }

    /// Puts `ask`, for a `window` that has begun, in `line`.
    func submit<Value>(
        in window: CurveWindow, to line: Line,
        _ ask: @escaping @Sendable (any Engine) async throws(EngineError) -> Value
    ) -> Submission<Value> {
        tickets += 1
        join(line)
        let submission = start(tickets, ask)
        curves[tickets] = (window, submission.cancel)
        return submission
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
        join(.results)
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
        if let line = yielding.inLine.removeValue(forKey: ticket) { wakeWhatPauses(for: line) }
        if superseded.remove(ticket) != nil { return .failure(.superseded) }
        return Task.isCancelled ? .failure(.cancelled) : outcome
    }

    /// The engine's result, but for one that could not be confirmed, which is not given.
    static func result(
        of request: EngineRequest, from engine: any Engine
    ) async throws(EngineError) -> EngineResult {
        let result = try await engine.calculate(request)
        if result.holdsUnchecked, mustBeChecked.contains(request.operation) { throw .failed(.checkFailed) }
        return result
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
        guard let line = lines.first(where: { $0.value.contains(ticket) })?.key else { return }
        lines[line]?.removeAll { $0 == ticket }
        waiting.removeValue(forKey: ticket)?.resume(returning: false)
        advance()
    }

    /// The line whose first request the engine is given next, if any waits.
    private var next: Line? {
        let ready = Line.allCases.filter { lines[$0]?.isEmpty == false }
        return ready.first == .traces && followsTrace && ready.contains(.heights) ? .heights : ready.first
    }

    /// Gives the engine the first request of the `next` line, if the engine is
    /// free and that request is waiting for its turn.
    private func advance() {
        guard running == nil, let line = next, let first = lines[line]?.first,
            let turn = waiting.removeValue(forKey: first)
        else { return }
        lines[line]?.removeFirst()
        running = first
        followsTrace = line == .traces
        turn.resume(returning: true)
    }
}
