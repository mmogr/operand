import Editor
import EngineInterface
import Graph
import Keypad
import SwiftUI
import Worksheet

/// The worksheet: its lines in a list that scrolls, each with its
/// expression on the left and its answer on the right, a line a badge made
/// set in under the line it came from with the operation's name above what
/// it holds, above the keypad. A tap on a line
/// makes it the one the keypad edits, drawn with its caret and any
/// selection; a double tap, a long press or a drag selects, as Select in
/// the context row does. With a selection the context row shows the operations
/// offered on it as badges, then its path as chips; with none, the matrix
/// edits for a cursor in a matrix and the suggestions for the slot
/// the cursor is in. Each section after a
/// division has a divider, its title edited in place, and a tap on the
/// divider folds the section away or unfolds it. A line that waits shows
/// that it is working once it has waited a while, or that the engine is
/// loading, with Cancel. The toolbar holds
/// Graph, Variables, Help and Undo, where the system puts an app's toolbar;
/// there is no tab bar. Graph shows and hides the graph where `ScreenLayout`
/// puts it; one in the keypad's place goes when a line is touched to be
/// edited. A tap on Plot opens the graph, as does a line dropped on Graph, and a plotted line starts with its
/// curve's mark, which takes the curve away. Beneath the graph is a slider for each name its curves use
/// that is a plain number (`SliderList`). Help lists every operation's example, and a long
/// press on a badge shows its own. A badge that asks what goes in place of
/// a name opens a row above the keypad to fill it in (`ReplacementRow`). Undo, its Redo, and the system's undo
/// gestures go through the window's undo manager, kept to the session's history (`SystemUndo`).
/// Variables opens the Variables panel, and a tap on a name there scrolls
/// the worksheet to the line that defines it. What was opened
/// is drawn before anything is worked out, which starts once it is on
/// screen; a sentence about its file, or about saving, is shown above the
/// lines, and the worksheet is saved at once when the app leaves the
/// screen. Keys, taps, chips, badges and the toolbar go to
/// `Session`, which holds the state and sends every rule to the model; this
/// view only draws it.
public struct WorksheetView: View {
    @State private var session: Session
    /// Whether the Variables panel is open, and the line a tap on a name
    /// there asked to be shown: what the view shows, not the worksheet.
    @State private var showsVariables = false
    @State private var revealed: LineID?
    /// How tall the edited line's row is and the list, which keeps it in view.
    @State private var edited = EditedRow()
    /// Whether Help is open, and the operation whose example a long press
    /// on its badge asked for.
    @State private var showsHelp = false
    @State private var example: HelpEntry?
    /// Whether the graph is open; the session keeps what it shows while it is
    /// closed.
    @State private var showsGraph: Bool
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.scenePhase) private var phase
    @Environment(\.undoManager) private var undoManager
    /// The window's undo manager, kept to the session's history.
    @State private var systemUndo: SystemUndo

    /// A new worksheet with no engine and nowhere to save, for a build or a
    /// test with no Python.
    public init() {
        self.init(.started, engine: AbsentEngine(), clock: ContinuousClock(), saving: UnsavedWorksheet())
    }

    /// The worksheet `opening` holds, drawn as it was read, worked out over
    /// `engine` once it is on screen, with the delay before a line shows that
    /// it is working measured on `clock`, and saved through `saving`.
    public init(_ opening: Opening, engine: any Engine, clock: any Clock<Duration>, saving: any WorksheetSaving) {
        self.init(session: Session(opening, engine: engine, clock: clock, saving: saving))
    }

    init(session: Session, showsGraph: Bool = false) {
        _session = State(initialValue: session)
        _showsGraph = State(initialValue: showsGraph)
        _systemUndo = State(initialValue: SystemUndo(session))
    }

    public var body: some View {
        NavigationStack {
            GeometryReader { space in
                let size = Self.lineSize(width: space.size.width)
                // The system's keyboard makes the space shorter and its inset
                // as much taller, and must not turn the layout, which would
                // take away the field being typed in.
                let layout = ScreenLayout(
                    isRegular: widthClass == .regular, width: space.size.width,
                    height: space.size.height + space.safeAreaInsets.bottom, showsGraph: showsGraph)
                WorksheetPanes(layout: layout, height: space.size.height) {
                    lines(size: size, layout: layout)
                } keypad: {
                    KeypadView(
                        face: session.editor.face, isEnabled: session.carriesOut, context: AnyView(context),
                        letter: Self.letter, function: session.functionToDefine?.text
                    ) {
                        SystemKeyboard.putAway()
                        session.press($0)
                    }
                } graph: {
                    let sliders = session.sliders
                    GraphOverSliders(rows: sliders.count) {
                        GraphView(session.graph)
                            .dropDestination(for: LiftedLine.self) { lines, _ -> Bool in drop(lines) }
                        if !sliders.isEmpty { SliderList(session: session, sliders: sliders) }
                    }
                }
            }
            .task { session.start() }
            .onAppear { systemUndo.use(undoManager) }
            .onChange(of: undoManager.map(ObjectIdentifier.init)) { systemUndo.use(undoManager) }
            .onChange(of: session.history.stepsMade) { systemUndo.follow() }
            .onChange(of: session.replacing == nil) { systemUndo.follow() }
            .onChange(of: phase) { _, phase in
                guard phase != .active else { return }
                session.endSliding()
                session.saveNow()
            }
            .background(KeypadView.graphite)
            .foregroundStyle(.white)
            .toolbar {
                WorksheetToolbar(
                    canUndo: session.canUndo, canRedo: session.canRedo, undo: systemUndo.undo, redo: systemUndo.redo,
                    showHelp: { showsHelp = true }, showVariables: { showsVariables = true },
                    showsGraph: $showsGraph, dropOnGraph: drop)
            }
            .sheet(isPresented: $showsHelp) {
                NavigationStack { HelpScreen() }
            }
            .sheet(item: $example) { entry in
                ScrollView { HelpEntryView(entry: entry, pointSize: 24).padding() }
                    .padding(.top)
                    .foregroundStyle(.white)
                    .presentationDetents([.medium, .large])
                    .presentationBackground(KeypadView.graphite)
            }
            .sheet(isPresented: $showsVariables) {
                NavigationStack {
                    VariablesPanel(sections: session.history.present.variables) { line in
                        showsVariables = false
                        revealed = line
                    }
                    .navigationTitle("Variables")
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    /// The lines in a list that scrolls, and beneath them the row that asks
    /// what goes in place of a name, when a badge has asked it.
    private func lines(size: Double, layout: ScreenLayout) -> some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: size / 2) {
                        if let sentence = session.openingSentence {
                            NoticeRow(sentence: sentence) { session.dismissOpeningSentence() }.padding(.horizontal)
                        }
                        if let sentence = session.savingSentence {
                            NoticeRow(sentence: sentence, dismiss: nil).padding(.horizontal)
                        }
                        ForEach(session.history.present.sections, id: \.id) { section in
                            self.section(section, size: size, layout: layout)
                        }
                    }
                    .padding(.vertical)
                }
                .defaultScrollAnchor(.bottom)
                .onChange(of: revealed) { _, line in
                    guard let line else { return }
                    if let row = RowID(of: line, in: session.history.present) {
                        withAnimation { proxy.scrollTo(row, anchor: .center) }
                    }
                    revealed = nil
                }
                .modifier(ShowsEditedRow(session: session, edited: edited, proxy: proxy))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let asked = session.replacing {
                ReplacementRow(session: session, replacement: asked.replacement, pointSize: size)
                    .simultaneousGesture(TapGesture().onEnded { editing(in: layout) })
            }
        }
    }

    /// A line, or what goes in place of a name, was touched to be edited, so
    /// a graph in the keypad's place gives it back, and the system's keyboard
    /// goes.
    private func editing(in layout: ScreenLayout) {
        SystemKeyboard.putAway()
        if !layout.keepsGraphForEditing { showsGraph = false }
    }

    /// A section: its divider, if it has one, and its lines unless it is
    /// folded away.
    @ViewBuilder
    private func section(_ section: Worksheet::Section, size: Double, layout: ScreenLayout) -> some View {
        let isFolded = session.folding.isFolded(section.id)
        if session.history.present.hasDivider(section.id) {
            DividerRow(
                title: section.title, isFolded: isFolded, lineCount: section.lines.count,
                retitle: { session.retitle(section.id, $0) }, toggle: { session.toggle(section.id) }
            )
            .padding(.horizontal)
        }
        if !isFolded {
            ForEach(section.lines, id: \.id) { line in
                // The margin is in the row that is scrolled to, as a list
                // scrolls sideways to put such a row at its edge.
                row(line, size: size, layout: layout).padding(.horizontal)
                    .id(RowID(section: section.id, line: line.id))
            }
        }
    }

    /// One line: its expression, the edited one with its caret and
    /// selection, and its curve's mark if it is plotted, with why it has no
    /// curve beneath, the part that does not read marked, a line a badge made
    /// set in by one em with the operation's name above its expression, one that
    /// holds a point of the graph the same with "From the graph" above, and
    /// on the right, or beneath where the two do not fit, its answer, a quiet
    /// mark when the answer only says the line again, or, while it waits, what
    /// it shows then and Cancel.
    private func row(_ line: Worksheet::Line, size: Double, layout: ScreenLayout) -> some View {
        let isEdited = line.id == session.editing
        return VStack(alignment: .leading, spacing: 2) {
            caption(of: line)
            LineAndAnswer(gap: size, spacing: size / 4, wraps: session.shown.form(of: line) == nil) {
                HStack(alignment: .center) {
                    if let plot = line.plot { PlotMark(session: session, line: line, plot: plot) }
                    expression(line, size: size, layout: layout)
                }
                answer(line, size: size)
            }
            if let sentence = session.plotSentence(of: line) {
                Text(sentence).font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(.leading, line.origin == nil && !line.isFromTheGraph ? 0 : size)
        .measured(as: isEdited ? line.id : nil, in: edited)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isEdited ? .isSelected : [])
    }

    /// What made the line, above it: the operation, or the graph.
    @ViewBuilder
    private func caption(of line: Worksheet::Line) -> some View {
        if let name = line.origin.flatMap(OperationCaption.name) {
            OperationCaption(name: name, replacement: line.origin?.replacement)
        } else if line.isFromTheGraph {
            OperationCaption(name: "From the graph", replacement: nil)
        }
    }

    /// The line's expression, which scrolls sideways where it is wider than
    /// its row, and keeps its caret in view as it is typed.
    private func expression(_ line: Worksheet::Line, size: Double, layout: ScreenLayout) -> some View {
        let isEdited = line.id == session.editing
        let cursor = isEdited && session.replacing == nil && layout.showsKeypad ? session.editor.cursor : nil
        return SidewaysScroll { isWide in
            ExpressionView(
                isEdited ? session.lineEditor.tree : line.expression, cursor: cursor,
                selection: isEdited ? session.lineEditor.selection : nil, mark: line.state.unreadablePart,
                rounded: line.rounded, pointSize: size, lifted: session.lifted(line.id), scrollsSideways: isWide,
                onDoubleTap: {
                    editing(in: layout)
                    session.doubleTap(line.id, at: $0)
                },
                onDrag: {
                    editing(in: layout)
                    session.drag(line.id, from: $0, to: $1)
                },
                onTap: {
                    editing(in: layout)
                    session.tap(line.id, at: $0)
                }
            )
        }
    }

    /// What is at the line's right.
    @ViewBuilder
    private func answer(_ line: Worksheet::Line, size: Double) -> some View {
        if let progress = session.progress(of: line) {
            WaitingView(progress: progress) { session.cancel(line.id) }
        } else if line.answerRepeatsTheLine {
            Image(systemName: "checkmark")
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("Worked out, the same as the line"))
        } else {
            let wholeNumber = session.history.present.wholeNumberName(for: line)
            AnswerView(
                form: session.shown.form(of: line, wholeNumber: wholeNumber), sentence: line.state.sentence,
                remark: line.state.remark, wholeNumber: wholeNumber, pointSize: size
            ) { session.turn(line) }
        }
    }

    /// A line dropped on the graph, or on its button, which opens the graph.
    private func drop(_ lines: [LiftedLine]) -> Bool {
        guard session.drop(lines) else { return false }
        showsGraph = true
        return true
    }

    /// The context row. A tap on Plot opens the graph, which has the curve.
    private var context: some View {
        ContextRow(session: session) {
            session.plot()
            showsGraph = true
        } showExample: {
            example = $0
        }
    }

    /// The label of a key that types a letter or a constant, as the
    /// worksheet draws a name or a constant, or `nil` to draw it as text
    /// when the maths font cannot be loaded.
    static let letter: ((String, KeyLetter) -> Text)? = MathFont.stixTwo.map { font in
        { $1 == .name ? font.italic($0, size: 24) : font.upright($0, size: 24) }
    }

    /// The line's font size in points for `width` points across: a
    /// fourteenth of the width, so a line of some twenty characters fits,
    /// and from 22 points, a little above the body text, to 44, the size of
    /// a large title twice over, so a wide screen does not make it huge.
    static func lineSize(width: Double) -> Double {
        min(max(width / 14, 22), 44)
    }
}

#Preview {
    WorksheetView()
}
