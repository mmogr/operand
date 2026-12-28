import Testing
import os

@testable import Intervals

/// What a debug build writes for a signposted interval: one line as it ends,
/// with its name and how long it took on the clock it began on. The signpost
/// itself is the system's, and no test reads it.
struct SignpostsTests {
    @Test func anIntervalIsWrittenAsItEndsWithItsNameAndHowLongItTook() {
        let (clock, lines) = (SetClock(), Lines())
        let signposts = Signposts(category: "tests", write: lines.take)
        clock.move(by: .seconds(7))
        let frame = signposts.begin("First frame", on: clock)
        clock.move(by: .microseconds(4250))
        let redraw = signposts.begin("Redraw", on: clock)
        #expect(lines.all.isEmpty, "An interval was written before it ended")
        clock.move(by: .microseconds(1500))
        signposts.end(redraw)
        #expect(lines.all == ["interval Redraw 1.500 ms"])
        clock.move(by: .milliseconds(400))
        signposts.end(frame)
        #expect(lines.all == ["interval Redraw 1.500 ms", "interval First frame 405.750 ms"])
    }

    @Test func aClockGivenAsAnyClockTimesTheInterval() {
        let (clock, lines) = (SetClock(), Lines())
        let any: any Clock<Duration> = clock
        let signposts = Signposts(category: "tests", write: lines.take)
        let interval = signposts.begin("Engine ready", on: any)
        clock.move(by: .milliseconds(2310))
        signposts.end(interval)
        #expect(lines.all == ["interval Engine ready 2310.000 ms"])
    }

    @Test func theMillisecondsHaveThreeDecimalsWhichAreTheWholeMicroseconds() {
        #expect(Signposts.line("Sample curve", .zero) == "interval Sample curve 0.000 ms")
        #expect(Signposts.line("Sample curve", .nanoseconds(999)) == "interval Sample curve 0.000 ms")
        #expect(Signposts.line("Sample curve", .microseconds(7)) == "interval Sample curve 0.007 ms")
        #expect(Signposts.line("Sample curve", .nanoseconds(16_666_999)) == "interval Sample curve 16.666 ms")
        #expect(Signposts.line("Sample curve", .seconds(61)) == "interval Sample curve 61000.000 ms")
        #expect(Signposts.line("Sample curve", .microseconds(-1999)) == "interval Sample curve 0.000 ms")
    }

    @Test func whereNothingIsWrittenNoClockIsRead() {
        let clock = SetClock()
        let signposts = Signposts(category: "tests", write: nil)
        signposts.end(signposts.begin("Redraw", on: clock))
        #expect(clock.reads == 0)
    }

    @Test func whereALineIsWrittenTheClockIsReadAsTheIntervalBeginsAndAsItEnds() {
        let (clock, lines) = (SetClock(), Lines())
        let signposts = Signposts(category: "tests", write: lines.take)
        let interval = signposts.begin("Redraw", on: clock)
        #expect(clock.reads == 1)
        signposts.end(interval)
        #expect(clock.reads == 2)
    }
}

/// A clock that is where a test last put it, and counts how often it is
/// read.
private struct SetClock: Clock {
    struct Instant: InstantProtocol {
        let offset: Duration
        func advanced(by duration: Duration) -> Instant { Instant(offset: offset + duration) }
        func duration(to other: Instant) -> Duration { other.offset - offset }
        static func < (left: Instant, right: Instant) -> Bool { left.offset < right.offset }
    }

    private let held = OSAllocatedUnfairLock(initialState: (at: Duration.zero, reads: 0))
    var minimumResolution: Duration { .zero }
    var reads: Int { held.withLock(\.reads) }
    var now: Instant {
        held.withLock { held in
            held.reads += 1
            return Instant(offset: held.at)
        }
    }

    func move(by duration: Duration) { held.withLock { $0.at += duration } }
    func sleep(until deadline: Instant, tolerance: Duration?) async throws {}
}

/// The lines written, in order.
private final class Lines: Sendable {
    private let held = OSAllocatedUnfairLock(initialState: [String]())
    var all: [String] { held.withLock(\.self) }
    func take(_ line: String) { held.withLock { $0.append(line) } }
}
