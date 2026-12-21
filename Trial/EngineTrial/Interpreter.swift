import Foundation

/// The embedded CPython. Between calls no thread holds its lock, the GIL, so
/// any thread can call it through `withLock`.
enum Interpreter {
    struct Failure: Error {
        let message: String
    }

    /// Initialises CPython, imports sympy, and gives up the lock this thread
    /// took by initialising. Called once, on the engine's thread; the
    /// precondition stops the app if it ever runs on the main one.
    static func start() throws(Failure) {
        dispatchPrecondition(condition: .notOnQueue(.main))
        try initialise()
        defer { PyEval_SaveThread() }
        guard let sympy = PyImport_ImportModule("sympy") else { throw raised("import sympy") }
        Py_DecRef(sympy)
    }

    /// Runs `body` on the calling thread, which holds the interpreter's lock
    /// until it returns.
    static func withLock<Success>(_ body: () throws(Failure) -> Success) throws(Failure) -> Success {
        let state = PyGILState_Ensure()
        defer { PyGILState_Release(state) }
        return try body()
    }

    /// The version the Python package `name` gives itself.
    static func version(of name: String) throws(Failure) -> String {
        try withLock { () throws(Failure) in
            guard let package = PyImport_ImportModule(name) else { throw raised("import \(name)") }
            defer { Py_DecRef(package) }
            guard let version = PyObject_GetAttrString(package, "__version__") else {
                throw raised("\(name).__version__")
            }
            defer { Py_DecRef(version) }
            guard let text = PyUnicode_AsUTF8(version) else { throw raised("\(name).__version__") }
            return String(cString: text)
        }
    }

    /// Prints the Python exception that is set to the log, and clears it.
    private static func raised(_ step: String) -> Failure {
        PyErr_Print()
        return Failure(message: "\(step) raised; the traceback is in the log")
    }

    /// Initialises CPython with the settings the CPython documentation gives
    /// for iOS, with its home in the app bundle's `python` folder, where the
    /// build phase puts the standard library and SymPy.
    private static func initialise() throws(Failure) {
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
    }

    private static func check(_ status: PyStatus, _ step: String) throws(Failure) {
        if PyStatus_Exception(status) != 0 {
            let message = status.err_msg.map { String(cString: $0) } ?? "no message"
            throw Failure(message: "\(step): \(message)")
        }
    }
}
