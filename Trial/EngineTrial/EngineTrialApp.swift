import SwiftUI

/// Starts the interpreter once the window is up, shows the line it logs, and
/// then does what the app's argument asks for.
@main
struct EngineTrialApp: App {
    @State private var line = "Starting the interpreter"

    init() {
        EngineReady.begin()
    }

    var body: some Scene {
        WindowGroup {
            Text(line)
                .padding()
                .task {
                    let started = await Engine.start()
                    line = started.line
                    await Trial.run(started.ready)
                }
        }
    }
}
