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
    public private(set) var shown = ShownForms()
    /// What is asked for to go in place of a name, while a badge asks for it
    /// (`SessionReplacement.swift`): `editor` then holds that, not the line.
    public internal(set) var replacing: Replacing?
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
    @ObservationIgnored private let recalculation: Recalculation
    /// The latest follow, which the next waits for.
    @ObservationIgnored private var lastFollow: Task<Void, Never>?
    /// What the session has started and not finished, by ticket.
    @ObservationIgnored private var working: [Int: Task<Void, Never>] = [:]
    /// The request for other forms each line's answer was tapped for, while
    /// they are on their way, or once the engine's reply held none to take
    /// in, so that answer does not ask again. Forgotten once they are taken
    /// in or asking ends with no reply.
    @ObservationIgnored private var formsAsked: [LineID: FormsRequest] = [:]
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
    /// while a replacement is filled in.
    public var offers: [Offer] {
        guard replacing == nil, let selection = editor.selection, let line = history.present.line(editing),
            let level = editor.path.first(where: { $0.selection == selection })
        else { return [] }
        return line.offers(for: level)
    }

    public var canUndo: Bool { replacing != nil || history.canUndo }
    public var canRedo: Bool { replacing == nil && history.canRedo }

    /// Presses the key with `action`: `EXE` moves on (`execute()`), the
    /// divider key divides the section (`insertDivider()`), the key for a
    /// definition starts one (`functionToDefine`), backspace on an empty line
    /// removes it (`SessionRemoval.swift`), and any other
    /// key changes the editor's line, and the worksheet with it. The
    /// section of the line the keypad then edits is unfolded.
    public func press(_ action: KeyAction) {
        switch action {
        case .keypad(.execute): execute()
        case .keypad(.insertDivider): insertDivider()
        case .keypad(.defineFunction):
            guard let name = functionToDefine else { return }
            editor.press(action)
            editor.define(name)
            commit()
        case .edit(.backspace) where removesLine:
            editor.press(action)
            delete(editing)
        default:
            editor.press(action)
            commit()
        }
        folding.reveal(editing, in: history.present)
    }

    /// Shows `tab` on the keypad.
    public func choose(_ tab: KeypadTab) {
        editor.choose(tab)
    }

    /// A tap on the line `id`, nearest `place`: on the edited line it moves
    /// the caret or selects, and on another it makes that the line the
    /// keypad edits, with the caret there.
    public func tap(_ id: LineID, at place: Cursor) {
        cancelReplacement()
        if id == editing { return editor.tap(place) }
        guard let line = history.present.line(id) else { return }
        editing = id
        editor = Line(editing: line.expression, at: place, face: editor.face, names: line.names)
    }

    /// `EXE`: the keypad moves to the line after, or on the last line to a
    /// new empty one (`Worksheet.execution(on:)`); while a replacement is
    /// filled in, the operation is run with it.
    public func execute() {
        if replacing != nil { return fillReplacement() }
        switch history.present.execution(on: editing) {
        case .edit(let next): edit(next)
        case .start(let change, let section, let index):
            apply(change)
            if let started = history.present.line(in: section, at: index) { edit(started.id) }
        case .stay: break
        }
    }

    /// Undoes the latest step, if there is one; while a replacement is filled
    /// in it closes that and leaves the worksheet and its history as they are.
    public func undo() {
        if replacing != nil { return cancelReplacement() }
        guard let undone = history.undone() else { return }
        reopen(undone)
    }

    /// Redoes the latest step undone, if there is one; nothing while a
    /// replacement is filled in.
    public func redo() {
        guard replacing == nil, let redone = history.redone() else { return }
        reopen(redone)
    }

    /// Selects `level` of the selection's path.
    public func select(_ level: SelectionLevel) {
        editor.select(level)
    }

    /// Types `suggestion` at the cursor.
    public func choose(_ suggestion: SlotSuggestion) {
        editor.choose(suggestion)
        commit()
    }

    /// Makes the matrix edit `edit` at the cursor, if the editor offers it,
    /// and unfolds the edited line's section, as a key does.
    public func apply(_ edit: MatrixEdit) {
        editor.apply(edit)
        commit()
        folding.reveal(editing, in: history.present)
    }

    /// A tap on `offer`'s badge: a line beneath the edited one, made by the
    /// operation on the selection, once what it puts in place of a name is
    /// filled in, if it asks for that. The edited line stays as it is.
    public func run(_ offer: Offer) {
        guard replacing == nil, let selection = editor.selection else { return }
        if let asked = Replacement(offer, on: selection, in: editing) { return ask(for: asked) }
        guard let change = try? history.present.operating(offer, on: selection, in: editing)
        else { return }
        apply(change)
    }

    /// A tap on the answer of `line`, which turns it to its next form. An
    /// exact result the engine gave alone asks it for the result's other
    /// forms first (`LineState.formsToAsk`), once, and turns to the second
    /// when they come, and they are given to be saved. A second tap while
    /// they are on their way does nothing. Asking that ends with no reply,
    /// as when the line changes or another line asks for a result first,
    /// leaves the answer as it was, and the next tap asks again, as does one
    /// after an undo gives the answer back without them. A reply with no
    /// other form, or one set aside while the answer stands
    /// (`FormsRequest`), leaves it as it was, and no later tap on it asks.
    public func turn(_ line: Worksheet::Line) {
        guard let forms = line.state.formsToAsk, case .answered(_, let request) = line.state else {
            shown.turn(line)
            return
        }
        guard formsAsked[line.id] != forms else { return }
        formsAsked[line.id] = forms
        let recalculation = recalculation
        start {
            let found = await recalculation.forms(forms, for: line.id)
            let before = self.history.present.line(line.id)?.state
            if let found { self.history = self.history.takingForms(line.id, of: request, found) }
            let after = self.history.present.line(line.id)
            if found == nil || after?.state.formsToAsk != forms, self.formsAsked[line.id] == forms {
                self.formsAsked[line.id] = nil
            }
            guard let after, after.state != before else { return }
            self.shown.turnToSecond(after)
            self.save()
        }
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

    /// Takes `history` as the present one after an undo or a redo: the
    /// keypad edits the same line as it is there, with the caret where it
    /// was if it is a place there, or the last line if it is not there.
    private func reopen(_ history: History) {
        leaveSlider()
        held = HeldAnswers()
        self.history = history
        let id = history.present.line(editing) == nil ? lines.last?.id : editing
        if let id, let line = history.present.line(id) {
            editing = id
            editor = Line(editing: line.expression, at: editor.cursor, face: editor.face, names: line.names)
        }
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
        history = changed
        held = HeldAnswers()
        editor.take(names: namesAbove)
        follow()
    }

    /// What the definitions above the edited line give each name.
    var namesAbove: [Name: NameMeaning] { history.present.line(editing)?.names ?? [:] }

    /// Starts what the present worksheet waits for, once the follow before
    /// has, measures each waiting line's delay, and gives it to be saved and
    /// its curves to be drawn. While a slider moves only what its curves need
    /// is started, and no delay is measured.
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
