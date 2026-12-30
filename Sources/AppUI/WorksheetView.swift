import Editor
import EngineInterface
import Graph
import Keypad
import SwiftUI
import Worksheet

/// The worksheet: its lines in a list that scrolls, each with its expression on
/// the left and its answer on the right, a line a badge made set in under the
/// line it came from with the operation's name above what it holds, above the
/// keypad. A tap on a line makes it the one the keypad edits, drawn in a card
/// with its caret and any selection; a double tap, a long press or a drag
/// selects, and the button at its end (`LineToolsButton`) selects all of it.
/// With a selection a bubble beside the line (`BesideLine`) shows the
/// operations offered on it, then its path; with none, the suggestions for the
/// slot the cursor is in, and the edits for a cursor in a matrix once the
/// button asks for them. Each section after a division has a divider, its title
/// edited in place, and a tap on the divider folds the section away or unfolds
/// it. A line that waits shows a mark that cancels it once it has waited a while
/// (`WaitingView`). The toolbar (`WorksheetBar`)
/// holds Graph, Variables, Undo and a menu with Clear worksheet, Help and
/// Licences, where the system puts an app's toolbar, and the system's tab bar holds the
/// keypad's tabs (`KeypadTabBar`). Graph shows and hides the graph where
/// `ScreenLayout` puts it; one in the keypad's place goes when a line is
/// touched to be edited or a tab is chosen. A tap on Plot opens the graph, as
/// does a line dropped on Graph, and a plotted line starts with its curve's
/// mark, which takes the curve away. Beneath the graph is a slider for each
/// name its curves use that is a plain number (`SliderList`). Help lists every
/// operation's example, and a long press on an operation shows its own. One
/// that asks what goes in place of a name opens a row above the keypad to fill
/// it in (`ReplacementRow`). Undo, its Redo, and the system's undo gestures go
/// through the window's undo manager, kept to the session's history
/// (`SystemUndo`). Variables opens the Variables panel, and a tap on a name
/// there scrolls the worksheet to the line that defines it. What was opened is
/// drawn before anything is worked out, which starts once it is on screen; a
/// sentence about its file, or about saving, is shown above the lines, and the
/// worksheet is saved at once when the app leaves the screen. Clear worksheet
/// asks first, saying how many lines go. Keys, taps, tools and the toolbar go
/// to `Session`, which holds the state and sends every rule to the model; this
/// view only draws it.
public struct WorksheetView: View {
    private let session: Session
    /// The line that is to be shown, as after a tap on a name in the Variables
    /// panel: what the view shows, not the worksheet.
    @State private var revealed: LineID?
    /// How tall the edited line's row is and the list, which keeps it in view.
    @State private var edited = EditedRow()
    /// How large the space is with no system keyboard over it. It is what it was
    /// before a title was typed: as that keyboard comes the system takes the tabs
    /// away from under the space, where they are across the foot of the screen.
    @State private var full = CGSize.zero
    /// The operation whose example a long press on its badge asked for.
    @State private var example: HelpEntry?
    /// Whether the graph is open; the session keeps what it shows while it is
    /// closed.
    @State private var showsGraph: Bool
    /// How far the reader's text size scales the maths.
    @TextScale private var textScale
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var isStill
    @Environment(\.undoManager) private var undoManager
    /// The window's undo manager, kept to the session's history.
    @State private var systemUndo: SystemUndo

    /// The worksheet `session` holds, which whoever shows the view makes once
    /// and keeps, with the graph open from the start if `showsGraph`. It
    /// reads nothing of the session, so what changes there runs this view's
    /// body and not the one around it.
    public init(session: Session, showsGraph: Bool = false) {
        self.session = session
        _showsGraph = State(initialValue: showsGraph)
        _systemUndo = State(initialValue: SystemUndo(session))
    }

