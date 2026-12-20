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
            default:
                throw Interpreter.Failure(message: "no such argument: \(mode)")
            }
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
        guard let index = CommandLine.arguments.dropFirst(2).first.flatMap({ Int($0) }) else {
            throw Interpreter.Failure(message: "cold takes a request's number")
        }
        try await answer("cold", index)
    }

    /// The memory of the idle engine, then every request warm, then the
    /// points of a curve.
    private static func warm() async throws(Interpreter.Failure) {
        try? await Task.sleep(for: .seconds(2))
        report(Memory.read())
        try await answer("bytecode")
        let count = try await EngineThread.shared.run { () throws(Interpreter.Failure) in
            try Interpreter.trialText("count")
        }
        for index in 0..<(Int(count) ?? 0) {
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
