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
            case "ready":
                // Idle: the engine is loaded and has nothing to do.
                try? await Task.sleep(for: .seconds(2))
                report(Memory.read())
            default:
                throw Interpreter.Failure(message: "no such argument: \(mode)")
            }
        } catch {
            report(Failed(failed: error.message))
            exit(1)
        }
        exit(0)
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
        FileHandle.standardOutput.write(Data(prefix.utf8) + json + Data("\n".utf8))
    }
}
