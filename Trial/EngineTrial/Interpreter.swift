import Foundation
import os

/// The embedded CPython. It is initialised off the main actor, imports
/// sympy, and logs `sympy <version> imported`, or the failure.
enum Interpreter {
    private static let log = Logger(subsystem: "com.mattogrady.operand-trial", category: "engine")

    /// Initialises the interpreter and imports sympy, and returns the line it
    /// logged. `@concurrent` runs it on the global executor, never the main
    /// actor, and the precondition stops the app if it ever runs on the main
    /// thread.
    @concurrent
    static func start() async -> String {
        dispatchPrecondition(condition: .notOnQueue(.main))
        let line: String
        do {
            line = "sympy \(try importSymPy()) imported"
            log.notice("\(line, privacy: .public)")
        } catch {
            line = "sympy not imported: \(error.message)"
            log.error("\(line, privacy: .public)")
        }
        return line
    }

    struct Failure: Error {
        let message: String
    }

    /// Initialises CPython with the settings the CPython documentation gives
    /// for iOS, with its home in the app bundle's `python` folder, where the
    /// build phase puts the standard library and SymPy.
    private static func importSymPy() throws(Failure) -> String {
        guard let resources = Bundle.main.resourcePath else { throw Failure(message: "no resource path") }
        var preconfig = PyPreConfig()
        PyPreConfig_InitIsolatedConfig(&preconfig)
        preconfig.utf8_mode = 1
        try check(Py_PreInitialize(&preconfig), "Py_PreInitialize")

        var config = PyConfig()
        PyConfig_InitIsolatedConfig(&config)
        defer { PyConfig_Clear(&config) }
        config.buffered_stdio = 0
        config.write_bytecode = 0
        config.install_signal_handlers = 1
        config.use_system_logger = 1
        try withUnsafeMutablePointer(to: &config) { pointer throws(Failure) in
            try check(PyConfig_SetBytesString(pointer, &pointer.pointee.home, resources + "/python"), "home")
            try check(Py_InitializeFromConfig(pointer), "Py_InitializeFromConfig")
        }

        guard let sympy = PyImport_ImportModule("sympy") else {
            PyErr_Print()
            throw Failure(message: "import sympy raised; the traceback is in the log")
        }
        defer { Py_DecRef(sympy) }
        guard let version = PyObject_GetAttrString(sympy, "__version__") else {
            PyErr_Print()
            throw Failure(message: "sympy has no __version__")
        }
        defer { Py_DecRef(version) }
        guard let text = PyUnicode_AsUTF8(version) else {
            PyErr_Print()
            throw Failure(message: "sympy.__version__ is not text")
        }
        return String(cString: text)
    }

    private static func check(_ status: PyStatus, _ step: String) throws(Failure) {
        if PyStatus_Exception(status) != 0 {
            let message = status.err_msg.map { String(cString: $0) } ?? "no message"
            throw Failure(message: "\(step): \(message)")
        }
    }
}
