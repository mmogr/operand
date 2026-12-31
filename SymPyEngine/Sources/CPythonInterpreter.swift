internal import CPython
import EngineHost
import Foundation
import os

/// The embedded CPython, holding the bridge (`bridge/`), as `HostedEngine`
/// uses it through `PythonInterpreter`. Every call runs on one thread of its
/// own (`InterpreterThread`), which started the interpreter; between calls
/// no thread holds the interpreter's lock.
///
/// - `start` starts the interpreter with its home in `home`, where the app's
///   build phase puts the standard library, SymPy, mpmath and the bridge,
///   imports the bridge, and records SymPy's state (`bridge.state.record`).
/// - `send` calls `bridge.reply`, which raises nothing but the
///   KeyboardInterrupt an interrupt raises.
/// - `interrupt` interrupts only while a `send` runs; `settle` drops one that
///   did not land; `restore` calls `bridge.state.restore`.
///
/// CPython starts once in a process, so there is one of these,
/// `SymPy.interpreter`, and a second `start` gives the first one's outcome.
final class CPythonInterpreter: PythonInterpreter {
    private let thread = InterpreterThread()
    private let home: String
    /// Whether a `send` is running, so an interrupt can land in it.
    private let running = OSAllocatedUnfairLock(initialState: false)
    /// Whether the first `start` succeeded, once it has ended.
    private let started = OSAllocatedUnfairLock<Bool?>(initialState: nil)

    /// An interpreter whose standard library and packages are in `home`: by
    /// default the app bundle's `python` folder.
    init(home: String = (Bundle.main.resourcePath ?? "") + "/python") {
        self.home = home
    }

    func start() async throws(InterpreterFailure) {
        let home = home
        let started = started
        // Each start runs on the one thread in turn, so only the first starts.
        try await thread.run { () throws(InterpreterFailure) in
            if let succeeded = started.withLock({ $0 }) {
                guard succeeded else { throw .failed }
                return
            }
            do throws(InterpreterFailure) {
                try Self.start(home: home)
                started.withLock { $0 = true }
            } catch {
                started.withLock { $0 = false }
                throw error
            }
        }
    }

    /// Starts the interpreter and records SymPy's state, on the thread every
    /// call runs on, which then gives up the interpreter's lock.
    private static func start(home: String) throws(InterpreterFailure) {
        try initialise(home: home)
        defer { PyEval_SaveThread() }
        try call("bridge.state", "record")
    }

    func send(_ request: [UInt8]) async throws(InterpreterFailure) -> [UInt8] {
        let running = running
        return try await thread.run { () throws(InterpreterFailure) -> [UInt8] in
            let state = PyGILState_Ensure()
            defer { PyGILState_Release(state) }
            running.withLock { $0 = true }
            // Not while holding the interpreter's lock and this one, as an
            // interrupt takes this one and not the interpreter's.
            defer { running.withLock { $0 = false } }
            return try Self.reply(to: request)
        }
    }

    func interrupt() {
        running.withLock { running in
            if running { cpython_interrupt() }
        }
    }

    func settle() async {
        await thread.run {
            let state = PyGILState_Ensure()
            defer { PyGILState_Release(state) }
            cpython_settle()
        }
    }

    func restore() async throws(InterpreterFailure) {
        try await thread.run { () throws(InterpreterFailure) in
            let state = PyGILState_Ensure()
            defer { PyGILState_Release(state) }
            try Self.call("bridge.state", "restore")
        }
    }

    #if DEBUG
        /// Each module Python has loaded from a file of source, by name, with
        /// whether it came from bytecode: whether the file where the
        /// interpreter looks for that is of its version, and marked to be
        /// taken without a look at the source. In debug builds alone, for
        /// the engine's tests.
        func modulesFromSource() async throws(InterpreterFailure) -> [String: Bool] {
            try await thread.run { () throws(InterpreterFailure) -> [String: Bool] in
                let state = PyGILState_Ensure()
                defer { PyGILState_Release(state) }
                // How such bytecode begins: the version's number, then the
                // flags of unchecked-hash, each in four bytes, the least first.
                let taken = [UInt32(PyImport_GetMagicNumber()), 1].flatMap { number in
                    withUnsafeBytes(of: number.littleEndian, Array.init)
                }
                var found: [String: Bool] = [:]
                var position = 0
                var name: UnsafeMutablePointer<PyObject>?
                var module: UnsafeMutablePointer<PyObject>?
                while PyDict_Next(PyImport_GetModuleDict(), &position, &name, &module) != 0 {
                    guard let name = Self.text(name), let spec = Self.attribute("__spec__", of: module) else {
                        continue
                    }
                    defer { Py_DecRef(spec) }
                    let origin = Self.attribute("origin", of: spec)
                    let cached = Self.attribute("cached", of: spec)
                    defer {
                        Py_DecRef(origin)
                        Py_DecRef(cached)
                    }
                    guard let source = Self.text(origin), source.hasSuffix(".py") else { continue }
                    let bytecode = Self.text(cached).flatMap { try? Data(contentsOf: URL(filePath: $0)) }
                    found[name] = bytecode?.starts(with: taken) ?? false
                }
                return found
            }
        }

