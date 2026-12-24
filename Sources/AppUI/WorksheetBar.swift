import Editor
import SwiftUI
import Worksheet

/// Puts the worksheet's toolbar on its lines, keypad and graph, with what the
/// toolbar opens: Clear worksheet's question, Help and the Variables panel.
/// A tap on a name in that panel sends `reveal` the line that defines it.
struct WorksheetBar: ViewModifier {
    let session: Session
    let edited: EditedRow
    let systemUndo: SystemUndo
    @Binding var showsGraph: Bool
    let dropOnGraph: ([LiftedLine]) -> Bool
    let reveal: (LineID) -> Void
    /// What is open, and whether it is asked if the worksheet is to be cleared.
    @State private var showsHelp = false
    @State private var showsVariables = false
    @State private var asksToClear = false
    @State private var isAtTheSide = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: Bool.self) {
                WorksheetToolbar.isAtTheSide($0.safeAreaInsets)
            } action: {
                isAtTheSide = $0
            }
            .toolbar {
                WorksheetToolbar(
                    canUndo: session.canUndo, canRedo: session.canRedo, undo: systemUndo.undo, redo: systemUndo.redo,
                    canClear: session.history.present.canClear, clear: { asksToClear = true },
                    showHelp: { showsHelp = true }, showVariables: { showsVariables = true },
                    leavesOutGraph: isAtTheSide && edited.isTitleTyped(in: session.history.present),
                    showsGraph: $showsGraph, dropOnGraph: dropOnGraph)
            }
            .alert("Clear the worksheet?", isPresented: $asksToClear) {
                Button("Cancel", role: .cancel) {}
                Button("Clear", role: .destructive) { session.clear() }
            } message: {
                Text(session.clearingQuestion)
            }
            .sheet(isPresented: $showsHelp) {
                NavigationStack { HelpScreen() }
            }
            .sheet(isPresented: $showsVariables) {
                NavigationStack {
                    VariablesPanel(sections: session.history.present.variables) { line in
                        showsVariables = false
                        reveal(line)
                    }
                    .navigationTitle("Variables")
                }
                .presentationDetents([.medium, .large])
            }
    }
}
