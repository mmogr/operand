import os

/// Stops one call of the interpreter when its request is cancelled. Once the
/// cancel comes it sends an interrupt at once, then one each `every` on the
/// clock it is given until it has sent `limit / every`, then one each
/// `after` for as long as the call runs. It never stops sending while the
/// call runs. Once is not enough: Python drops an exception raised in some
/// of its own callbacks, and a cancel that comes just before the call starts
/// would find nothing to stop (log 0003, and the trial's `Cancellable`).
///
/// When it has sent `limit / every` and the call still runs, it says so,
/// once, through `passedLimit`: the call may be one that never looks for an
/// interrupt, such as one long call of C (ADR 0003).
///
/// An interrupt goes out only between `begin` and `end`, under a lock that
/// `end` takes too, so none goes out once `end` has returned.
final class Interrupter: Sendable {
    private let interpreter: any PythonInterpreter
    private let clock: any Clock<Duration>
    private let every: Duration
    private let after: Duration
    private let rounds: Int
    private let passedLimit: @Sendable () -> Void
    /// Whether the call is running.
    private let running = OSAllocatedUnfairLock(initialState: false)
    private let sending = OSAllocatedUnfairLock<Task<Void, Never>?>(initialState: nil)

    init(
        _ interpreter: any PythonInterpreter, clock: any Clock<Duration>, every: Duration, limit: Duration,
        after: Duration, passedLimit: @escaping @Sendable () -> Void
    ) {
        self.interpreter = interpreter
        self.clock = clock
        self.every = every
        self.after = after
        rounds = max(1, Int((limit / every).rounded(.up)))
        self.passedLimit = passedLimit
    }

    /// The call is about to start.
    func begin() {
        running.withLock { $0 = true }
    }

    /// The request was cancelled: start sending. Called from any thread.
    func cancel() {
        let task = Task { await send() }
        sending.withLock { $0 = task }
    }

    /// The call has ended: send nothing more.
    func end() {
        running.withLock { $0 = false }
        sending.withLock { $0 }?.cancel()
    }

    private func send() async {
        var sent = 0
        while true {
            let stillRunning = running.withLock { running in
                if running { interpreter.interrupt() }
                return running
            }
            guard stillRunning else { return }
            sent += 1
            if sent == rounds { passedLimit() }
            do {
                try await clock.sleep(for: sent < rounds ? every : after)
            } catch {
                return
            }
        }
    }
}
