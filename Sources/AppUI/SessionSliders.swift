import Worksheet

/// Moving a slider on the session: each value is a change to the definition
/// the slider is of, and one drag is one step to undo.
///
/// Every value redraws the curves, but for one of an answer of the
/// engine's, as a derivative's, which stays as it was until the line is
/// worked out. While the values keep coming no line asks
/// the engine anything, as that would go ahead of the curves
/// (`Recalculation`), and a line that uses the name shows no answer, as the
/// one it had was for another value. Once none has come for `rest`, or the
/// drag ends, the lines are worked out for the value there is. A drag that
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
    /// change, or an undo, has ended the drag.
    public func slide(to value: PlainNumber) {
        guard let sliding,
            let changed = try? history.applying(.slide(sliding.line, value), gesture: sliding.gesture)
        else { return }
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
    }

    /// Changes the range of the slider `id`, as a step of its own.
    public func setRange(_ range: SliderRange, of id: LineID) {
        endSliding()
        if id == editing { cancelReplacement() }
        guard let changed = try? history.applying(.setRange(id, range)) else { return }
        take(changed, from: id)
    }

    /// Takes `changed` as the history, in which the slider of the line `id`
    /// has moved. If the keypad edits that line it goes on from what the
    /// slider typed, with the caret at its end.
    private func take(_ changed: History, from id: LineID) {
        history = changed
        if id == editing, let line = history.present.line(id) {
            editor = Line(editing: line.expression, face: editor.face, names: line.names)
        }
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
