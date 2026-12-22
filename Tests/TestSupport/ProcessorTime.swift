import Foundation

/// How long work takes of the processor, for a test that says work is not
/// done. A busy machine keeps a thread waiting, which a clock on the wall
/// counts and this does not.
public enum ProcessorTime {
    /// What the calling thread takes to do `work`.
    public static func ofThread(_ work: () throws -> Void) rethrows -> Duration {
        let start = now(CLOCK_THREAD_CPUTIME_ID)
        try work()
        return now(CLOCK_THREAD_CPUTIME_ID) - start
    }

    /// What every thread of the process has taken since it started.
    public static var ofProcess: Duration { now(CLOCK_PROCESS_CPUTIME_ID) }

    private static func now(_ clock: clockid_t) -> Duration {
        .nanoseconds(Int64(clock_gettime_nsec_np(clock)))
    }
}
