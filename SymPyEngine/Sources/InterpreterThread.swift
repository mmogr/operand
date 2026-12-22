import Foundation
import os

/// The one thread that starts the interpreter and runs every call of it, in
/// the order they come. A thread of the system's pools will not do: CPython
/// takes the thread that started it for its main one and runs signal
/// handlers, and so a KeyboardInterrupt, on no other.
final class InterpreterThread: Sendable {
    private let jobs = OSAllocatedUnfairLock<[@Sendable () -> Void]>(initialState: [])
    private let waiting = DispatchSemaphore(value: 0)

    init() {
        let thread = Thread { [self] in
            while true {
                waiting.wait()
                let job = jobs.withLock { $0.removeFirst() }
                job()
            }
        }
        thread.name = "Engine"
        // SymPy recurses deeply, and a thread's default stack is 512 KB.
        thread.stackSize = 16 << 20
        thread.qualityOfService = .userInitiated
        thread.start()
    }

    /// Runs `work` on the thread, and returns what it gives.
    func run<Success: Sendable, Failure: Error>(
        _ work: @escaping @Sendable () throws(Failure) -> Success
    ) async throws(Failure) -> Success {
        let result: Result<Success, Failure> = await withCheckedContinuation { continuation in
            jobs.withLock { $0.append { continuation.resume(returning: Result(catching: work)) } }
            waiting.signal()
        }
        return try result.get()
    }
}
