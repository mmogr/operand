import EngineHost

/// An interpreter that passes every call on to the one it watches, and tells
/// whoever follows it what each call did. So a test can cancel a request
/// once its call has begun, and see that an interrupt stopped the call:
/// `.cancelled` alone does not say so, as a request cancelled before its
/// call, or once its reply has come, throws it too.
actor WatchedInterpreter: PythonInterpreter {
    enum Event: Equatable {
        /// The call for this encoded request begins.
        case sent([UInt8])
        /// The call ended with a reply.
        case replied
        /// The call ended with no reply: `.interrupted` when Python raised
        /// the KeyboardInterrupt an interrupt raises, out of the bridge.
        case stopped(InterpreterFailure)
        case settled
        /// The state was put back.
        case restored
    }

    private let watched: any PythonInterpreter
    private var followers: [AsyncStream<Event>.Continuation] = []

    init(_ watched: any PythonInterpreter) {
        self.watched = watched
    }

    /// Every event from here on, in order.
    func events() -> AsyncStream<Event> {
        let (stream, follower) = AsyncStream<Event>.makeStream()
        followers.append(follower)
        return stream
    }

    func start() async throws(InterpreterFailure) {
        try await watched.start()
    }

    func send(_ request: [UInt8]) async throws(InterpreterFailure) -> [UInt8] {
        tell(.sent(request))
        do throws(InterpreterFailure) {
            let reply = try await watched.send(request)
            tell(.replied)
            return reply
        } catch {
            tell(.stopped(error))
            throw error
        }
    }

    nonisolated func interrupt() {
        watched.interrupt()
    }

    func settle() async {
        await watched.settle()
        tell(.settled)
    }

    func restore() async throws(InterpreterFailure) {
        try await watched.restore()
        tell(.restored)
    }

    /// Tells each follower, and forgets one whose stream has ended.
    private func tell(_ event: Event) {
        followers.removeAll { follower in
            if case .terminated = follower.yield(event) { return true }
            return false
        }
    }
}
