import Editor
import Keypad
import SwiftUI

/// The worksheet's toolbar: Graph, Variables, Undo and a menu. Variables,
/// drawn as a list, sends `showVariables`, which opens the Variables panel.
/// Undo sends `undo`, and its menu, on a long press, holds Undo again and Redo,
/// which sends `redo`. With nothing to undo it is dim and VoiceOver says so, but
/// while there is a step to redo its menu still opens. The menu at the end is the
/// system's own. It holds Redo, as nothing says that Undo has a menu, then what is
/// wanted least, Clear worksheet, which sends `clear`, Help, which sends
/// `showHelp` and opens Help, and Licences, which sends `showLicences` and opens
/// that screen, and before them what the system finds no room for in the bar:
/// Variables first, then Graph, and Undo last. Graph shows and hides the graph,
/// is drawn and read as on while it shows, and takes a line dropped on it. While
/// a title is typed and the bar is at the side (`isAtTheSide`) it is in the menu,
/// as the system does not make room for its own keyboard.
struct WorksheetToolbar: ToolbarContent {
    let canUndo: Bool
    let canRedo: Bool
    let undo: () -> Void
    let redo: () -> Void
    let canClear: Bool
    let clear: () -> Void
    let showHelp: () -> Void
    let showLicences: () -> Void
    let showVariables: () -> Void
    let leavesOutGraph: Bool
    @Binding var showsGraph: Bool
    /// Takes the lines dropped on Graph, and gives whether it plotted one.
    let dropOnGraph: ([LiftedLine]) -> Bool
    /// Whether the bar has Graph in it, as Graph itself says once it is there.
    /// The menu is always in the bar, so what it holds changes no room there.
    @State private var hasGraph = false

    /// The menu's label, which is the system's: no key or tab of the keypad has it.
    static let menu = "More"
    /// The Variables button's label, which VoiceOver reads.
    static let variables = "Variables"
    /// The Variables button's icon: a list beside its marks, as the panel
    /// lists names and their values, rather than a sign of the keypad's.
    static let variablesIcon = "list.bullet.rectangle"
    /// What VoiceOver reads for Undo with nothing to undo and a step to redo.
    static let nothingToUndo = "Undo, nothing to undo"
    private static let graph = "Graph"
    private static let graphIcon = "chart.xyaxis.line"

    var body: some ToolbarContent {
        #if os(iOS)
            if !leavesOutGraph {
                ToolbarItem(placement: .primaryAction) { graph }
            }
            ToolbarItem(placement: .primaryAction) { variables }.visibilityPriority(.low)
            ToolbarItem(placement: .primaryAction) { undoing }.visibilityPriority(.high)
            ToolbarOverflowMenu {
                // The system leaves out of its menu a button whose label is an image
                // alone, as Graph's is.
                if !hasGraph { Toggle(Self.graph, systemImage: Self.graphIcon, isOn: $showsGraph) }
                rest
            }
        #else
            ToolbarItemGroup(placement: .primaryAction) {
                graph
                variables
                undoing
                Menu(Self.menu, systemImage: "ellipsis") { rest }
            }
        #endif
    }

    private var graph: some View {
        Toggle(isOn: $showsGraph) {
            // The system's toolbar takes a drop on an image, and none on
            // the toggle, or on a label with a title.
            Image(systemName: Self.graphIcon)
                .foregroundStyle(showsGraph ? KeypadView.graphite : .white)
                .accessibilityLabel(Text(Self.graph))
                .dropDestination(for: LiftedLine.self) { lines, _ -> Bool in dropOnGraph(lines) }
                .inBar { hasGraph = $0 }
        }
        .tint(showsGraph ? KeypadView.amber : .white)
    }

    private var variables: some View {
        Button(Self.variables, systemImage: Self.variablesIcon, action: showVariables)
    }

    /// In the toolbar's menu this is a menu and no longer undoes at a tap, so
    /// Undo is in it too. A menu that is disabled does not open, so with a step to
    /// redo and none to undo it is only drawn and read as one that is: the system's
    /// bar takes no colour of a label's and no value for VoiceOver, but a tint and a
    /// label.
    private var undoing: some View {
        let isSpent = Self.isSpent(canUndo: canUndo, canRedo: canRedo)
        return Menu("Undo", systemImage: "arrow.uturn.backward") {
            Button("Undo", systemImage: "arrow.uturn.backward", action: undo)
                .disabled(!canUndo)
            // Which the tint of a spent Undo would dim too.
            redoing.tint(.white)
        } primaryAction: {
            if canUndo { undo() }
        }
        .disabled(!canUndo && !canRedo)
        .tint(isSpent ? .white.opacity(0.25) : nil)
        .accessibilityLabel(Text(isSpent ? Self.nothingToUndo : "Undo"))
    }

    /// Whether Undo has nothing to undo but is not disabled, as its menu has Redo.
    static func isSpent(canUndo: Bool, canRedo: Bool) -> Bool { !canUndo && canRedo }

    private var redoing: some View {
        Button("Redo", systemImage: "arrow.uturn.forward", action: redo)
            .disabled(!canRedo)
    }

    /// What the menu always holds.
    @ViewBuilder private var rest: some View {
        Section { redoing }
        Button("Clear worksheet", systemImage: "trash", role: .destructive, action: clear)
            .disabled(!canClear)
        Button(HelpScreen.title, systemImage: "questionmark.circle", action: showHelp)
        Button(LicencesScreen.title, systemImage: "doc.text", action: showLicences)
    }

    /// Whether the system has the bar down one side of a space with these
    /// `insets`, as on a phone folded shut: that side alone is inset. It reads
    /// nothing but them, so it is of no actor, and SwiftUI may ask it as it
    /// measures, off the main one.
    nonisolated static func isAtTheSide(_ insets: EdgeInsets) -> Bool {
        (insets.leading > 0) != (insets.trailing > 0)
    }
}
