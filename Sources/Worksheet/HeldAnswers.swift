/// What the lines go on showing while a slider moves: what each showed when
/// the slider last rested, so that no row changes height or goes blank
/// between two answers.
///
/// The slider's own line shows its number as it moves (`Slider.moving`) and
/// not its answer, as one for an earlier value would read as wrong beside
/// the number; the room it had is kept. A line the slider changes keeps its
/// answer, drawn as not yet worked out again, until the slider rests and
/// the next one comes. Any other line is shown as it is.
///
/// It is how the lines are shown, not part of the worksheet: it is not
/// saved, and makes no step to undo. Another change to the worksheet starts
/// again from none.
public struct HeldAnswers: Hashable, Sendable {
    /// A line shown as it was.
    public struct Held: Hashable, Sendable {
        /// The line as it was, with the answer it had.
        public let line: Line
        /// Why it had no curve, if it said so.
        public let plotSentence: String?
        /// Whether its own slider moves it, so its number is shown and its
        /// answer is not.
        public internal(set) var isMoving = false
    }

    /// The line whose slider moves, or `nil` while none does.
    public private(set) var moving: LineID?
    private var held: [LineID: Held] = [:]
    /// The lines that are not as they were when they were held.
    private var changed: Set<LineID> = []

    public init() {}

    /// The slider of the line `id` begins to move, from `worksheet`, whose
    /// lines say why they have no curve as `plotSentence` gives it; `nil`
    /// where the slider changes its line but does not go on moving. A line
    /// that still waits since it last moved keeps the answer it is shown with.
    public mutating func begin(
        moving id: LineID?, in worksheet: Worksheet, plotSentence: (Line) -> String?
    ) {
        var now: [LineID: Held] = [:]
        for line in worksheet.sections.flatMap(\.lines) {
            if let before = shown(line) {
                now[line.id] = before
            } else {
                now[line.id] = Held(line: line, plotSentence: plotSentence(line))
                changed.remove(line.id)
            }
        }
        (held, moving) = (now, id)
    }

    /// The slider has changed the worksheet to `worksheet`.
    public mutating func follow(_ worksheet: Worksheet) {
        for line in worksheet.sections.flatMap(\.lines) where held[line.id]?.line.state != line.state {
            changed.insert(line.id)
        }
    }

    /// The slider rests, so each line is shown as it is once it no longer
    /// waits.
    public mutating func rest() {
        moving = nil
    }

    /// What `line` is shown as, or `nil` when it is shown as it is.
    public func shown(_ line: Line) -> Held? {
        guard var before = held[line.id] else { return nil }
        if line.id == moving {
            before.isMoving = true
            return before
        }
        guard changed.contains(line.id), moving != nil || line.state.isWaiting else { return nil }
        return before
    }
}

extension LineState {
    /// Whether it waits to be worked out, or for a name that does.
    fileprivate var isWaiting: Bool {
        switch self {
        case .waiting, .waitingForInput: true
        default: false
        }
    }
}
