/// A clock that moves only when a test moves it, so a delay is measured in
/// no time and with no luck of the scheduler. Its `now` is always zero, so
/// a sleep's deadline is read as a time from when the sleep began: it ends
/// once the clock has moved that far past then, or throws when its task is
/// cancelled.
public actor TestClock: Clock {
    public struct Instant: InstantProtocol {
        public let offset: Duration
        public func advanced(by duration: Duration) -> Instant { Instant(offset: offset + duration) }
        public func duration(to other: Instant) -> Duration { other.offset - offset }
        public static func < (left: Instant, right: Instant) -> Bool { left.offset < right.offset }
    }

    nonisolated public var now: Instant { Instant(offset: .zero) }
    nonisolated public var minimumResolution: Duration { .zero }
    /// How far the clock has moved.
    private var moved = Duration.zero
    /// A sleep that has begun: for how long, how far the clock will have moved
    /// when it ends, and what waits for it.
    private struct Sleep {
        let length: Duration
        let wake: Duration
        let sleeper: CheckedContinuation<Void, any Error>
    }
    private var sleepers: [Int: Sleep] = [:]
    private var count = 0
    /// How many sleeps have begun and not ended.
    public var sleeping: Int { sleepers.count }

    public init() {}

    public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        count += 1
        let key = count
        let wake = moved + deadline.offset
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (sleeper: CheckedContinuation<Void, any Error>) in
                if Task.isCancelled {
                    sleeper.resume(throwing: CancellationError())
                } else {
                    sleepers[key] = Sleep(length: deadline.offset, wake: wake, sleeper: sleeper)
                }
            }
        } onCancel: {
            Task { await self.wake(key, throwing: CancellationError()) }
        }
    }

    /// Moves the clock on by `duration`, ending each sleep that is due.
    public func move(by duration: Duration) {
        moved += duration
        for (key, sleep) in sleepers where sleep.wake <= moved { wake(key, throwing: nil) }
    }

    /// Moves the clock to the end of each sleep that has begun for one of
    /// `lengths`, and not at all if there is none. A loop that waits for
    /// something moves the clock with this, so how far it moves is told by
    /// what is slept for on the way and not by how many turns the loop takes,
    /// and a limit that is counting is not passed by them.
    public func endSleeps(of lengths: Duration...) {
        let wakes = sleepers.values.filter { lengths.contains($0.length) }.map(\.wake)
        if let last = wakes.max() { move(by: last - moved) }
    }

    /// Returns once exactly `count` sleeps have begun and not ended, or the
    /// task is cancelled, as a test's time limit cancels it.
    public func waitUntilSleeping(_ count: Int) async {
        while sleepers.count != count, !Task.isCancelled { await Task.yield() }
    }

    /// Returns once `count` sleeps have begun since the clock was made, or
    /// the task is cancelled.
    public func waitUntilBegun(_ count: Int) async {
        while self.count < count, !Task.isCancelled { await Task.yield() }
    }

    private func wake(_ key: Int, throwing error: (any Error)?) {
        guard let sleep = sleepers.removeValue(forKey: key) else { return }
        if let error { sleep.sleeper.resume(throwing: error) } else { sleep.sleeper.resume() }
    }
}
