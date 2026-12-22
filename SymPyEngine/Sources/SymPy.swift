import EngineHost

/// SymPy, run by the bridge in the CPython the app embeds.
public enum SymPy {
    /// The interpreter of the process, for a `HostedEngine` to run SymPy in.
    /// CPython starts once in a process, so there is one; starting it again
    /// gives the first start's outcome.
    public static let interpreter: any PythonInterpreter = CPythonInterpreter()
}
