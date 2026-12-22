import SwiftUI

/// The worksheet's toolbar: Graph, Variables and Undo. Undo undoes the
/// latest step, and its menu, on a long press, holds Redo. Graph and
/// Variables are drawn dimmed, as the app has no graph or Variables panel.
struct WorksheetToolbar: ToolbarContent {
    let session: Session

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button("Graph", systemImage: "chart.xyaxis.line") {}
                .disabled(true)
            Button("Variables", systemImage: "x.squareroot") {}
                .disabled(true)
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
