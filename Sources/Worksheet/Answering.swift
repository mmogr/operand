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

    /// The worksheet with `reply` as the answer of the line `id`, and every
    /// line worked out again, so the lines that use it are worked out with
    /// it. A reply to a request the line no longer waits for, as one made
    /// before the line was changed or removed, is set aside, and the
    /// worksheet is as it was.
    public func answering(_ id: LineID, _ request: EngineRequest, with reply: EngineReply) -> Worksheet {
        guard let (section, index) = place(of: id), sections[section].lines[index].state == .waiting(request) else {
            return self
        }
        var answered = self
        answered.sections[section].lines[index].state =
            switch reply {
            case .result(let result): .answered(.result(result), for: request)
            case .failed(let sentence): .answered(.failed(sentence), for: request)
            }
        return answered.worked()
    }
}
