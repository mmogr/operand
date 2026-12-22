import SwiftUI

/// The worksheet's toolbar: Graph, Variables, Help and Undo. Variables,
/// drawn as a list, sends `showVariables`, which opens the Variables panel,
/// and Help sends `showHelp`, which opens Help. Undo sends `undo`, and its
/// menu, on a long press, holds Redo, which sends `redo`. Graph is drawn
/// dimmed, as the app has no graph.
struct WorksheetToolbar: ToolbarContent {
    let canUndo: Bool
    let canRedo: Bool
    let undo: () -> Void
    let redo: () -> Void
    let showHelp: () -> Void
    let showVariables: () -> Void

    /// The Variables button's label, which VoiceOver reads.
    static let variables = "Variables"
    /// The Variables button's icon: a list beside its marks, as the panel
    /// lists names and their values, rather than a sign of the keypad's.
    static let variablesIcon = "list.bullet.rectangle"

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button("Graph", systemImage: "chart.xyaxis.line") {}
                .disabled(true)
            Button(Self.variables, systemImage: Self.variablesIcon, action: showVariables)
            Button(HelpScreen.title, systemImage: "questionmark.circle", action: showHelp)
            Menu("Undo", systemImage: "arrow.uturn.backward") {
                Button("Redo", systemImage: "arrow.uturn.forward", action: redo)
                    .disabled(!canRedo)
            } primaryAction: {
                undo()
            }
            .disabled(!canUndo && !canRedo)
        }
    }
}
