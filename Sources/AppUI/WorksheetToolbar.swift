import SwiftUI

/// The worksheet's toolbar: Graph, Variables and Undo. Variables sends
/// `showVariables`, which opens the Variables panel. Undo sends `undo`, and
/// its menu, on a long press, holds Redo, which sends `redo`. Graph is drawn
/// dimmed, as the app has no graph.
struct WorksheetToolbar: ToolbarContent {
    let canUndo: Bool
    let canRedo: Bool
    let undo: () -> Void
    let redo: () -> Void
    let showVariables: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button("Graph", systemImage: "chart.xyaxis.line") {}
                .disabled(true)
            Button("Variables", systemImage: "x.squareroot", action: showVariables)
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
