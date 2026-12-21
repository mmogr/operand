import Foundation

/// The embedded CPython. Between calls no thread holds its lock, the GIL, so
/// any thread can call it through `withLock`.
enum Interpreter {
    struct Failure: Error {
        let message: String
        /// Whether the Python code was stopped by an interrupt.
        var interrupted = false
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

    /// Drops an interrupt that was sent to the calling thread and has not
    /// landed.
    static func settle() {
        let state = PyGILState_Ensure()
        defer { PyGILState_Release(state) }
        interrupt_settle()
    }

    /// The version the Python package `name` gives itself.
    static func version(of name: String) throws(Failure) -> String {
        try withLock { () throws(Failure) in
            try text(attribute("__version__", of: name), name)
        }
    }

    /// What the function of Trial/Python/trial.py called `function` returns
    /// for whole numbers, as text.
    static func trialText(_ function: String, _ arguments: [Int] = []) throws(Failure) -> String {
        try withLock { () throws(Failure) in
            try text(call(function, arguments), function)
        }
    }

    /// The same for a function that returns an array of doubles as bytes.
    static func trialDoubles(_ function: String, _ arguments: [Int]) throws(Failure) -> [Double] {
        try withLock { () throws(Failure) in
            let bytes = try call(function, arguments)
            defer { Py_DecRef(bytes) }
            guard let start = PyBytes_AsString(bytes) else { throw raised(function) }
            return UnsafeRawBufferPointer(start: start, count: PyBytes_Size(bytes))
                .withMemoryRebound(to: Double.self) { Array($0) }
        }
    }

    private static func attribute(_ name: String, of module: String) throws(Failure) -> UnsafeMutablePointer<PyObject> {
        guard let package = PyImport_ImportModule(module) else { throw raised("import \(module)") }
        defer { Py_DecRef(package) }
        guard let value = PyObject_GetAttrString(package, name) else { throw raised("\(module).\(name)") }
        return value
    }

    private static func call(_ name: String, _ arguments: [Int]) throws(Failure) -> UnsafeMutablePointer<PyObject> {
        let function = try attribute(name, of: "trial")
        defer { Py_DecRef(function) }
        guard let tuple = PyTuple_New(arguments.count) else { throw raised(name) }
        defer { Py_DecRef(tuple) }
        for (index, argument) in arguments.enumerated() {
            // The tuple takes the number over, so it is not given back here.
            PyTuple_SetItem(tuple, index, PyLong_FromLong(argument))
        }
        guard let result = PyObject_CallObject(function, tuple) else { throw raised(name) }
        return result
    }

    /// The text of a Python string, which it gives back.
    private static func text(_ string: UnsafeMutablePointer<PyObject>, _ step: String) throws(Failure) -> String {
        defer { Py_DecRef(string) }
        guard let text = PyUnicode_AsUTF8(string) else { throw raised(step) }
        return String(cString: text)
    }

    /// Takes the Python exception that is set, and prints its traceback to
    /// the log unless it is an interrupt's.
    private static func raised(_ step: String) -> Failure {
        if interrupt_is_raised() {
            PyErr_Clear()
            return Failure(message: "\(step) was interrupted", interrupted: true)
        }
        let exception = PyErr_GetRaisedException()
        defer { Py_DecRef(exception) }
        PyErr_DisplayException(exception)
        let description = PyObject_Repr(exception)
        defer { Py_DecRef(description) }
        let text = description.flatMap { PyUnicode_AsUTF8($0) }.map { String(cString: $0) }
        return Failure(message: "\(step) raised \(text ?? "an exception"); the traceback is in the log")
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