    public var body: some View {
        WorksheetBar(
            session: session, edited: edited, systemUndo: systemUndo,
            showsGraph: Binding(get: { showsGraph }, set: showGraph),
            dropOnGraph: drop, reveal: reveal, choose: choose
        ) {
            GeometryReader { space in
                let size = Self.lineSize(width: space.size.width)
                let isTitleTyped = edited.isTitleTyped(in: session.history.present)
                // Read whether or not a title is typed: a state's change runs this
                // again, with its new value, only once it has been read.
                let untyped = full.height
                let height = ScreenLayout.height(
                    shown: space.size.height, inset: space.safeAreaInsets.bottom,
                    full: isTitleTyped ? untyped : nil)
                let layout = ScreenLayout(
                    isRegular: widthClass == .regular, width: space.size.width, height: height,
                    showsGraph: showsGraph)
                let fold = Fold.across(space)
                WorksheetPanes(
                    layout: layout, size: space.size, fold: fold,
                    covered: isTitleTyped ? max(0, untyped - space.size.height) : 0,
                    needed: layout.showsKeypad ? 0 : edited.all.needed
                ) {
                    lines(size: size, layout: layout)
                } keypad: {
                    KeypadView(
                        face: session.editor.face, isEnabled: session.carriesOut,
                        drawing: .worksheet, function: session.functionToDefine?.text,
                        fold: layout == .linesOverKeypad ? fold : nil,
                        emptyLine: {
                            SystemKeyboard.putAway()
                            session.emptyLine()
                        },
                        send: {
                            SystemKeyboard.putAway()
                            session.press($0)
                        })
                } graph: {
                    GraphPane(session: session, drop: drop) { revealed = $0 }
                }
                .coordinateSpace(.named(BesideLine.Space.worksheet))
                .environment(\.folds, Fold.frames(in: space))
                .background {
                    Color.clear.onGeometryChange(for: CGSize.self) {
                        $0.size
                    } action: { size in
                        if !edited.isTitleTyped(in: session.history.present) || size.width != full.width { full = size }
                    }
                    .ignoresSafeArea(.keyboard)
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
        .sheet(item: $example) { HelpEntrySheet(entry: $0) }
    }

    /// Scrolls the lines to `line`.
    private func reveal(_ line: LineID) { revealed = line }

    /// Shows `tab` on the keypad, which comes back when the graph has its
    /// place, as it has in compact width.
    private func choose(_ tab: KeypadTab) {
        SystemKeyboard.putAway()
        session.choose(tab)
        if widthClass != .regular { showsGraph = false }
    }

    /// Shows the graph or puts it away, as Graph, Plot and a dropped line do. A
    /// title being typed is ended first, as by a tap on a tab: it is kept as it
    /// was typed, and neither the graph nor the keypad that comes back for it is
    /// under the system's keyboard.
    private func showGraph(_ shows: Bool) {
        SystemKeyboard.putAway()
        showsGraph = shows
    }

    /// The lines in a list that scrolls, beneath them the row that asks what goes
    /// in place of a name, when a badge has asked it, and above them what is said
    /// of a save that failed, which does not scroll.
    private func lines(size: Double, layout: ScreenLayout) -> some View {
        VStack(spacing: 0) {
            SavingNotice(session: session, pointSize: size)
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            if let sentence = session.openingSentence {
                                NoticeRow(sentence: sentence) { session.dismissOpeningSentence() }
                                    .padding(.horizontal).padding(.vertical, size / 4)
                                    .modifier(GivesWay(edited: edited, isAbove: true))
                            }
                            ForEach(session.history.present.sections, id: \.id) { section in
                                self.section(section, size: size, layout: layout)
                            }
                        }
                        .padding(.vertical)
                        .modifier(ContentHeight(session: session, room: edited.all))
                        .modifier(KeepsPlaces(session: session, edited: edited))
                    }
                    .onChange(of: revealed) { _, line in
                        guard let line else { return }
                        if let row = RowID(of: line, in: session.history.present) {
                            withAnimation(isStill ? nil : .default) { proxy.scrollTo(row, anchor: .center) }
                        }
                        revealed = nil
                    }
                    .modifier(ShowsEditedRow(session: session, edited: edited, proxy: proxy))
                    .modifier(KeepsItsLines(edited: edited, worksheet: session.history.present))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .besides(in: edited.all)
                .overlay(alignment: .top) { LoadingNotice(session: session) }
                .dropDestination(for: LiftedPoint.self) { points, _ -> Bool in
                    revealed = session.drop(points)
                    return revealed != nil
                }
                if let asked = session.replacing {
                    ReplacementRow(session: session, replacement: asked.replacement, pointSize: size)
                        .simultaneousGesture(TapGesture().onEnded { editing(in: layout) })
                        .modifier(BesideLine(tools: tools(in: layout)))
                        // The lines give way to what it says of what is typed there.
                        .layoutPriority(1)
                }
            }
            .coordinateSpace(.named(BesideLine.Space.lines))
        }
        .coordinateSpace(.named(LinesRoom.space))
        .modifier(SaysAnswers(session: session))
    }

    /// The tools for what the keypad edits, which are not shown with no keypad. A
    /// tap on Plot opens the graph, which has the curve.
    private func tools(in layout: ScreenLayout) -> [LineTool] {
        guard showsKeypad(in: layout) else { return [] }
        return session.tools {
            session.plot()
            showGraph(true)
        } showExample: {
            example = $0
        }
    }

    private func showsKeypad(in layout: ScreenLayout) -> Bool {
        layout.showsKeypad && !edited.isTitleTyped(in: session.history.present)
    }

    /// A line, or what goes in place of a name, was touched to be edited, so
    /// a graph in the keypad's place gives it back, the system's keyboard goes,
    /// and the edited line is shown as the keypad comes back.
    private func editing(in layout: ScreenLayout) {
        SystemKeyboard.putAway()
        edited.isToBeShown()
        if !layout.keepsGraphForEditing { showsGraph = false }
    }

