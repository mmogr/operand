import EngineHost
import EngineInterface
import TestSupport
import os

/// An interpreter for tests, which replies from a script and records each
/// call made of it. It behaves as CPython does where the engine's order of
/// calls matters: an interrupt sent while no call is running stays pending
/// until `settle`, and stops the next call at once if it is not settled.
final class ScriptedInterpreter: PythonInterpreter {
    /// What the script says to a request's bytes.
    enum Reply: Sendable {
        case bytes([UInt8])
        /// The call raises past the bridge.
        case failure
        /// The call runs until an interrupt lands, ignoring the first
        /// `ignoring` interrupts, as Python drops one raised in some of its
        /// own callbacks.
        case untilInterrupted(ignoring: Int)
        /// The call ignores every interrupt and gives these bytes when the
        /// test releases it, as one long call of C does.
        case pastInterrupts([UInt8])
    }

    enum Event: Hashable, Sendable {
        case started
        case sent([UInt8])
        /// An interrupt landed and stopped a call.
        case interrupted
        /// An interrupt came while a call ran and was not heeded.
        case ignored
        /// An interrupt came while no call ran, and was left pending.
        case pending
        case settled
        /// A call waiting for an interrupt gave up, as none landed after its
        /// task was cancelled.
        case abandoned
        case restored
    }

    private struct State {
        var script: [[UInt8]: Reply]
        var events: [Event] = []
        var pending = false
        var call: (gate: CheckedContinuation<Result<[UInt8], InterpreterFailure>, Never>, ignoring: Int?)?
        var startFails = false
        var restoreFails = false
        var startGate: CheckedContinuation<Void, Never>?
        var holdsStart = false
    }

    private let state: OSAllocatedUnfairLock<State>

    typealias Script = [[UInt8]: Reply]

    init(script: Script = [:], startFails: Bool = false, holdsStart: Bool = false, restoreFails: Bool = false) {
        state = OSAllocatedUnfairLock(
            uncheckedState: State(
                script: script, startFails: startFails, restoreFails: restoreFails, holdsStart: holdsStart))
    }

    /// An interpreter that replies to each worked example's request with the
    /// reply fixtures/expressions.json gives it, and runs EngineUnderTest's
    /// endless request until it is interrupted.
    static func answeringExamples() -> ScriptedInterpreter {
        ScriptedInterpreter(script: examples)
    }

