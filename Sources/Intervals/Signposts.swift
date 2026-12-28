import os

/// The signposted intervals of one category of the app. Each begins and ends
/// as a signpost interval, which Instruments shows.
///
/// A debug build also writes each to the app's log as it ends: its name as
/// the signpost has it and how long it took on the clock it began on, in the
/// one form `line(_:_:)` gives. So an app started with its console kept, on a
/// phone too, leaves its intervals in a file, which `make phone-readings`
/// reads. The line is written after the signpost interval has ended, so
/// writing it is in no interval. A release build writes nothing and reads no
/// clock.
public struct Signposts: Sendable {
    /// An interval that has begun.
    public struct Interval: Sendable {
        fileprivate let name: StaticString
        fileprivate let state: OSSignpostIntervalState
        /// How long ago it began, where it is to be written.
        fileprivate let lasted: (@Sendable () -> Duration)?
    }

    private static let subsystem = "com.mattogrady.operand"
    private let signposter: OSSignposter
    /// Takes each line; none where nothing is written.
    private let write: (@Sendable (String) -> Void)?

    public init(category: String) {
        #if DEBUG
            let logger = Logger(subsystem: Self.subsystem, category: category)
            self.init(category: category) { line in logger.log("\(line, privacy: .public)") }
        #else
            self.init(category: category, write: nil)
        #endif
    }

    /// Those whose lines `write` takes, or which write none.
    init(category: String, write: (@Sendable (String) -> Void)?) {
        signposter = OSSignposter(subsystem: Self.subsystem, category: category)
        self.write = write
    }

    /// Begins the interval `name`, timed on `clock` where it is to be written.
    /// The clock is read just before each of the interval's two signposts is
    /// made, so the time written is the signpost's but for what the system
    /// takes to make one before it notes the time. In a simulator that was
    /// half a millisecond for the first signpost of a process, and less than
    /// 0.03 ms after.
    public func begin(_ name: StaticString, on clock: some Clock<Duration>) -> Interval {
        var lasted: (@Sendable () -> Duration)?
        if write != nil {
            let began = clock.now
            lasted = { began.duration(to: clock.now) }
        }
        let state = signposter.beginInterval(name, id: signposter.makeSignpostID())
        return Interval(name: name, state: state, lasted: lasted)
    }

    public func end(_ interval: Interval) {
        let lasted = interval.lasted?()
        signposter.endInterval(interval.name, interval.state)
        if let write, let lasted { write(Self.line(interval.name, lasted)) }
    }

    /// `interval <name> <milliseconds> ms`, the milliseconds with three
    /// decimals, the whole microseconds of `duration`: `interval First frame
    /// 412.345 ms`. A time before the interval began, which a clock that
    /// only goes on never gives, is written as none.
    static func line(_ name: StaticString, _ duration: Duration) -> String {
        let (seconds, attoseconds) = duration.components
        let microseconds = max(0, seconds * 1_000_000 + attoseconds / 1_000_000_000_000)
        let thousandths = String(microseconds % 1000)
        let decimals = String(repeating: "0", count: 3 - thousandths.count) + thousandths
        return "interval \(name) \(microseconds / 1000).\(decimals) ms"
    }
}
