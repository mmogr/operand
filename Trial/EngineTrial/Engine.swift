import os

/// Starts the interpreter on its own thread, and logs
/// `sympy <version> imported`, or the failure.
enum Engine {
    private static let log = Logger(subsystem: "com.mattogrady.operand-trial", category: "engine")

    /// Returns the line it logged. The version is read on the executor's
    /// thread, not the engine's, so an engine that kept the interpreter's lock
    /// while idle would never log the line.
    @concurrent
    static func start() async -> String {
        let line: String
        do throws(Interpreter.Failure) {
            try await EngineThread.shared.run(Interpreter.start)
            line = "sympy \(try Interpreter.sympyVersion()) imported"
            log.notice("\(line, privacy: .public)")
        } catch {
            line = "sympy not imported: \(error.message)"
            log.error("\(line, privacy: .public)")
        }
        return line
    }
}
