import EngineInterface
import ExpressionCore
import Graph
import Keypad
import Observation
import Operations
import Worksheet

/// The worksheet the app has open: its history, which undo and redo go
/// through, the line the keypad edits, with its cursor and selection, and
/// which form each answer is shown in. Every rule is the model's: a key goes
/// to the editor's `Line`, each edit to the worksheet as a change through
/// `History`, `EXE` to `Worksheet.execution(on:)`, a badge to
/// `Worksheet.operating(_:on:in:)`, and a tap on an answer to
/// `ShownForms`. The views draw it and send it what was touched.
///
/// Every change and every answer is followed through `Recalculation`, as it
/// asks, over the engine the session is given; the follows reach it in the
/// order they were made. An answer is taken into the history as it is then.
/// A line that waits shows its `LineProgress`, measured on the clock the session
/// is given, and can be cancelled (`SessionProgress.swift`).
/// The worksheet, after each, is given to be saved (`SessionSaving.swift`).
@MainActor @Observable
public final class Session {
    public internal(set) var history: History
    /// The line the keypad edits, as the editor holds it.
    public internal(set) var editor = Line()
    /// The worksheet line the editor's line is.
    public internal(set) var editing: LineID
    public internal(set) var shown = ShownForms()
    /// What is asked for to go in place of a name, while a badge asks for it
    /// (`SessionReplacement.swift`): `editor` then holds that, not the line.
    public internal(set) var replacing: Replacing?
    /// The letters a system is to be solved for, while they are chosen
    /// (`SessionLetters.swift`).
    public internal(set) var choosing: LetterChoice?
    /// The line that solved a system last, which is shown with its answer (`ShowsSolvedLine`).
    var solved: LineID?
    /// Which sections are folded away.
    public internal(set) var folding = Folding()
    /// The section whose title is being edited, and the gesture its edits
    /// share, so a run of edits to one title is one step to undo.
    @ObservationIgnored var retitling: (section: SectionID, gesture: Gesture)?
    @ObservationIgnored var gestures = 0
    /// The drag of a slider under way (`SessionSliders.swift`).
    @ObservationIgnored var sliding: Sliding? {
        didSet { if (sliding != nil) != isSliding { isSliding.toggle() } }
    }
    /// Whether one is under way, for the views to go by: it is told of twice a drag,
    /// and `sliding` changes with each value.
    private(set) var isSliding = false
    /// What the lines go on showing while a slider moves.
    public internal(set) var held = HeldAnswers()
    /// The curves of the plotted lines, sampled through the queue the lines
    /// are worked out through (`SessionPlotting.swift`).
    @ObservationIgnored let graph: GraphModel
    @ObservationIgnored let recalculation: Recalculation
    /// The latest follow, which the next waits for.
    @ObservationIgnored private var lastFollow: Task<Void, Never>?
    /// What the session has started and not finished, by ticket.
    @ObservationIgnored private var working: [Int: Task<Void, Never>] = [:]
    /// The request each line's answer made for its other forms
    /// (`SessionForms.swift`), while they are on their way, or once there were
    /// none to take in, so that answer does not ask again. Forgotten once they are
    /// taken in or asking ends in a way that lets it ask again.
    @ObservationIgnored var formsAsked: [LineID: FormsRequest] = [:]
    @ObservationIgnored private var tickets = 0
    /// What an answer is taken in by, and what a line shows until it comes or once
    /// its slider rests, a slider's range that moves its value and what the graph
    /// says of a line, as each can make a row another height: so the view can keep
    /// the lines in place.
    @ObservationIgnored var takingIn: (_ change: () -> Void) -> Void = { $0() }
    /// What is said of saving is taken in by this, as it comes above the list of
    /// lines or goes and makes the list another height: so the view can keep the
    /// lines where they are on screen.
    @ObservationIgnored var takingInSaving: (_ change: () -> Void) -> Void = { $0() }
    /// The lines that have waited `LineProgress.delay` for what they wait for.
    public internal(set) var overdue = Overdue()
    /// The engine's state, as it last said.
    public internal(set) var engineState = EngineState.loading
    /// Whether the engine has taken `LineProgress.longLoad` to load, and the
    /// sleep that measures it.
    var loadIsLong = false
    @ObservationIgnored var loadDelay: Task<Void, Never>?
    /// What each waiting line's delay is measured for, and the sleep that
    /// measures it.
    @ObservationIgnored var delays: [LineID: (request: EngineRequest, sleep: Task<Void, Never>)] = [:]
    @ObservationIgnored let clock: any Clock<Duration>
    /// Where the caret was before each step the history keeps and after it, by the
    /// depth the step came to, and whether one is being made (`SessionCaret.swift`).
    @ObservationIgnored var carets: [Int: (before: Caret, after: Caret)] = [:]
    @ObservationIgnored var isStepping = false

