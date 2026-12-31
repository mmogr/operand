import EngineHost
import Testing

@testable import SymPyEngine

/// The app carries the bytecode of its Python, so no start of it compiles
/// what it imports. scripts/check_engine_bundle.sh holds that of every file in
/// the app, and that each file's bytecode is of the file; this asks the
/// interpreter in the app of the modules it has loaded.
@Suite(.timeLimit(.minutes(5)))
struct BytecodeTests {
    @Test func noModuleLoadedWhenTheEngineIsReadyIsFromASourceWithoutBytecode() async throws {
        let interpreter = try #require(SymPy.interpreter as? CPythonInterpreter)
        try await interpreter.start()
        let loaded = try await interpreter.modulesFromSource()
        // One of each that is loaded: the standard library, mpmath, SymPy and
        // the bridge.
        for module in ["json", "mpmath", "sympy.core.add", "bridge", "bridge.state"] {
            #expect(loaded[module] != nil, "\(module) is not loaded from a source")
        }
        let compiled = loaded.filter { !$0.value }.keys.sorted()
        #expect(compiled.isEmpty, "of \(loaded.count) modules, compiled at this start: \(compiled)")
    }
}
