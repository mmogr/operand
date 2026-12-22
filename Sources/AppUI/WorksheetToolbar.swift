import SwiftUI

/// The worksheet's toolbar: Graph, Variables and Undo. Variables sends
/// `showVariables`, which opens the Variables panel. Undo undoes the latest
/// step, and its menu, on a long press, holds Redo. Graph is drawn dimmed,
/// as the app has no graph.
struct WorksheetToolbar: ToolbarContent {
    let session: Session
    let showVariables: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button("Graph", systemImage: "chart.xyaxis.line") {}
                .disabled(true)
            Button("Variables", systemImage: "x.squareroot", action: showVariables)
            Menu("Undo", systemImage: "arrow.uturn.backward") {
                Button("Redo", systemImage: "arrow.uturn.forward") { session.redo() }
                    .disabled(!session.canRedo)
            } primaryAction: {
                session.undo()
            }
            .disabled(!session.canUndo && !session.canRedo)
        }
    }
}
