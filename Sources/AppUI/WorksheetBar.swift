import Editor
import Keypad
import SwiftUI
import Worksheet

/// Puts the worksheet's bars on its lines, keypad and graph, which are its
/// `content`: the keypad's tabs, one of which was tapped when `choose` is sent
/// it, and the toolbar, with what that opens: Clear worksheet's question, Help,
/// Licences and the Variables panel. A tap on a name in that panel sends `reveal` the
/// line that defines it.
struct WorksheetBar<Content: View>: View {
    let session: Session
    let edited: EditedRow
    let systemUndo: SystemUndo
    @Binding var showsGraph: Bool
    let dropOnGraph: ([LiftedLine]) -> Bool
    let reveal: (LineID) -> Void
    let choose: (KeypadTab) -> Void
    @ViewBuilder let content: Content
    /// What is open, and whether it is asked if the worksheet is to be cleared.
    @State private var showsHelp = false
    @State private var showsLicences = false
    @State private var showsVariables = false
    @State private var asksToClear = false
    @State private var isAtTheSide = false
    @Environment(\.horizontalSizeClass) private var widthClass

    var body: some View {
        KeypadTabBar(
            chosen: session.editor.face.tab, showsKeys: !showsGraph || widthClass == .regular, choose: choose
        ) {
            WorksheetToolbar(
                canUndo: session.canUndo, canRedo: session.canRedo, undo: systemUndo.undo, redo: systemUndo.redo,
                canClear: session.history.present.canClear, clear: { asksToClear = true },
                showHelp: { showsHelp = true }, showLicences: { showsLicences = true },
                showVariables: { showsVariables = true },
                leavesOutGraph: isAtTheSide && edited.isTitleTyped(in: session.history.present),
                showsGraph: $showsGraph, dropOnGraph: dropOnGraph)
        } content: {
            content
                .environment(\.linesFade, isAtTheSide ? 0 : LinesFade.height)
                .onGeometryChange(for: Bool.self) {
                    WorksheetToolbar.isAtTheSide($0.safeAreaInsets)
                } action: {
                    isAtTheSide = $0
                }
        }
        .stillMenusForATest()
        .alert("Clear the worksheet?", isPresented: $asksToClear) {
            Button("Cancel", role: .cancel) {}
            Button("Clear", role: .destructive) { session.clear() }
        } message: {
            Text(session.clearingQuestion)
        }
        .sheet(isPresented: $showsHelp) {
            NavigationStack { HelpScreen() }
        }
        .sheet(isPresented: $showsLicences) {
            NavigationStack { LicencesScreen() }
        }
        .sheet(isPresented: $showsVariables) {
            NavigationStack {
                VariablesPanel(
                    sections: session.history.present.variables(in: session.shown), needsDecimal: session.askForDecimal
                ) { line in
                    showsVariables = false
                    reveal(line)
                }
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(KeypadView.graphite)
        }
    }
}
