import Darwin
import os

/// The time from launch to the engine being ready: the interpreter
/// initialised, sympy and the module that runs requests imported, and the
/// state a cancelled request is undone to recorded.
///
/// `Engine ready` is a signpost interval, shown by Instruments on its Points
/// of Interest track. It cannot begin before the app's own code runs, so it
/// leaves out what the system does first, which is mostly loading the app's
/// libraries. `fromLaunch` is taken from the time the kernel gives for the
/// start of the process, so it holds that too.
enum EngineReady {
    struct Reading: Sendable {
        let fromLaunch: Double
        let signpost: Double
    }

    private static let signposter = OSSignposter(
        subsystem: "com.mattogrady.operand-trial", category: .pointsOfInterest)
    private static let began = (
        interval: signposter.beginInterval("Engine ready"), instant: ContinuousClock.now
    )

    /// Called first thing in the app's own code.
    static func begin() {
        _ = began
    }

    /// Called on the engine's thread as soon as it can take a request.
    static func end() -> Reading {
        signposter.endInterval("Engine ready", began.interval)
        let signpost = (ContinuousClock.now - began.instant) / .seconds(1)
        return Reading(fromLaunch: wallClock() - processStart(), signpost: signpost)
    }

    private static func wallClock() -> Double {
        var now = timeval()
        gettimeofday(&now, nil)
        return seconds(now)
    }

    private static func processStart() -> Double {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        let status = sysctl(&name, UInt32(name.count), &info, &size, nil, 0)
        precondition(status == 0 && size > 0, "the kernel gave no start time for this process")
        return seconds(info.kp_proc.p_un.__p_starttime)
    }

    private static func seconds(_ time: timeval) -> Double {
        Double(time.tv_sec) + Double(time.tv_usec) / 1e6
    }
}
