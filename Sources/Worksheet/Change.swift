import EngineInterface
import ExpressionCore

/// A change to a worksheet. Each is applied by `Worksheet.applying(_:)`,
/// which gives the worksheet after it or refuses it whole.
public enum Change: Hashable, Sendable {
    /// A new line holding `expression`, at `index` in the section, made by
    /// `origin`'s operation, or typed when `origin` is `nil`.
    case insertLine(ExpressionTree, origin: Origin?, section: SectionID, index: Int)
    /// A new line straight below the line `below`, holding the coordinates of
    /// a point marked on the graph as a pair (`PointLine.swift`).
    case insertPoint(across: EngineResult.Form, height: EngineResult.Form, below: LineID)
    /// The line's expression replaced, as each edit to it is made, and what
    /// its sign means settled with it (`DefiningSign.swift`). A line
    /// that is emptied keeps nothing of a point of the graph.
    case editLine(LineID, ExpressionTree)
    /// The line taken away with its answer, its curve and its slider. The
    /// divider of a section it was the only line of goes with it, and an empty
    /// line takes the place of the only line of the worksheet (`Removal.swift`).
    case removeLine(LineID)
    /// Every line and section taken away, for one empty line.
    case clear
    /// The line taken out and put at `index` in the section, counted
    /// without it.
    case moveLine(LineID, section: SectionID, index: Int)
    /// A new section with no lines, at `index` among the sections.
    case insertSection(title: String, index: Int)
    case retitleSection(SectionID, title: String)
    /// The section taken away and its lines kept: they join the end of the
    /// section before it, or the start of the one after it if it is the
    /// first. The one section of a worksheet is not removed.
    case removeSection(SectionID)
    /// A divider before the line: a new untitled section after the line's,
    /// holding the line and the lines after it there (`Divider`).
    case divideSection(before: LineID)
    /// The line's curve is drawn (`Line.plot`), with the lowest number no
    /// other has, or the one it has already; and each name it needs a value
    /// for is defined as 1 on a line of its own (`PlotOffer`).
    case plotLine(LineID)
    /// The line's curve is taken away.
    case unplotLine(LineID)
    /// The name the line defines as one plain number (`Slider`) defined as
    /// this one instead, or as the end of the slider's range nearer to it.
    case slide(LineID, PlainNumber)
    /// The range of the line's slider replaced. A value outside it becomes
    /// the end nearer to it.
    case setRange(LineID, SliderRange)
}

/// Why a change was refused. A refused change leaves the worksheet as it
/// was.
public enum ChangeRefusal: Error, Hashable, Sendable {
    case noSuchLine(LineID)
    case noSuchSection(SectionID)
    /// The index is not a place in the section, or among the sections.
    case noSuchPlace(Int)
    /// The worksheet would have more than `Worksheet.maximumLines` lines.
    case tooManyLines
    /// The worksheet would have more than `Worksheet.maximumSections`
    /// sections.
    case tooManySections
    /// The worksheet's one section is not removed.
    case onlySection
    /// The text is not one `Section.isTitle(_:)` allows.
    case notATitle
    /// Every identity up to `Worksheet.maximumIdentity` has been given.
    case identitiesExhausted
    /// The operation is not one a badge offers on the selection, the
    /// selection is not a run of the line, or Plot is not offered on the
    /// line.
    case notOffered
    /// The line does not define a name as one plain number.
    case notASlider(LineID)
    /// The selection's meaning cannot be written as a line.
    case notWritten(WritingRefusal)
}

extension Worksheet {
    /// The worksheet after `change`, with every line's state worked out
    /// again, or the refusal that says why the change cannot be made.
    public func applying(_ change: Change) throws(ChangeRefusal) -> Worksheet {
        var changed = self
        try changed.apply(change)
        return changed.worked()
    }

    private mutating func apply(_ change: Change) throws(ChangeRefusal) {
        switch change {
        case .insertLine, .insertPoint: try applyInsertion(change)
        case .editLine(let id, let expression):
            let (section, index) = try lineIndex(id)
            if expression.root.nodes.isEmpty { sections[section].lines[index].point = nil }
            let line = sections[section].lines[index]
            sections[section].lines[index].expression = settlingSign(of: expression, for: line, in: section)
        case .removeLine, .clear: try applyRemoval(change)
        case .moveLine(let id, let section, let index): try move(id, to: section, at: index)
        case .insertSection, .retitleSection, .removeSection, .divideSection: try applyToSection(change)
        case .plotLine, .unplotLine: try applyToPlot(change)
        case .slide, .setRange: try applyToSlider(change)
        }
    }

    private mutating func applyInsertion(_ change: Change) throws(ChangeRefusal) {
        switch change {
        case .insertLine(let expression, let origin, let section, let index):
            let held = try sectionIndex(section)
            guard (0...sections[held].lines.count).contains(index) else { throw .noSuchPlace(index) }
            guard lineCount < Self.maximumLines else { throw .tooManyLines }
            if let origin, line(origin.source) == nil { throw .noSuchLine(origin.source) }
            let line = Line(id: LineID(try makeIdentity()), expression: expression, origin: origin)
            sections[held].lines.insert(line, at: index)
        case .insertPoint(let across, let height, let source):
            try insertPoint(across: across, height: height, below: source)
        default: break
        }
    }

    private mutating func applyToPlot(_ change: Change) throws(ChangeRefusal) {
        switch change {
        case .plotLine(let id):
            _ = try lineIndex(id)
            guard case .offered(let plotted) = plotOffer(for: id) else { throw .notOffered }
            self = plotted
        case .unplotLine(let id):
            let (section, index) = try lineIndex(id)
            sections[section].lines[index].plot = nil
        default: break
        }
    }

    private mutating func move(_ id: LineID, to section: SectionID, at index: Int) throws(ChangeRefusal) {
        let (source, offset) = try lineIndex(id)
        let target = try sectionIndex(section)
        var lines = sections[target].lines
        if source == target { lines.remove(at: offset) }
        guard (0...lines.count).contains(index) else { throw .noSuchPlace(index) }
        let line = sections[source].lines.remove(at: offset)
        sections[target].lines.insert(line, at: index)
    }

    private mutating func applyToSection(_ change: Change) throws(ChangeRefusal) {
        switch change {
        case .insertSection(let title, let index):
            guard (0...sections.count).contains(index) else { throw .noSuchPlace(index) }
            guard sections.count < Self.maximumSections else { throw .tooManySections }
            guard Section.isTitle(title) else { throw .notATitle }
            sections.insert(Section(id: SectionID(try makeIdentity()), title: title, lines: []), at: index)
        case .retitleSection(let id, let title):
            let index = try sectionIndex(id)
            guard Section.isTitle(title) else { throw .notATitle }
            sections[index].title = title
        case .removeSection(let id): try removeSection(id)
        case .divideSection(let line): try divide(before: line)
        default: break
        }
    }

    private mutating func removeSection(_ id: SectionID) throws(ChangeRefusal) {
        let index = try sectionIndex(id)
        guard sections.count > 1 else { throw .onlySection }
        let lines = sections.remove(at: index).lines
        if index == 0 {
            sections[0].lines.insert(contentsOf: lines, at: 0)
        } else {
            sections[index - 1].lines += lines
        }
    }

    private func lineIndex(_ id: LineID) throws(ChangeRefusal) -> (section: Int, index: Int) {
        guard let place = place(of: id) else { throw .noSuchLine(id) }
        return place
    }

    private func sectionIndex(_ id: SectionID) throws(ChangeRefusal) -> Int {
        guard let index = index(of: id) else { throw .noSuchSection(id) }
        return index
    }
}
