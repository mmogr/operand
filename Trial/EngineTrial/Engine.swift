import os

/// Starts the interpreter on its own thread, and logs
/// `sympy <version> imported`, or the failure.
enum Engine {
    private static let log = Logger(subsystem: "com.mattogrady.operand-trial", category: "engine")

    /// The version is read on the executor's thread, not the engine's, so an
    /// engine that kept the interpreter's lock while idle would never log the
    /// line.
    @concurrent
    static func start() async -> (line: String, ready: Result<EngineReady.Reading, Interpreter.Failure>) {
        do throws(Interpreter.Failure) {
            let ready = try await EngineThread.shared.run { () throws(Interpreter.Failure) in
                try Interpreter.start()
                // Loads the trial's own module, as the app's engine would its own.
                _ = try Interpreter.trialText("count")
                // What a cancelled request is undone to.
                _ = try Interpreter.trialText("record")
                return EngineReady.end()
            }
            let line = "sympy \(try Interpreter.version(of: "sympy")) imported"
            log.notice("\(line, privacy: .public)")
            return (line, .success(ready))
        } catch {
            let line = "sympy not imported: \(error.message)"
            log.error("\(line, privacy: .public)")
            return (line, .failure(error))
        }
    }
}
