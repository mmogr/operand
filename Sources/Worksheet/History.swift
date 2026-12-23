import EngineInterface

/// The worksheet with the states before it and, after an undo, the states
/// after it: undo and redo over whole worksheet values.
///
/// Each change is a step, except that changes sharing a gesture, such as
/// every change of one slider drag, make one step when they come one after
/// another. A change that leaves the worksheet as it was makes no step. A
/// reply from the engine, or a cancel of what a line waits for, is no
/// change and makes no step: it is taken into the present worksheet alone. So undo and redo give back a worksheet with
/// its lines' results as they were when it was left, and the engine is
/// asked again only for a line that was waiting then.
///
/// Undo and redo never take the count of identities back: a worksheet
/// given back counts on from the highest identity yet given, so an
/// identity in a state set aside is not given to another line.
public struct History: Hashable, Sendable {
    /// The most steps kept to undo; past it, the oldest is let go.
    public static let maximumSteps = 200

    public private(set) var present: Worksheet
    /// The worksheet before each step, the latest last.
    private var past: [Worksheet] = []
    /// The worksheet after each step undone, the latest undone last.
    private var future: [Worksheet] = []
    /// The gesture of the latest step, while a change with it would join
    /// that step.
    private var gesture: Gesture?

    public init(_ worksheet: Worksheet) {
        present = worksheet
    }

    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }
    /// The depth of each step kept, those to undo and then those undone, as
    /// `depth` is once each is made.
    public var depthsKept: Range<Int> { (depth - past.count + 1)..<(depth + future.count + 1) }
    /// How many steps there are to undo, counting those let go past
    /// `maximumSteps`: one more after a step or a redo, one fewer after an
    /// undo, or after a change that takes a step back to where it began.
    public private(set) var depth = 0
    /// How many steps have been made, counting from none: a change that
    /// joins the step before it, or makes none, and undo and redo leave it
    /// as it is.
    public private(set) var stepsMade = 0

    /// The history after `change`, made as part of `gesture` if it is
    /// given, or the refusal that says why the change cannot be made. A
    /// step joins the step before it when both have the same gesture, and a
    /// step that leaves the worksheet as it was before is dropped. Steps
    /// undone are let go.
    public func applying(_ change: Change, gesture: Gesture? = nil) throws(ChangeRefusal) -> History {
        let changed = try present.applying(change)
        guard !changed.holdsTheSame(as: present) else { return self }
        var history = self
        history.future = []
        if let gesture, gesture == self.gesture, let before = past.last {
            history.present = changed
            // A slider moved back types its number again, so its line is
            // told by what it says.
            if changed.holdsTheSame(as: before, typedAgain: true) {
                // Back where the gesture began: that worksheet, with the
                // answers it had.
                history.present = before.countingFrom(changed.nextIdentity)
                history.past.removeLast()
                history.depth -= 1
                history.gesture = nil
            }
            return history
        }
        history.past.append(present)
        history.stepsMade += 1
        history.depth += 1
        if history.past.count > Self.maximumSteps { history.past.removeFirst() }
        history.present = changed
        history.gesture = gesture
        return history
    }

    /// The history with the worksheet before the latest step present, or
    /// `nil` when there is no step to undo.
    public func undone() -> History? {
        guard let before = past.last else { return nil }
        var history = self
        history.past.removeLast()
        history.future.append(present)
        history.depth -= 1
        history.present = before.countingFrom(present.nextIdentity)
        history.gesture = nil
        return history
    }

    /// The history with the worksheet after the latest step undone present,
    /// or `nil` when there is none.
    public func redone() -> History? {
        guard let after = future.last else { return nil }
        var history = self
        history.future.removeLast()
        history.past.append(present)
        history.depth += 1
        history.present = after.countingFrom(present.nextIdentity)
        history.gesture = nil
        return history
    }

    /// The history with an answer taken into the present
    /// worksheet (`Worksheet.answering(_:_:with:)`), and no step made.
    public func answering(_ id: LineID, _ request: EngineRequest, with answer: Answer) -> History {
        var history = self
        history.present = present.answering(id, request, with: answer)
        return history
    }

    /// The history with the line `id`'s working out of `request` cancelled
    /// in the present worksheet (`Worksheet.stopping(_:_:)`), and no step
    /// made, as for an answer: undo gives back the worksheet before the
    /// latest step, with the answers it had.
    public func stopping(_ id: LineID, _ request: EngineRequest) -> History {
        var history = self
        history.present = present.stopping(id, request)
        return history
    }

    /// The history with other forms taken into the present worksheet
    /// (`Worksheet.takingForms(_:of:_:)`), and no step made.
    public func takingForms(_ id: LineID, of request: EngineRequest, _ found: EngineResult) -> History {
        var history = self
        history.present = present.takingForms(id, of: request, found)
        return history
    }
}

/// What a change is made as part of, such as one drag of a slider: changes
/// with the same gesture, one after another, are one step to undo. Whoever
/// makes the changes gives each gesture its own value.
public struct Gesture: Hashable, Sendable {
    // periphery:ignore - a gesture is only compared, which Hashable does
    public let value: Int

    public init(_ value: Int) {
        self.value = value
    }
}

extension Worksheet {
    /// Whether the two worksheets hold the same sections and lines, whatever
    /// each line's state: what a change can make different. A line typed
    /// again as it was is the same one if `typedAgain`.
    fileprivate func holdsTheSame(as other: Worksheet, typedAgain: Bool = false) -> Bool {
        nextIdentity == other.nextIdentity
            && sections.elementsEqual(other.sections) { mine, theirs in
                mine.id == theirs.id && mine.title == theirs.title
                    && mine.lines.elementsEqual(theirs.lines) {
                        $0.id == $1.id && $0.origin == $1.origin && $0.plot == $1.plot && $0.range == $1.range
                            && $0.point == $1.point
                            && ($0.expression == $1.expression
                                || (typedAgain && $0.expression.hasSameContent(as: $1.expression)))
                    }
            }
    }

    /// The worksheet, counting its identities on from `next` if that is
    /// higher than its own count.
    fileprivate func countingFrom(_ next: Int) -> Worksheet {
        var worksheet = self
        worksheet.nextIdentity = max(nextIdentity, next)
        return worksheet
    }
}
