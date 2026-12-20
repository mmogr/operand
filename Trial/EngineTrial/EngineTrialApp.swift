import SwiftUI

/// Starts the interpreter once the window is up, and shows the line it logs.
@main
struct EngineTrialApp: App {
    @State private var line = "Starting the interpreter"

    var body: some Scene {
        WindowGroup {
            Text(line)
                .padding()
                .task { line = await Interpreter.start() }
        }
    }
}
