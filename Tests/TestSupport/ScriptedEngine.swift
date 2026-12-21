import EngineInterface
import ExpressionCore
import Operations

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
    }

    /// Said to a request the script has no reply for.
    public static let unscripted = Sentence.couldNotDoThis

    public private(set) var state: EngineState
    public private(set) var events: [Event] = []
    /// The most requests the engine had at once.
    public private(set) var mostAtOnce = 0
    private var atOnce = 0
    private var script: [EngineRequest: Reply]
    private let gates = Gates<EngineRequest>()
    private let loaded = Gates<Int>()
    private let happened = Gates<Event>()

    public init(state: EngineState = .ready, script: [EngineRequest: Reply] = [:]) {
        self.state = state
        self.script = script
    }

    /// An engine that answers each worked example of the operation table
    /// with its result, as a decimal for approximate and checked for solve
    /// and integrate, and `endless` with a reply that waits until it is
    /// cancelled.
    public static func answeringExamples(endless: EngineRequest) -> ScriptedEngine {
        var script: [EngineRequest: Reply] = [endless: .held(.failure(unscripted))]
        for operation in OperationTable.operations {
            for example in operation.examples {
                let form = EngineResult.Form(example.result, isApproximate: operation.id == .approximate)
                script[
                    EngineRequest(operation: operation.id, expression: example.input, arguments: example.arguments)] =
                    .result(EngineResult(form, checked: [.solve, .integrate].contains(operation.id)))
            }
        }
        return ScriptedEngine(script: script)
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
