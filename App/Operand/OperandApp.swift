import AppUI
import EngineHost
import SwiftUI
import SymPyEngine
import WorksheetStore
import os

@main
struct OperandApp: App {
    /// SymPy, run by the bridge in the embedded CPython. It starts loading
    /// once the first frame is up, and nothing on screen waits for it.
    private let engine: HostedEngine
    /// The worksheet saved last, read before anything else, and saved again
    /// as it changes.
    private let store: WorksheetStore
    /// The open worksheet, made once here and not in the body, which can run
    /// again.
    private let session: Session
    /// The clock the engine, the worksheet and its store measure their
    /// delays on.
    private let clock = ContinuousClock()
    /// From the app's start until the worksheet first appears, a signpost
    /// interval named `First frame`; reading the worksheet is one of its own
    /// inside it, and the engine's loading, `Engine ready`, follows.
    private let firstFrame: OSSignpostIntervalState
    @State private var drawn = false
    private static let signposter = OSSignposter(subsystem: "com.mattogrady.operand", category: "launch")

    init() {
        TitleTrace.begin()
        firstFrame = Self.signposter.beginInterval("First frame", id: Self.signposter.makeSignpostID())
        engine = HostedEngine(SymPy.interpreter, clock: clock)
        store = WorksheetStore(folder: WorksheetStore.appFolder, clock: clock)
        session = Session(store.opening, engine: engine, clock: clock, saving: store)
    }

    var body: some Scene {
        WindowGroup {
            if AnimationProbe.mode.contains("bare") {
                BareMenu().onAppear { AnimationProbe.start() }
            } else {
            WorksheetView(session: session)
                .onAppear {
                    AnimationProbe.start()
                    guard !drawn else { return }
                    drawn = true
                    Self.signposter.endInterval("First frame", firstFrame)
                }
                .task {
                    if AnimationProbe.mode.contains("late") { try? await Task.sleep(for: .seconds(8)) }
                    if AnimationProbe.mode.contains("never") { try? await Task.sleep(for: .seconds(400)) }
                    await engine.load()
                }
            }
        }
    }
}
