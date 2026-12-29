import AppUI
import EngineHost
import Intervals
import SwiftUI
import SymPyEngine
import WorksheetStore

@main
struct OperandApp: App {
    /// Has the app stay upright on a phone that does not fold.
    @UIApplicationDelegateAdaptor(TurningDelegate.self) private var turning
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
    private let firstFrame: Signposts.Interval
    @State private var drawn = false
    private static let signposts = Signposts(category: "launch")

    init() {
        firstFrame = Self.signposts.begin("First frame", on: clock)
        engine = HostedEngine(SymPy.interpreter, clock: clock)
        store = WorksheetStore(folder: WorksheetStore.appFolder, clock: clock)
        session = Session(store.opening, engine: engine, clock: clock, saving: store)
    }

    var body: some Scene {
        WindowGroup {
            WorksheetView(session: session)
                .onAppear {
                    guard !drawn else { return }
                    drawn = true
                    Self.signposts.end(firstFrame)
                }
                .task { await engine.load() }
        }
    }
}