    /// A section: its divider, if it has one, and its lines unless it is
    /// folded away.
    @ViewBuilder
    private func section(_ section: Worksheet::Section, size: Double, layout: ScreenLayout) -> some View {
        let isFolded = session.folding.isFolded(section.id)
        let above = session.history.present.linesAbove(session.editing, in: section)
        if session.history.present.hasDivider(section.id) {
            DividerRow(
                title: section.title, isFolded: isFolded, lineCount: section.lines.count,
                retitle: { session.retitle(section.id, $0) }, toggle: { session.toggle(section.id) },
                typing: { edited.title(of: section.id, isTyped: $0) }
            )
            .padding(.horizontal).padding(.vertical, size / 4)
            .modifier(GivesWay(edited: edited, isAbove: above != nil))
        }
        if !isFolded {
            let ruled = LineGround.ruled(section.lines.map(\.id), editing: session.editing)
            ForEach(section.lines, id: \.id) { line in
                // The margin is in the row that is scrolled to, as a list
                // scrolls sideways to put such a row at its edge.
                row(line, isRuled: ruled.contains(line.id), size: size, layout: layout)
                    .modifier(
                        GivesWay(
                            edited: edited,
                            isAbove: line.id == session.editing ? nil : above?.contains(line.id) == true)
                    )
                    .modifier(Placed(row: RowID(section: section.id, line: line.id)))
                    // The bubble beside the edited line is over what is not a line.
                    .zIndex(line.id == session.editing ? 1 : 0)
            }
        }
    }

    /// One line: its expression, the edited one with its caret and selection,
    /// and its curve's mark if it is plotted, with why it has no curve beneath,
    /// the part that does not read marked, a line a badge made set in by one em
    /// with the operation's name above its expression, one that holds a point
    /// of the graph the same with "From the graph" above, and on the right, or
    /// beneath where the two do not fit, its answer, a quiet mark when the
    /// answer only says the line again, or, while it waits, the mark that
    /// cancels it. While a slider moves, the line it is of has its number over
    /// what it was, which keeps its room, and the lines that use the name are
    /// as they were, with their answers dimmed (`HeldAnswers`). The edited one
    /// is in a card with its answer in amber and the button for its tools at
    /// its end, and a rule is above the others where it `isRuled`
    /// (`LineGround`).
    private func row(
        _ line: Worksheet::Line, isRuled: Bool, size: Double, layout: ScreenLayout
    ) -> some View {
        let isEdited = line.id == session.editing
        let held = session.held.shown(line)
        let isMoving = held?.isMoving == true
        let isTheKeypads = isEdited && session.replacing == nil
        let button = LineToolsButton.width(pointSize: size * textScale)
        return VStack(alignment: .leading, spacing: 2) {
            LineCaption(line: line)
            LineAndAnswer(
                gap: size, spacing: TouchReach.between(pointSize: size),
                wraps: session.shown.form(of: held?.line ?? line) == nil ? LineAndAnswer.sentence * textScale : nil,
                end: button + LineToolsButton.gap, isEdited: isEdited
            ) {
                HStack(alignment: .center) {
                    if let plot = line.plot { PlotMark(session: session, line: line, plot: plot) }
                    LineExpression(
                        session: session, line: line, was: isMoving ? held?.line : nil, showsCaret: layout.showsKeypad,
                        pointSize: size
                    ) { editing(in: layout) }
                    .opacity(isMoving ? 0 : 1)
                    .accessibilityHidden(isMoving)
                }
                LineAnswer(session: session, line: line, held: held, pointSize: size)
                if isMoving { MovingNumber(session: session, line: line, pointSize: size).isOverLine() }
            }
            .overlay(alignment: .trailing) {
                if isEdited {
                    LineToolsButton(
                        isOffered: isTheKeypads && session.editor.offersTools && showsKeypad(in: layout), width: button,
                        action: session.openTools)
                }
            }
            if let sentence = held.map(\.plotSentence) ?? session.plotSentence(of: line) {
                Text(sentence).font(.callout).foregroundStyle(Quiet.words)
            }
        }
        .padding(.leading, line.origin == nil && !line.isFromTheGraph ? 0 : size)
        .modifier(LineGround(isEdited: isEdited, isRuled: isRuled, pointSize: size))
        .measured(as: isEdited ? line.id : nil, in: edited)
        .modifier(BesideLine(tools: isTheKeypads ? tools(in: layout) : [], edited: isEdited ? edited : nil))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isEdited ? .isSelected : [])
    }

    /// A line dropped on the graph, or on its button, which opens the graph.
    private func drop(_ lines: [LiftedLine]) -> Bool {
        guard session.drop(lines) else { return false }
        showGraph(true)
        return true
    }

    /// The line's font size in points for `width` points across, at the
    /// system's usual text size: a fourteenth of the width, so a line of some
    /// twenty characters fits, from 22 points, a little above the body text, to
    /// what the 382 points of a closed iPhone Duo give, about 27. More width
    /// then shows more of a line, and no larger maths.
    static func lineSize(width: Double) -> Double {
        min(max(width / 14, 22), 382 / 14)
    }
}

#Preview {
    WorksheetView(
        session: Session(.started, engine: AbsentEngine(), clock: ContinuousClock(), saving: UnsavedWorksheet()))
}
