import Editor
import Keypad
import SwiftUI

/// The worksheet's toolbar: Graph, Variables, Undo and a menu. Variables,
/// drawn as a list, sends `showVariables`, which opens the Variables panel.
/// Undo sends `undo`, and its menu, on a long press, holds Redo, which sends
/// `redo`. The menu at the end holds what is wanted least: Clear worksheet,
/// which sends `clear`, and Help, which sends `showHelp` and opens Help. Graph
/// shows and hides the graph, is drawn and read as on while it shows, and
/// takes a line dropped on it.
struct WorksheetToolbar: ToolbarContent {
    let canUndo: Bool
    let canRedo: Bool
    let undo: () -> Void
    let redo: () -> Void
    let canClear: Bool
    let clear: () -> Void
    let showHelp: () -> Void
    let showVariables: () -> Void
    @Binding var showsGraph: Bool
    /// Takes the lines dropped on Graph, and gives whether it plotted one.
    let dropOnGraph: ([LiftedLine]) -> Bool

    /// The menu's label, which no key or tab of the keypad has.
    static let menu = "Worksheet menu"
    /// The Variables button's label, which VoiceOver reads.
    static let variables = "Variables"
    /// The Variables button's icon: a list beside its marks, as the panel
    /// lists names and their values, rather than a sign of the keypad's.
    static let variablesIcon = "list.bullet.rectangle"

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Toggle(isOn: $showsGraph) {
                // The system's toolbar takes a drop on an image, and none on
                // the toggle, or on a label with a title.
                Image(systemName: "chart.xyaxis.line")
                    .foregroundStyle(showsGraph ? KeypadView.graphite : .white)
                    .accessibilityLabel(Text("Graph"))
                    .dropDestination(for: LiftedLine.self) { lines, _ -> Bool in dropOnGraph(lines) }
            }
            .tint(showsGraph ? KeypadView.amber : .white)
            Button(Self.variables, systemImage: Self.variablesIcon, action: showVariables)
            Menu("Undo", systemImage: "arrow.uturn.backward") {
                Button("Redo", systemImage: "arrow.uturn.forward", action: redo)
                    .disabled(!canRedo)
            } primaryAction: {
                undo()
            }
            .disabled(!canUndo && !canRedo)
            Menu(Self.menu, systemImage: "ellipsis") {
                Button("Clear worksheet", systemImage: "trash", role: .destructive, action: clear)
                    .disabled(!canClear)
                Button(HelpScreen.title, systemImage: "questionmark.circle", action: showHelp)
            }
        }
    }
}
