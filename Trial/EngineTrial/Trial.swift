import UIKit

/// What `make engine-trial` launches the app to do, named by the app's first
/// argument. Each record is a line of JSON on standard output, which
/// scripts/engine_trial.py reads, and the app exits once the last is out, so
/// the launch ends without anyone stopping it.
enum Trial {
    private static let prefix = "engine-trial: "

    /// The conditions a reading was taken in.
    private struct Ready: Encodable {
        let device: String
        let simulator: Bool
        let system: String
        let release: Bool
        let lowPower: Bool
        let thermalState: Int
        let python: String
        let sympy: String
        let mpmath: String
        let fromLaunch: Double
        let signpost: Double
    }

    /// The last record of a launch, with the thermal state it ended in.
    private struct Ended: Encodable {
        let ended: Int
    }

    private struct Failed: Encodable {
        let failed: String
    }

    /// Does nothing when the app was opened with no argument.
    @concurrent
    static func run(_ started: Result<EngineReady.Reading, Interpreter.Failure>) async {
        guard let mode = CommandLine.arguments.dropFirst().first else { return }
        // A phone that locks itself while nobody touches it suspends the app.
        await MainActor.run { UIApplication.shared.isIdleTimerDisabled = true }
        do throws(Interpreter.Failure) {
            report(try ready(try started.get()))
            switch mode {
            case "cold":
                try await cold()
            case "warm":
                try await warm()
            case "cancel":
                try await cancel()
            case "first":
                try await first()
            default:
                throw Interpreter.Failure(message: "no such argument: \(mode)")
            }
            try await answer("recording")
            report(Ended(ended: ProcessInfo.processInfo.thermalState.rawValue))
        } catch {
            report(Failed(failed: error.message))
            exit(1)
        }
        exit(0)
    }

    /// One request, by its place in fixtures/trial.json: the first this
    /// process gives the engine.
    private static func cold() async throws(Interpreter.Failure) {
        try await answer("cold", try number(2))
    }

    /// The whole number the app was given as its argument at `place`.
    private static func number(_ place: Int) throws(Interpreter.Failure) -> Int {
        guard let number = CommandLine.arguments.dropFirst(place).first.flatMap({ Int($0) }) else {
            throw Interpreter.Failure(message: "a whole number is missing from the arguments")
        }
        return number
    }

    /// Cancels the request the argument names, the first this process gives
    /// the engine, as many microseconds into it as the next argument says;
    /// then asks for the one the last argument names.
    private static func first() async throws(Interpreter.Failure) {
        let trial = CancelTrial(slowest: try number(2), probe: try number(4))
        let delay = Double(try number(3)) / 1e6
        report(
            try await EngineThread("Cancel").run { () throws(Interpreter.Failure) in
                try trial.firstUse(after: delay)
            })
    }

    /// Each way of cancelling, on the request the argument names, the slowest
    /// of the warm runs, and on work that does not end; then every request
    /// once more, in the interpreter those cancels leave.
    private static func cancel() async throws(Interpreter.Failure) {
        let slowest = try number(2)
        let count = try await count()
        try await EngineThread("Cancel").run { () throws(Interpreter.Failure) in
            try CancelTrial(slowest: slowest, probe: count).run { report($0) }
        }
        for index in 0..<count {
            try await answer("cold", index)
        }
    }

    private static func count() async throws(Interpreter.Failure) -> Int {
        let count = try await EngineThread.shared.run { () throws(Interpreter.Failure) in
            try Interpreter.trialText("count")
        }
        return Int(count) ?? 0
    }

    /// The memory of the idle engine, then every request warm, then the
    /// points of a curve.
    private static func warm() async throws(Interpreter.Failure) {
        try? await Task.sleep(for: .seconds(2))
        report(Memory.read())
        try await answer("bytecode")
        for index in 0..<(try await count()) {
            try await answer("warm", index)
        }
        // Before the points, so that its first time is the first.
        try await answer("written")
        report(try await EngineThread.shared.run(Sampling.read))
        report(Memory.read())
    }

    /// Reports the record trial.py's `function` gives, for one request if it
    /// takes one.
    private static func answer(_ function: String, _ arguments: Int...) async throws(Interpreter.Failure) {
        let record = try await EngineThread.shared.run { () throws(Interpreter.Failure) in
            try Interpreter.trialText(function, arguments)
        }
        write(Data(record.utf8))
    }

    private static func ready(_ reading: EngineReady.Reading) throws(Interpreter.Failure) -> Ready {
        var system = utsname()
        uname(&system)
        let machine = withUnsafeBytes(of: &system.machine) {
            String(cString: $0.assumingMemoryBound(to: CChar.self).baseAddress!)
        }
        let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]
        #if DEBUG
            let release = false
        #else
            let release = true
        #endif
        return Ready(
            device: simulated ?? machine,
            simulator: simulated != nil,
            system: ProcessInfo.processInfo.operatingSystemVersionString,
            release: release,
            lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
            thermalState: ProcessInfo.processInfo.thermalState.rawValue,
            python: String(cString: Py_GetVersion()),
            sympy: try Interpreter.version(of: "sympy"),
            mpmath: try Interpreter.version(of: "mpmath"),
            fromLaunch: reading.fromLaunch,
            signpost: reading.signpost)
    }

    private static func report(_ record: some Encodable) {
        guard let json = try? JSONEncoder().encode(record) else { return }
        write(json)
    }

    private static func write(_ json: Data) {
        FileHandle.standardOutput.write(Data(prefix.utf8) + json + Data("\n".utf8))
    }
}
