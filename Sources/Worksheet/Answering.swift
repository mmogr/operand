import EngineInterface

/// The engine's replies, taken into the worksheet.
extension Worksheet {
    /// What each line that waits for the engine asks it, in reading order:
    /// the order the engine is to be asked in, so a line is asked before
    /// the lines below it.
    public var asking: [(line: LineID, request: EngineRequest)] {
        sections.flatMap(\.lines).compactMap { line in
            if case .waiting(let request) = line.state { (line.id, request) } else { nil }
        }
    }

    /// The worksheet with `answer` as the answer of the line `id` to
    /// `request`, from the engine or the native arithmetic, and every line
    /// worked out again, so the lines that use it are worked out with it, by
    /// `Recalculation` and not here, even where the native arithmetic can.
    /// An answer to a request the line no longer waits for, as one made
    /// before the line was changed or removed, is set aside, and the
    /// worksheet is as it was.
    public func answering(_ id: LineID, _ request: EngineRequest, with answer: Answer) -> Worksheet {
        guard let (section, index) = place(of: id), sections[section].lines[index].state == .waiting(request) else {
            return self
        }
        var answered = self
        answered.sections[section].lines[index].state = .answered(answer, for: request)
        return answered.worked()
    }
}

extension Worksheet {
    /// The worksheet with the line `id`'s working out of `request`
    /// cancelled (`LineState.stopped`), and every line worked out again, so
    /// a line that uses a name it defines says that the definition has no
    /// value. It then asks nothing, so `Recalculation` cancels what it was
    /// started on, and an answer that comes anyway is set aside by
    /// `answering(_:_:with:)`. A line that no longer waits for `request` is
    /// left as it is.
    public func stopping(_ id: LineID, _ request: EngineRequest) -> Worksheet {
        guard let (section, index) = place(of: id), sections[section].lines[index].state == .waiting(request) else {
            return self
        }
        var stopped = self
        stopped.sections[section].lines[index].state = .stopped(request)
        return stopped.worked()
    }
}
