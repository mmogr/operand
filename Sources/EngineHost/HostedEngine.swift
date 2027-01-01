import EngineInterface
import Intervals

/// The engine, run in an interpreter that holds the bridge (`bridge/`): each
/// request crosses in its encoded form (`EngineCoding`) and its reply comes
/// back the same way. It keeps `Engine`'s contract:
///
/// - It loads once, when `load` is first called or when the first request
///   comes, whichever is sooner, off the main actor, on the interpreter's own
///   thread; the loading is a signpost interval named `Engine ready`.
///   `states` gives the state now and at each change.
/// - It sends one call at a time, in the order requests came, whoever calls
///   it. A request made while it loads, or while another's call runs, waits;
///   one cancelled while it waits, or before it is sent, sends nothing.
/// - When a request is cancelled while its call runs, `Interrupter` stops the
///   call. Whatever the call's end, the interpreter is settled before the
///   next call, and restored as well after an interrupted or failed call, so
///   the next starts on the state there was before.
/// - A call still running `interruptFor` after its cancel may be one that
///   never stops: until it ends and is settled and restored, the state is
///   failed with `Sentence.engineBusy`, and each
///   request waiting and each new one fails at once with it. When it ends,
///   the state is ready again.
/// - A cancelled request throws `.cancelled` even if its reply came. A call
///   interrupted or failed with no cancel, and a reply that is not the
///   encoded form or does not answer what was asked, are said as
///   `Sentence.couldNotDoThis`; a failure
///   the bridge names is said as its sentence.
/// - If the state cannot be restored, the engine is no longer trusted: its
///   state becomes failed, and every request after says so.
public actor HostedEngine: Engine {
    public private(set) var state: EngineState = .loading {
        didSet { for watcher in watchers.values { watcher.yield(state) } }
    }
    private let interpreter: any PythonInterpreter
    private let clock: any Clock<Duration>
    private let interruptEvery: Duration
    private let interruptFor: Duration
    private let interruptAfter: Duration
    private var loading: Task<Void, Never>?
    private var loadWaiters: [Int: CheckedContinuation<Bool, Never>] = [:]
    /// Whether a call is running.
    private var calling = false
    /// The call that is running, by number, while it runs.
    private var running: Int?
    /// The requests waiting for their call, in the order they came.
    private var turns: [(key: Int, waiter: CheckedContinuation<Bool, Never>)] = []
    private var watchers: [Int: AsyncStream<EngineState>.Continuation] = [:]
    private var count = 0
    private static let signposts = Signposts(category: "engine")

    /// An engine over `interpreter`. A cancelled call is interrupted each
    /// `interruptEvery` on `clock` for `interruptFor`, as the trial did each
    /// 50 ms (log 0003), then each `interruptAfter` for as long as it runs.
    /// Both intervals must be above zero.
    public init(
        _ interpreter: any PythonInterpreter, clock: any Clock<Duration>, interruptEvery: Duration = .milliseconds(50),
        interruptFor: Duration = .seconds(2), interruptAfter: Duration = .milliseconds(500)
    ) {
        precondition(interruptEvery > .zero && interruptAfter > .zero, "an interrupt's interval must be above zero")
        self.interpreter = interpreter
        self.clock = clock
        self.interruptEvery = interruptEvery
        self.interruptFor = interruptFor
        self.interruptAfter = interruptAfter
    }

    /// Starts loading, if it has not started.
    public func load() {
        guard loading == nil else { return }
        loading = Task { await start() }
    }

    /// The state now, then at each change.
    public func states() -> AsyncStream<EngineState> {
        count += 1
        let key = count
        let (stream, continuation) = AsyncStream<EngineState>.makeStream()
        continuation.yield(state)
        continuation.onTermination = { _ in Task { await self.forget(key) } }
        watchers[key] = continuation
        return stream
    }

    public func calculate(_ request: EngineRequest) async throws(EngineError) -> EngineResult {
        let bytes: [UInt8]
        do {
            bytes = try request.encoded()
        } catch {
            throw .failed(.tooLarge)
        }
        let reply = try await reply(to: bytes)
        return try Self.result(try? EngineReply(encoded: reply, to: request))
    }

    public func forms(_ request: FormsRequest) async throws(EngineError) -> EngineResult {
        let bytes: [UInt8]
        do {
            bytes = try request.encoded()
        } catch {
            throw .failed(.tooLarge)
        }
        let reply = try await reply(to: bytes)
        return try Self.result(try? EngineReply(encoded: reply, to: request))
    }

    /// The height of an expression at each point asked for, none where it has
    /// no real value there. They are floating-point numbers to draw a curve
    /// from, and none is a result. It ends as `result` does, and what cannot
    /// be sampled throws `.failed(.cannotBeSampled)`.
    public func heights(_ request: HeightsRequest) async throws(EngineError) -> [Double?] {
        let bytes: [UInt8]
        do {
            bytes = try request.encoded()
        } catch {
            throw .failed(.tooLarge)
        }
        let reply = try await reply(to: bytes)
        switch try? HeightsReply(encoded: reply) {
        case .heights(let heights) where heights.count == request.points.count: return heights
        case .failed(let sentence): throw .failed(sentence)
        case .heights, nil: throw .failed(.couldNotDoThis)
        }
    }

    /// The points the engine proves are on a curve, in the places asked for,
    /// as far as it looked (`FoundPoints.looked`). It ends as `result` does,
    /// and what no point can be proved on throws `.failed(.cannotBeMarked)`.
    public func points(_ request: PointsRequest) async throws(EngineError) -> FoundPoints {
        let bytes: [UInt8]
        do {
            bytes = try request.encoded()
        } catch {
            throw .failed(.tooLarge)
        }
        let reply = try await reply(to: bytes)
        switch try? PointsReply(encoded: reply) {
        case .found(let found)
        where found.looked <= request.places.count && (found.looked > 0 || request.places.isEmpty):
            return found
        case .failed(let sentence): throw .failed(sentence)
        case .found, nil: throw .failed(.couldNotDoThis)
        }
    }

    /// The result in a reply, or why there is none; `nil` is a reply that is not in the
    /// encoded form, or does not answer what was asked.
    private static func result(_ reply: EngineReply?) throws(EngineError) -> EngineResult {
        switch reply {
        case .result(let result): return result
        case .failed(let sentence): throw .failed(sentence)
        case nil: throw .failed(.couldNotDoThis)
        }
    }

    /// Sends a request's encoded `bytes` in its turn, once the engine has
    /// loaded, and gives the reply's.
    private func reply(to bytes: [UInt8]) async throws(EngineError) -> [UInt8] {
        load()
        if state == .loading, await !loaded() { throw .cancelled }
        if case .failed(let sentence) = state { throw .failed(sentence) }
        guard await turn() else {
            if case .failed(let sentence) = state, !Task.isCancelled { throw .failed(sentence) }
            throw .cancelled
        }
        defer { pass() }
        guard !Task.isCancelled else { throw .cancelled }
        // The call before may have left an engine that is no longer trusted.
        if case .failed(let sentence) = state { throw .failed(sentence) }
        let outcome = await call(bytes)
        if Task.isCancelled { throw .cancelled }
        guard case .success(let reply) = outcome else { throw .failed(.couldNotDoThis) }
        return reply
    }

    /// Sends `bytes`, interrupting the call if the request is cancelled, then
    /// settles the interpreter, and restores it after a call that did not
    /// give a reply.
    private func call(_ bytes: [UInt8]) async -> Result<[UInt8], InterpreterFailure> {
        count += 1
        let number = count
        running = number
        defer { running = nil }
        let interrupter = Interrupter(
            interpreter, clock: clock, every: interruptEvery, limit: interruptFor, after: interruptAfter
        ) { Task { await self.stopping(number) } }
        interrupter.begin()
        let outcome = await withTaskCancellationHandler { () async -> Result<[UInt8], InterpreterFailure> in
            do throws(InterpreterFailure) {
                return .success(try await interpreter.send(bytes))
            } catch {
                return .failure(error)
            }
        } onCancel: {
            interrupter.cancel()
        }
        interrupter.end()
        await interpreter.settle()
        var restored = true
        if case .failure = outcome {
            do throws(InterpreterFailure) {
                try await interpreter.restore()
            } catch {
                restored = false
            }
        }
        if !restored {
            state = .failed(.couldNotDoThis)
        } else if state == .failed(.engineBusy) {
            state = .ready
        }
        return outcome
    }

    /// The cancelled call `number` has run past the limit: until it ends,
    /// nothing waits for it.
    private func stopping(_ number: Int) {
        guard running == number, state == .ready else { return }
        state = .failed(.engineBusy)
        for turn in turns { turn.waiter.resume(returning: false) }
        turns = []
    }

    /// Waits until no call runs and every request before this one has had
    /// its call; `false` if the task is cancelled first, or the engine
    /// cannot take the request.
    private func turn() async -> Bool {
        guard calling else {
            calling = true
            return true
        }
        count += 1
        let key = count
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (waiter: CheckedContinuation<Bool, Never>) in
                if Task.isCancelled {
                    waiter.resume(returning: false)
                } else {
                    turns.append((key, waiter))
                }
            }
        } onCancel: {
            Task { await self.leave(key) }
        }
    }

    /// Gives the next request waiting its call, or frees the interpreter.
    private func pass() {
        guard !turns.isEmpty else {
            calling = false
            return
        }
        turns.removeFirst().waiter.resume(returning: true)
    }

    private func leave(_ key: Int) {
        guard let index = turns.firstIndex(where: { $0.key == key }) else { return }
        turns.remove(at: index).waiter.resume(returning: false)
    }

    private func start() async {
        let interval = Self.signposts.begin("Engine ready", on: clock)
        do throws(InterpreterFailure) {
            try await interpreter.start()
            state = .ready
        } catch {
            state = .failed(.engineDidNotLoad)
        }
        Self.signposts.end(interval)
        for waiter in loadWaiters.values { waiter.resume(returning: true) }
        loadWaiters = [:]
    }

    /// Waits until loading has ended; `false` if the task is cancelled
    /// first.
    private func loaded() async -> Bool {
        count += 1
        let key = count
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (waiter: CheckedContinuation<Bool, Never>) in
                if state != .loading {
                    waiter.resume(returning: true)
                } else if Task.isCancelled {
                    waiter.resume(returning: false)
                } else {
                    loadWaiters[key] = waiter
                }
            }
        } onCancel: {
            Task { await self.stopWaiting(key) }
        }
    }

    private func stopWaiting(_ key: Int) {
        loadWaiters.removeValue(forKey: key)?.resume(returning: false)
    }

    private func forget(_ key: Int) {
        watchers[key] = nil
    }
}