    /// The script `answeringExamples` replies from. Each request is within
    /// the encoded form's bounds; one that were not would have no reply, and
    /// fail the test that sends it.
    static var examples: [[UInt8]: Reply] {
        var script: [[UInt8]: Reply] = [encoded(EngineUnderTest.endlessRequest): .untilInterrupted(ignoring: 0)]
        for example in ExampleRequest.all {
            script[encoded(example.request)] = .bytes((try? EngineReply.result(example.result).encoded()) ?? [])
        }
        script[(try? EngineContract.reciprocal.encoded()) ?? []] = .bytes(
            Array(#"{"version":3,"heights":[2.0,null,-0.5]}"#.utf8))
        let zero = #"{"forms":[{"expression":0,"approximate":false}],"checked":"symbolically"}"#
        script[(try? EngineContract.line.encoded()) ?? []] = .bytes(
            Array(
                #"{"version":3,"looked":2,"points":[{"kinds":["root"],"across":\#(zero),"height":\#(zero)}]}"#.utf8))
        return script
    }

    static func encoded(_ request: EngineRequest) -> [UInt8] {
        (try? request.encoded()) ?? []
    }

    var events: [Event] { state.withLockUnchecked { $0.events } }

    func start() async throws(InterpreterFailure) {
        let holds = state.withLockUnchecked { $0.holdsStart }
        if holds { await withCheckedContinuation { gate in state.withLockUnchecked { $0.startGate = gate } } }
        let fails = state.withLockUnchecked { state in
            state.events.append(.started)
            return state.startFails
        }
        if fails { throw .failed }
    }

    /// Lets a held start finish.
    func finishStarting() {
        state.withLockUnchecked { state in
            state.holdsStart = false
            return state.startGate.take()
        }?.resume()
    }

    func send(_ request: [UInt8]) async throws(InterpreterFailure) -> [UInt8] {
        let reply: Reply? = state.withLockUnchecked { state in
            state.events.append(.sent(request))
            guard !state.pending else {
                state.pending = false
                state.events.append(.interrupted)
                return nil
            }
            return state.script[request] ?? .bytes(Array(#"{"version":3,"failed":"could-not-do-this"}"#.utf8))
        }
        switch reply {
        case nil: throw .interrupted
        case .bytes(let bytes): return bytes
        case .failure: throw .failed
        case .untilInterrupted(let ignoring): return try await held(ignoring: ignoring).get()
        case .pastInterrupts: return try await held(ignoring: nil).get()
        }
    }

    private func held(ignoring: Int?) async -> Result<[UInt8], InterpreterFailure> {
        await withTaskCancellationHandler {
            await withCheckedContinuation { gate in state.withLockUnchecked { $0.call = (gate, ignoring) } }
        } onCancel: {
            // A call that waits for an interrupt gives up some turns after
            // its task is cancelled, so an engine that never lands one fails
            // a test rather than leaving it waiting.
            if ignoring != nil { Task { await self.abandon() } }
        }
    }

    private func abandon() async {
        for _ in 0..<Self.patience { await Task.yield() }
        state.withLockUnchecked { state -> CheckedContinuation<Result<[UInt8], InterpreterFailure>, Never>? in
            guard let call = state.call, call.ignoring != nil else { return nil }
            state.call = nil
            state.events.append(.abandoned)
            return call.gate
        }?.resume(returning: .failure(.interrupted))
    }

    /// How many turns a call waiting for an interrupt waits after a cancel.
    private static let patience = 10_000

    func interrupt() {
        state.withLockUnchecked { state -> CheckedContinuation<Result<[UInt8], InterpreterFailure>, Never>? in
            guard let call = state.call else {
                state.pending = true
                state.events.append(.pending)
                return nil
            }
            guard let ignoring = call.ignoring, ignoring == 0 else {
                if let ignoring = call.ignoring { state.call = (call.gate, ignoring - 1) }
                state.events.append(.ignored)
                return nil
            }
            state.call = nil
            state.events.append(.interrupted)
            return call.gate
        }?.resume(returning: .failure(.interrupted))
    }

    /// Lets a call that ignores interrupts give its bytes.
    func release(_ bytes: [UInt8]) {
        state.withLockUnchecked { state in
            defer { state.call = nil }
            return state.call?.gate
        }?.resume(returning: .success(bytes))
    }

    /// Whether a start is waiting for `finishStarting`.
    var holdsStart: Bool { state.withLockUnchecked { $0.startGate != nil } }

    /// Whether a call is running and waiting.
    var holdsACall: Bool { state.withLockUnchecked { $0.call != nil } }

    func settle() async {
        state.withLockUnchecked { state in
            state.pending = false
            state.events.append(.settled)
        }
    }

    func restore() async throws(InterpreterFailure) {
        let fails = state.withLockUnchecked { state in
            state.events.append(.restored)
            return state.restoreFails
        }
        if fails { throw .failed }
    }
}

extension Optional {
    /// The value, leaving nil in its place.
    fileprivate mutating func take() -> Wrapped? {
        defer { self = nil }
        return self
    }
}

/// A clock whose sleep only gives other tasks a turn, so a test that waits
/// on it reads no time and waits for none.
struct YieldingClock: Clock {
    struct Instant: InstantProtocol {
        let offset: Duration
        func advanced(by duration: Duration) -> Instant { Instant(offset: offset + duration) }
        func duration(to other: Instant) -> Duration { other.offset - offset }
        static func < (left: Instant, right: Instant) -> Bool { left.offset < right.offset }
    }

    var now: Instant { Instant(offset: .zero) }
    var minimumResolution: Duration { .zero }

    func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try Task.checkCancellation()
        await Task.yield()
    }
}

/// Waits until `condition` holds, and gives up when the waiting task is
/// cancelled, as a test's time limit cancels it, so a fault that leaves a
/// test waiting fails it by name.
func eventually(_ condition: () async -> Bool) async throws {
    while !(await condition()) {
        try Task.checkCancellation()
        await Task.yield()
    }
}

extension HostedEngine {
    /// Asks for `request` while another's call runs, and returns once it waits
    /// for its turn: the task runs on the engine at once, until it has to wait.
    @available(macOS 26, *)
    func waiting(for request: EngineRequest) -> Task<EngineResult, any Error> {
        Task.immediate { try await calculate(request) }
    }
}

extension Task where Failure == any Error {
    /// The task's value. Cancelling the task that waits for it cancels this
    /// one, as a test's time limit does.
    var outcome: Success {
        get async throws {
            try await withTaskCancellationHandler {
                try await value
            } onCancel: {
                cancel()
            }
        }
    }
}
