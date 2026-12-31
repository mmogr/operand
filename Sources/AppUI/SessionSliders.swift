import Worksheet

/// Moving a slider on the session: each value is a change to the definition
/// the slider is of, and one drag is one step to undo.
///
/// Every value redraws the curves, but for one of an answer of the
/// engine's, as a derivative's, which stays as it was until the line is
/// worked out. While the values keep coming no line asks
/// the engine anything, as that would go ahead of the curves
/// (`Recalculation`), and a line that uses the name goes on showing the
/// answer it had, dimmed (`HeldAnswers`). Once none has come for `rest`, or
/// the drag ends, the lines are worked out for the value there is. A drag that
/// is never ended, as when the app leaves the screen, is so left with every
/// line worked out, and each value is given to be saved as it comes.
extension Session {
    /// How long a slider is still before the lines are worked out.
    static let rest: Duration = .milliseconds(250)

    /// The sliders beneath the graph (`Worksheet.sliders`).
    public var sliders: [Slider] { history.present.sliders }

    /// A drag of the slider `id` begins: every value it gives is one step
    /// with the first. What is being filled in on the line the slider changes
    /// is left.
    public func startSliding(_ id: LineID) {
        endSliding()
        if id == editing { cancelReplacement() }
        gestures += 1
        sliding = Sliding(line: id, gesture: Gesture(gestures))
    }

    /// The slider being dragged gives `value`. It does nothing once another
    /// change, or an undo, has ended the drag, and nothing where that is the
    /// value there is, as for a finger that is hardly moved.
    public func slide(to value: PlainNumber) {
        guard let sliding,
            let changed = try? history.applying(.slide(sliding.line, value), gesture: sliding.gesture),
            changed.present.line(sliding.line)?.expression != history.present.line(sliding.line)?.expression
        else { return }
        if !sliding.isMoving { hold(moving: sliding.line) }
        self.sliding?.isMoving = true
        take(changed, from: sliding.line)
        restarts(sliding.gesture)
    }

    /// The finger on the slider `id` is at `value`. A drag that an undo or
    /// another change has ended goes on as a step of its own.
    public func drag(_ id: LineID, to value: PlainNumber) {
        if sliding?.line != id { startSliding(id) }
        slide(to: value)
    }

    /// The slider `id` is given `value` at once, as VoiceOver gives it: a
    /// step of its own.
    public func set(_ id: LineID, to value: PlainNumber) {
        startSliding(id)
        slide(to: value)
        endSliding()
    }

    /// Whether the slider `id` can be taken hold of: not while another is
    /// being dragged, so two fingers do not make a step of each value.
    func canSlide(_ id: LineID) -> Bool { sliding == nil || sliding?.line == id }

    /// The drag ends.
    public func endSliding() {
        guard sliding != nil else { return }
        leaveSlider()
        follow()
    }

    /// Forgets the drag, if there is one, and its wait to rest: whoever calls
    /// it follows the worksheet.
    func leaveSlider() {
        sliding?.resting?.cancel()
        sliding = nil
        rest()
    }

    /// Has the slider's line show its answer again, which can make its row another
    /// height, as where the slider rests at 6.9 after 7.
    private func rest() {
        guard held.moving != nil else { return }
        takingIn { held.rest() }
    }

    /// Has the lines go on showing what they show, before the slider of the
    /// line `id` moves, or another changes its line at once.
    private func hold(moving id: LineID?) {
        held.begin(moving: id, in: history.present, plotSentence: plotSentence)
    }

    /// Changes the range of the slider `id`, as a step of its own. A range that
    /// does not reach the slider's value moves it to the nearer end, and the
    /// slider's line shows the answer of that at once, which can make its row
    /// another height, so the change is taken in as an answer is (`takingIn`).
    public func setRange(_ range: SliderRange, of id: LineID) {
        endSliding()
        if id == editing { cancelReplacement() }
        guard let changed = try? history.applying(.setRange(id, range)) else { return }
        hold(moving: nil)
        takingIn { take(changed, from: id) }
    }

    /// Takes `changed` as the history, in which the slider of the line `id`
    /// has moved. If the keypad edits that line it goes on from what the
    /// slider typed, with the caret at its end; a drag's step is kept with the caret
    /// of its last value.
    private func take(_ changed: History, from id: LineID) {
        let joins = changed.stepsMade == history.stepsMade && changed.depth == history.depth
        step {
            history = changed
            held.follow(changed.present)
            if id == editing, let line = history.present.line(id) {
                editor = Line(editing: line.expression, face: editor.face, names: line.names)
            }
        }
        if joins { carets[history.depth]?.after = caret }
        follow()
    }

    /// Works out the lines once no value of the drag with `gesture` has come
    /// for `rest`.
    private func restarts(_ gesture: Gesture) {
        sliding?.resting?.cancel()
        let clock = clock
        sliding?.resting = Task { [weak self] in
            do {
                try await clock.sleep(for: Self.rest)
            } catch {
                return
            }
            guard let self, self.sliding?.gesture == gesture else { return }
            self.sliding?.isMoving = false
            self.rest()
            self.follow()
        }
    }
}

/// A drag of a slider.
struct Sliding {
    let line: LineID
    let gesture: Gesture
    /// Whether a value has come and it has not rested since.
    var isMoving = false
    /// The wait for it to rest.
    var resting: Task<Void, Never>?

    init(line: LineID, gesture: Gesture) {
        (self.line, self.gesture) = (line, gesture)
    }
}