    @ObservationIgnored let saving: any WorksheetSaving
    /// The latest change put to `saving`, which the next waits for.
    @ObservationIgnored var lastSave: Task<Void, Never>?
    /// What is said about the file the worksheet was opened from, until it
    /// is dismissed.
    public internal(set) var openingSentence: String?
    /// What is said about saving, while the latest save has failed.
    public internal(set) var savingSentence: String?
    /// What the graph says of each plotted line, by the line's id, as it was last
    /// taken in (`followPlots()`).
    var plotsSaid: [Int: String] = [:]

    /// The worksheet `opening` holds, drawn as it was read, with its stored
    /// answers; nothing is worked out until `start()`. It is worked out over
    /// `engine`, with the delay before a line shows that it waits
    /// measured on `clock`, and each change, and each answer, is given to
    /// `saving`. The keypad edits its last line, with the caret at its end;
    /// a worksheet with no line is given an empty one, as no step.
    public init(_ opening: Opening, engine: any Engine, clock: any Clock<Duration>, saving: any WorksheetSaving) {
        let queue = EngineQueue(engine)
        recalculation = Recalculation(queue)
        graph = GraphModel(queue, clock: clock)
        self.clock = clock
        self.saving = saving
        var worksheet = opening.worksheet
        if worksheet.sections.allSatisfy(\.lines.isEmpty), let last = worksheet.sections.last,
            let started = try? worksheet.applying(.insertLine(.empty, origin: nil, section: last.id, index: 0))
        {
            worksheet = started
        }
        history = History(worksheet)
        let last = worksheet.sections.flatMap(\.lines).last
        editing = last?.id ?? LineID(0)
        editor = Line(editing: last?.expression ?? .empty, names: last?.names ?? [:])
        openingSentence = opening.sentence
        watch(engine)
        watch(saving)
        followPlots()
    }

    /// Starts working out what the worksheet waits for, once it is on
    /// screen: what it was opened with is drawn before the engine is asked
    /// anything.
    public func start() {
        follow()
        if engineState == .loading { measureLoad() }
    }

    /// The lines of the worksheet, in order, through every section.
    public var lines: [Worksheet::Line] {
        history.present.sections.flatMap(\.lines)
    }

    /// The operations the bubble beside the line shows: those it offers on the
    /// selected level (`Line.offers(for:)`), none with nothing selected or
    /// while something is asked for.
    public var offers: [Offer] {
        guard !isAsking, let selection = editor.selection, let line = history.present.line(editing),
            let level = editor.path.first(where: { $0.selection == selection })
        else { return [] }
        return line.offers(for: level)
    }

    public var canUndo: Bool { isAsking || history.canUndo }
    public var canRedo: Bool { !isAsking && history.canRedo }

    /// Presses the key with `action`: `EXE` moves on (`execute()`), the
    /// divider key divides the section (`insertDivider()`), backspace on an
    /// empty line removes it (`SessionRemoval.swift`), and any other key changes
    /// the editor's line, and the worksheet with it. The section of the line the
    /// keypad then edits is unfolded.
    public func press(_ action: KeyAction) {
        guard choosing == nil && action != .edit(.insertSystem) || carriesOut(action) else { return }
        step {
            switch action {
            case .keypad(.execute): execute()
            case .keypad(.insertDivider): insertDivider()
            case .edit(.backspace) where removesLine:
                editor.press(action)
                delete(editing)
            default:
                editor.press(action)
                commit()
            }
        }
        folding.reveal(editing, in: history.present)
    }

    /// Whether a press of the key with `action` does anything. A system is a whole
    /// line, so none goes in place of a name, and while letters are chosen only `EXE` does.
    func carriesOut(_ action: KeyAction) -> Bool {
        if let choosing { return action == .keypad(.execute) && choosing.offer != nil }
        return editor.takes(action) && (replacing == nil || action != .edit(.insertSystem))
    }

    /// Shows `tab` on the keypad.
    public func choose(_ tab: KeypadTab) {
        editor.choose(tab)
    }

    /// A tap on the line `id`, nearest `place`: on the edited line it moves
    /// the caret or selects, and on another it makes that the line the
    /// keypad edits, with the caret there.
    public func tap(_ id: LineID, at place: Cursor) {
        stopAsking()
        if id == editing { return editor.tap(place) }
        guard let line = history.present.line(id) else { return }
        editing = id
        editor = Line(editing: line.expression, at: place, face: editor.face, names: line.names)
    }

    /// `EXE`: the keypad moves to the line after, or on the last line to a
    /// new empty one (`Worksheet.execution(on:)`); while a replacement is
    /// filled in, or letters are chosen, the operation is run with it.
    public func execute() {
        if choosing != nil { return solveForChosen() }
        if replacing != nil { return fillReplacement() }
        switch history.present.execution(on: editing) {
        case .edit(let next): edit(next)
        case .start(let change, let section, let index):
            step {
                apply(change)
                if let started = history.present.line(in: section, at: index) { edit(started.id) }
            }
        case .stay: break
        }
    }

    /// Undoes the latest step, if there is one; while something is asked for
    /// it closes that and leaves the worksheet and its history as they are.
    public func undo() {
        if isAsking { return stopAsking() }
        guard let undone = history.undone() else { return }
        reopen(undone, at: carets[history.depth]?.before)
    }

