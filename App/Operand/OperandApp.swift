import AppUI
import EngineHost
import SwiftUI
import SymPyEngine

@main
struct OperandApp: App {
    /// SymPy, run by the bridge in the embedded CPython. It starts loading
    /// once the first frame is up, and nothing on screen waits for it.
    private let engine = HostedEngine(SymPy.interpreter, clock: ContinuousClock())

    var body: some Scene {
        WindowGroup {
            WorksheetView(engine: engine)
                .task { await engine.load() }
        }
    }
}
