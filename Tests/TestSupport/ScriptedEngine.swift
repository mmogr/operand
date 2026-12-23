import EngineInterface

/// An engine for tests, which answers from a script and records what it
/// was given. A reply can be held until the test releases it, so a test
/// decides when each request ends; nothing waits on a clock.
public actor ScriptedEngine: Engine {
    /// What the script says to a request.
    public indirect enum Reply: Sendable {
        case result(EngineResult)
        case failure(Sentence)
        /// Waits until the test releases the request, then gives the reply.
        /// A cancel stops it, as the contract asks.
        case held(Reply)
        /// Waits until the test releases the request, then gives the reply,
        /// whether or not it was cancelled: an engine in a call that never
        /// looks for a cancel.
        case heldPastCancel(Reply)
    }

    /// What happened to a request the engine was given.
    public enum Event: Hashable, Sendable {
        case began(EngineRequest)
        /// It stopped at a cancel.
        case stopped(EngineRequest)
        /// It gave its reply.
        case ended(EngineRequest)
        /// It began on a request for heights, stopped it at a cancel, or
        /// gave the heights.
        case beganHeights(HeightsRequest)
        case stoppedHeights(HeightsRequest)
        case endedHeights(HeightsRequest)
        /// Likewise of a request for points.
        case beganPoints(PointsRequest)
        case stoppedPoints(PointsRequest)
        case endedPoints(PointsRequest)
    }

    /// Said to a request the script has no reply for.
    public static let unscripted = Sentence.couldNotDoThis

    public private(set) var state: EngineState {
        didSet { for watcher in watchers { watcher.yield(state) } }
    }
    public private(set) var events: [Event] = []
    /// The most requests the engine had at once.
    public private(set) var mostAtOnce = 0
    private var atOnce = 0
    private var script: [EngineRequest: Reply]
    /// What the script says to each request for a result's other forms.
    private var formsScript: [FormsRequest: Reply]
    /// The requests for other forms the engine was given, in order.
    public private(set) var formsAsked: [FormsRequest] = []
    private let gates = Gates<EngineRequest>()
    private let formsGates = Gates<FormsRequest>()
    /// The function heights are of, if any, and whether they are held until
    /// the test releases them.
    private let curve: (@Sendable (Double) -> Double?)?
    private let holdsHeights: Bool
    private let heightsGates = Gates<HeightsRequest>()
    /// What is said to a request for points, if anything, and which of them
    /// are held until the test releases them.
    private let marks: (@Sendable (PointsRequest) -> PointsReply)?
    private let holdsPoints: @Sendable (PointsRequest) -> Bool
    private let pointsGates = Gates<PointsRequest>()
    private let loaded = Gates<Int>()
    private let happened = Gates<Event>()
    private var watchers: [AsyncStream<EngineState>.Continuation] = []

    public init(
        state: EngineState = .ready, script: [EngineRequest: Reply] = [:], forms: [FormsRequest: Reply] = [:],
        holdsHeights: Bool = false, curve: (@Sendable (Double) -> Double?)? = nil,
        holdsPoints: @escaping @Sendable (PointsRequest) -> Bool = { _ in false },
        points: (@Sendable (PointsRequest) -> PointsReply)? = nil
    ) {
        self.state = state
        self.script = script
        formsScript = forms
        self.holdsHeights = holdsHeights
        self.curve = curve
        self.holdsPoints = holdsPoints
        marks = points
    }

    /// An engine that answers each worked example of the operation table
    /// with its result (`ExampleRequest`), `endless` with a reply that waits
    /// until it is cancelled, heights with those of 1/x, and points with
    /// `EngineContract.rootOfTheLine`.
    public static func answeringExamples(endless: EngineRequest) -> ScriptedEngine {
        var script: [EngineRequest: Reply] = [endless: .held(.failure(unscripted))]
        for example in ExampleRequest.all { script[example.request] = .result(example.result) }
        return ScriptedEngine(
            script: script, curve: { $0 == 0 ? nil : 1 / $0 }, points: { _ in .found(EngineContract.rootOfTheLine) })
    }

    public func states() -> AsyncStream<EngineState> {
        let (stream, watcher) = AsyncStream<EngineState>.makeStream()
        watcher.yield(state)
        watchers.append(watcher)
        return stream
    }

    public func calculate(_ request: EngineRequest) async throws(EngineError) -> EngineResult {
        atOnce += 1
        mostAtOnce = max(mostAtOnce, atOnce)
        defer { atOnce -= 1 }
        if state == .loading, await !loaded.wait(for: 0, cancellable: true) { throw .cancelled }
        if case .failed(let sentence) = state { throw .failed(sentence) }
        await record(.began(request))
        return try await give(script[request] ?? .failure(Self.unscripted), to: request)
    }

    public func forms(_ request: FormsRequest) async throws(EngineError) -> EngineResult {
        if state == .loading, await !loaded.wait(for: 0, cancellable: true) { throw .cancelled }
        if case .failed(let sentence) = state { throw .failed(sentence) }
        formsAsked.append(request)
        return try await give(formsScript[request] ?? .failure(Self.unscripted), toForms: request)
    }

    public func heights(_ request: HeightsRequest) async throws(EngineError) -> [Double?] {
        atOnce += 1
        mostAtOnce = max(mostAtOnce, atOnce)
        defer { atOnce -= 1 }
        if state == .loading, await !loaded.wait(for: 0, cancellable: true) { throw .cancelled }
        if case .failed(let sentence) = state { throw .failed(sentence) }
        guard let curve else { throw .failed(Self.unscripted) }
        await record(.beganHeights(request))
        if holdsHeights, await !heightsGates.wait(for: request, cancellable: true) {
            await record(.stoppedHeights(request))
            throw .cancelled
        }
        await record(.endedHeights(request))
        return request.points.map(curve)
    }

    public func points(_ request: PointsRequest) async throws(EngineError) -> FoundPoints {
        atOnce += 1
        mostAtOnce = max(mostAtOnce, atOnce)
        defer { atOnce -= 1 }
        if state == .loading, await !loaded.wait(for: 0, cancellable: true) { throw .cancelled }
        if case .failed(let sentence) = state { throw .failed(sentence) }
        await record(.beganPoints(request))
        if holdsPoints(request), await !pointsGates.wait(for: request, cancellable: true) {
            await record(.stoppedPoints(request))
            throw .cancelled
        }
        await record(.endedPoints(request))
        switch marks?(request) {
        case .found(let found): return found
        case .failed(let sentence): throw .failed(sentence)
        case nil: throw .failed(Self.unscripted)
        }
    }

    /// Lets held points be given.
    public func release(_ request: PointsRequest) async {
        await pointsGates.release(request)
    }

    /// Lets held heights be given.
    public func release(_ request: HeightsRequest) async {
        await heightsGates.release(request)
    }

    private func give(_ reply: Reply, toForms request: FormsRequest) async throws(EngineError) -> EngineResult {
        switch reply {
        case .result(let result): return result
        case .failure(let sentence): throw .failed(sentence)
        case .held(let reply):
            guard await formsGates.wait(for: request, cancellable: true) else { throw .cancelled }
            return try await give(reply, toForms: request)
        case .heldPastCancel(let reply):
            _ = await formsGates.wait(for: request, cancellable: false)
            return try await give(reply, toForms: request)
        }
    }

    /// Lets a held reply to a request for other forms be given.
    public func release(_ request: FormsRequest) async {
        await formsGates.release(request)
    }

    private func give(_ reply: Reply, to request: EngineRequest) async throws(EngineError) -> EngineResult {
        switch reply {
        case .result(let result):
            await record(.ended(request))
            return result
        case .failure(let sentence):
            await record(.ended(request))
            throw .failed(sentence)
        case .held(let reply):
            guard await gates.wait(for: request, cancellable: true) else {
                await record(.stopped(request))
                throw .cancelled
            }
            return try await give(reply, to: request)
        case .heldPastCancel(let reply):
            _ = await gates.wait(for: request, cancellable: false)
            return try await give(reply, to: request)
        }
    }

    /// Ends loading in `state`, `.ready` or `.failed`.
    public func load(_ state: EngineState) async {
        self.state = state
        await loaded.release(0)
    }

    /// Lets a held reply to `request` be given, now or when it is reached.
    public func release(_ request: EngineRequest) async {
        await gates.release(request)
    }

    /// Returns once `event` has happened, or the task is cancelled.
    public func wait(for event: Event) async {
        _ = await happened.wait(for: event, cancellable: true)
    }

    private func record(_ event: Event) async {
        events.append(event)
        await happened.release(event)
    }
}
