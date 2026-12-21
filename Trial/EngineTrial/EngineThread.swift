import Foundation
import Synchronization

/// The one thread that initialises the interpreter and runs what is submitted
/// to it, in order. A thread of the system's pools will not do: CPython takes
/// the thread that initialised it for its main one and runs signal handlers
/// on no other, so the engine must know which it is and keep it.
final class EngineThread: Sendable {
    static let shared = EngineThread("Engine")

    private let jobs = Mutex<[@Sendable () -> Void]>([])
    private let waiting = DispatchSemaphore(value: 0)

    /// Another thread of the same kind, which the trial uses to call the
    /// interpreter from one that did not initialise it.
    init(_ name: String) {
        let thread = Thread { [self] in
            while true {
                waiting.wait()
                let job = jobs.withLock { $0.removeFirst() }
                job()
            }
        }
        thread.name = name
        // SymPy recurses deeply, and a thread's default stack is 512 KB.
        thread.stackSize = 16 << 20
        thread.qualityOfService = .userInitiated
        thread.start()
    }

    func submit(_ job: @escaping @Sendable () -> Void) {
        jobs.withLock { $0.append(job) }
        waiting.signal()
    }

    func run<Success: Sendable, Failure: Error>(
        _ work: @escaping @Sendable () throws(Failure) -> Success
    ) async throws(Failure) -> Success {
        let result: Result<Success, Failure> = await withCheckedContinuation { continuation in
            submit { continuation.resume(returning: Result(catching: work)) }
        }
        return try result.get()
    }
}