        /// The attribute `name` of `object`, or none where it has none.
        private static func attribute(
            _ name: String, of object: UnsafeMutablePointer<PyObject>?
        ) -> UnsafeMutablePointer<PyObject>? {
            let found = PyObject_GetAttrString(object, name)
            if found == nil { PyErr_Clear() }
            return found
        }

        /// The text of `object`, or none where it is no string of Python's.
        private static func text(_ object: UnsafeMutablePointer<PyObject>?) -> String? {
            guard let object, let text = PyUnicode_AsUTF8(object) else {
                PyErr_Clear()
                return nil
            }
            return String(cString: text)
        }
    #endif

    /// The bridge's reply, called holding the interpreter's lock.
    private static func reply(to request: [UInt8]) throws(InterpreterFailure) -> [UInt8] {
        guard let bridge = PyImport_ImportModule("bridge") else { throw raised() }
        defer { Py_DecRef(bridge) }
        guard let function = PyObject_GetAttrString(bridge, "reply") else { throw raised() }
        defer { Py_DecRef(function) }
        let argument = request.withUnsafeBufferPointer { buffer in
            buffer.withMemoryRebound(to: CChar.self) { PyBytes_FromStringAndSize($0.baseAddress, buffer.count) }
        }
        guard let argument else { throw raised() }
        defer { Py_DecRef(argument) }
        guard let answer = PyObject_CallOneArg(function, argument) else { throw raised() }
        defer { Py_DecRef(answer) }
        var start: UnsafeMutablePointer<CChar>?
        var length = 0
        guard PyBytes_AsStringAndSize(answer, &start, &length) == 0, let start else { throw raised() }
        return start.withMemoryRebound(to: UInt8.self, capacity: length) { bytes in
            Array(UnsafeBufferPointer(start: bytes, count: length))
        }
    }

    /// Calls the function `name` of the module `module` with no argument,
    /// holding the interpreter's lock.
    private static func call(_ module: String, _ name: String) throws(InterpreterFailure) {
        guard let found = PyImport_ImportModule(module) else { throw raised() }
        defer { Py_DecRef(found) }
        guard let function = PyObject_GetAttrString(found, name) else { throw raised() }
        defer { Py_DecRef(function) }
        guard let result = PyObject_CallNoArgs(function) else { throw raised() }
        Py_DecRef(result)
    }

    /// Clears the exception that is set, and says whether an interrupt
    /// raised it. Its text goes nowhere: no message of Python's leaves here.
    private static func raised() -> InterpreterFailure {
        let interrupted = cpython_interrupted()
        PyErr_Clear()
        return interrupted ? .interrupted : .failed
    }

    /// Starts CPython with the settings its documentation gives for iOS,
    /// with its home in `home`, on the calling thread, which keeps the lock.
    private static func initialise(home: String) throws(InterpreterFailure) {
        var preconfig = PyPreConfig()
        PyPreConfig_InitIsolatedConfig(&preconfig)
        preconfig.utf8_mode = 1
        guard PyStatus_Exception(Py_PreInitialize(&preconfig)) == 0 else { throw .failed }
        var config = PyConfig()
        PyConfig_InitIsolatedConfig(&config)
        defer { PyConfig_Clear(&config) }
        config.buffered_stdio = 0
        config.write_bytecode = 0
        // So an interrupt raises KeyboardInterrupt.
        config.install_signal_handlers = 1
        config.use_system_logger = 0
        // Sets are ordered by hash, and SymPy's answers turn on the order
        // of some: the seed is the one the scripts' interpreter has.
        config.use_hash_seed = 1
        config.hash_seed = 0
        let started = withUnsafeMutablePointer(to: &config) { pointer in
            PyStatus_Exception(PyConfig_SetBytesString(pointer, &pointer.pointee.home, home)) == 0
                && PyStatus_Exception(Py_InitializeFromConfig(pointer)) == 0
        }
        guard started else { throw .failed }
    }
}
