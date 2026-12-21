import Foundation
import Synchronization

/// A request another thread can cancel. An interrupt belongs to no request:
/// one sent as a request ends would land in the next. So `cancel` sends only
/// while the request is running, and the request, once it is over, drops
/// whatever was sent and did not land before its thread takes another. A
/// request that was stopped, or that failed, can leave SymPy's own state half
/// done, so trial_state.py then puts that back as it was before the request.
final class Cancellable: Sendable {
    private let way: InterruptWay
    private let running = Mutex<UInt?>(nil)

    init(_ way: InterruptWay) {
        self.way = way
    }

    /// Runs a function of trial.py on the calling thread. The result is nil
    /// if it was interrupted.
    func run(_ function: String, _ arguments: [Int] = []) throws(Interpreter.Failure) -> String? {
        running.withLock { $0 = PyThread_get_thread_ident() }
        let result = Result { () throws(Interpreter.Failure) in
            try Interpreter.withLock { () throws(Interpreter.Failure) in
                interrupt_arm(way)
                defer { interrupt_disarm(way) }
                return try Interpreter.trialText(function, arguments)
            }
        }
        // Not while holding the interpreter's lock, which `cancel` may be
        // waiting for with this one held.
        running.withLock { $0 = nil }
        Interpreter.settle()
        do throws(Interpreter.Failure) {
            let text = try result.get()
            _ = try Interpreter.trialText("finished", [1])
            return text
        } catch {
            _ = try Interpreter.trialText("finished", [0])
            guard error.interrupted else { throw error }
            return nil
        }
    }

    /// Sends the interrupt, and again every 50 ms until the request is over,
    /// for at most `limit` seconds. Once is not enough: Python discards an
    /// exception raised in some callbacks of its own, such as one that its
    /// import system runs, and the request then goes on. Returns whether the
    /// request is over.
    func cancel(by other: InterruptWay? = nil, for limit: Double) -> Bool {
        let deadline = ContinuousClock.now + .seconds(limit)
        while ContinuousClock.now < deadline {
            let sent = running.withLock { thread in
                if let thread { interrupt_send(other ?? way, thread) }
                return thread != nil
            }
            guard sent else { return true }
            for _ in 0..<50 where running.withLock({ $0 != nil }) {
                Thread.sleep(forTimeInterval: 0.001)
            }
        }
        return running.withLock { $0 == nil }
    }
}
