import AppUI
import EngineHost
import SwiftUI
import SymPyEngine

@main
struct OperandApp: App {
    /// SymPy, run by the bridge in the embedded CPython. It starts loading
    /// once the first frame is up, and nothing on screen waits for it.
    private let engine: HostedEngine
    /// The clock the engine and the worksheet measure their delays on.
    private let clock = ContinuousClock()

    init() {
        engine = HostedEngine(SymPy.interpreter, clock: clock)
    }

    var body: some Scene {
        WindowGroup {
            WorksheetView(engine: engine, clock: clock)
                .task { await engine.load() }
        }
    }
}