    /// Redoes the latest step undone, if there is one; nothing while something is
    /// asked for.
    public func redo() {
        guard !isAsking, let redone = history.redone() else { return }
        reopen(redone, at: carets[redone.depth]?.after)
    }

    /// Selects `level` of the selection's path.
    public func select(_ level: SelectionLevel) {
        editor.select(level)
    }

    /// Types `suggestion` at the cursor.
    public func choose(_ suggestion: SlotSuggestion) {
        step {
            editor.choose(suggestion)
            commit()
        }
    }

    /// Makes the matrix edit `edit` at the cursor, if the editor offers it,
    /// and unfolds the edited line's section, as a key does.
    public func apply(_ edit: MatrixEdit) {
        step {
            editor.apply(edit)
            commit()
        }
        folding.reveal(editing, in: history.present)
    }

    /// A tap on `offer`'s badge: a line beneath the edited one, made by the
    /// operation on the selection, once what it puts in place of a name is
    /// filled in, if it asks for that. The edited line stays as it is.
    public func run(_ offer: Offer) {
        if let selection = editor.selection { run(offer, on: selection) }
    }

    /// The same on `selection` of the edited line.
    func run(_ offer: Offer, on selection: Selection) {
        guard !isAsking else { return }
        if let asked = Replacement(offer, on: selection, in: editing) { return ask(for: asked) }
        guard let change = try? history.present.operating(offer, on: selection, in: editing)
        else { return }
        let isOfASystem = selection == system?.selection
        apply(change)
        if isOfASystem { showSolved() }
    }

    /// Returns once everything the session has started has finished.
    func settle() async {
        while let next = working.values.first { await next.value }
    }

    /// Makes the line `id` the one the keypad edits, with the caret at its
    /// end, or at `place`.
    func edit(_ id: LineID, at place: Cursor? = nil) {
        guard let line = history.present.line(id) else { return }
        editing = id
        editor = Line(editing: line.expression, at: place, face: editor.face, names: line.names)
    }

    /// Takes `history` as the present one after an undo or a redo: the keypad edits
    /// the line `caret` was in, with the caret there. Another line than it edited is
    /// unfolded, as for a key.
    private func reopen(_ history: History, at caret: Caret?) {
        leaveSlider()
        held = HeldAnswers()
        self.history = history
        let was = editing
        if let line = history.present.line(caret?.line ?? editing) ?? lines.last {
            editing = line.id
            let place = line.id == caret?.line ? caret?.cursor : nil
            editor = Line(editing: line.expression, at: place, face: editor.face, names: line.names)
        }
        if editing != was { folding.reveal(editing, in: history.present) }
        follow()
    }

    /// Takes the editor's line into the worksheet, if it changed, and the sign
    /// the worksheet settled back into the editor; what is
    /// typed to go in place of a name is no line of it.
    func commit() {
        guard replacing == nil, history.present.line(editing)?.expression != editor.tree else { return }
        apply(.editLine(editing, editor.tree))
        if let line = history.present.line(editing) { editor.take(settled: line.expression) }
    }

    /// Applies `change` as part of `gesture`, if one is given; any other
    /// change ends the edit of a title, and each ends a drag of a slider.
    func apply(_ change: Change, gesture: Gesture? = nil) {
        if gesture == nil { retitling = nil }
        endSliding()
        guard let changed = try? history.applying(change, gesture: gesture) else { return }
        step { history = changed }
        held = HeldAnswers()
        editor.take(names: namesAbove)
        follow()
    }

    /// What the definitions above the edited line give each name.
    var namesAbove: [Name: NameMeaning] { history.present.line(editing)?.names ?? [:] }

    /// Starts what the present worksheet waits for, once the follow before
    /// has, measures each waiting line's delay, and gives it to be saved and
    /// its curves to be drawn. Once nothing waits, the decimals of the numbers that
    /// are as simple as they can be are asked for (`askForDecimals()`). While a
    /// slider moves only what its curves need is started, and no delay is measured.
    func follow() {
        draw()
        let isMoving = sliding?.isMoving == true
        if !isMoving { measure() }
        save()
        let (worksheet, previous, recalculation) = (history.present, lastFollow, recalculation)
        let follow = start {
            await previous?.value
            for asked in await recalculation.follow(worksheet, whileSliding: isMoving) {
                self.start { self.take(asked, await recalculation.answer(to: asked)) }
            }
        }
        lastFollow = follow
        if !isMoving { askForDecimals() }
    }

    /// Takes in the answer to `asked`, if there is one, and follows again.
    private func take(_ asked: Asked, _ answer: Answer?) {
        if let answer { takingIn { history = history.answering(asked.line, asked.request, with: answer) } }
        follow()
    }

    @discardableResult
    func start(_ work: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        tickets += 1
        let ticket = tickets
        let task = Task {
            await work()
            self.working[ticket] = nil
        }
        working[ticket] = task
        return task
    }
}
