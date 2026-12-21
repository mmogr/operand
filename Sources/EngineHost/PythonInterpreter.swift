/// The embedded interpreter, as `EngineHost` uses it: the CPython C API
/// behind the iOS target SymPyEngine, the one that links Python, or a
/// script in the tests. It runs one call at a time on a thread of its own,
/// the one that started it, and holds the bridge (`bridge/`), which turns a
/// request's bytes into a reply's.
///
/// `EngineHost` keeps to this order, and an interpreter may rely on it:
/// `start` once, before anything else; then, one at a time, `send`, which
/// `settle` follows, and `restore` too when `send` was interrupted or failed.
/// `interrupt` may come from any thread at any time.
public protocol PythonInterpreter: Sendable {
    /// Starts the interpreter and imports the bridge.
    func start() async throws(InterpreterFailure)

    /// The bridge's reply to the encoded request `request`, or
    /// `.interrupted` when an interrupt stopped the call.
    func send(_ request: [UInt8]) async throws(InterpreterFailure) -> [UInt8]

    /// Asks the call that is running to stop, and returns at once. It does
    /// nothing when no call is running; one sent as a call ends may still be
    /// pending, which `settle` drops.
    func interrupt()

    /// Drops an interrupt that was sent and has not landed, so it cannot
    /// stop the next call.
    func settle() async

    /// Puts back what a stopped or failed call may have left half done in
    /// SymPy's and mpmath's state.
    func restore() async throws(InterpreterFailure)
}

/// Why an interpreter's call gave no reply. It carries no text: nothing an
/// interpreter says reaches the screen.
public enum InterpreterFailure: Error, Hashable, Sendable {
    /// An interrupt stopped the call.
    case interrupted
    /// The interpreter could not start, or the call raised past the bridge.
    case failed
}
