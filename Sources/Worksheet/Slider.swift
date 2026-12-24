import ExpressionCore

/// A slider beneath the graph: a name the plotted lines use, whose
/// definition is one plain number, which moving the slider types again.
///
/// It is found from the worksheet each time, so it follows the lines: one a
/// person typed as `a := 2` has a slider as much as one Plot added, and the
/// slider goes when the line does. A name defined as anything else has none,
/// though a name that definition uses may. It is there whether or not the
/// curve is, as a value that leaves no curve is what it is moved from.
public struct Slider: Hashable, Sendable, Identifiable {
    /// The line that defines the name, which is what the slider changes.
    public let id: LineID
    public let name: Name
    public let value: PlainNumber
    /// What it goes between: the range the line keeps, or the one a slider
    /// starts with, made wider to reach a value typed outside it.
    public let range: SliderRange

    /// The definition as it is shown while the slider moves: its number with
    /// as many digits after the point as the slider's step has, `2.0` between
    /// `1.8` and `2.2`, so that it does not grow and shrink on the way. An end
    /// of the range with more has its own. Only what is typed in the line is
    /// saved.
    public var moving: ExpressionTree? {
        Worksheet.definition(of: name, as: value, places: range.places)
    }

    /// The slider of `line`, or `nil` for a line that is not the definition
    /// of a name as one plain number.
    init?(_ line: Line) {
        guard line.origin == nil, case .answered(.number, _) = line.state,
            case .operation(.define, let parts)? = try? line.expression.read(with: line.names),
            case .name(let name) = parts[0], let value = PlainNumber(parts[1])
        else { return nil }
        id = line.id
        self.name = name
        self.value = value
        range = (line.range ?? .starting).reaching(value)
    }
}

extension Worksheet {
    /// The sliders, in the order of the lines they change. A name two
    /// plotted lines use has one.
    public var sliders: [Slider] {
        sections.flatMap { section in
            let plotted = Set(section.lines.indices.filter { section.lines[$0].plot != nil })
            return section.definitions(usedBy: plotted).reversed().compactMap { Slider(section.lines[$0.index]) }
        }
    }

    /// The lines the curves are worked out from: those plotted, and the
    /// definitions they use.
    var linesDrawnFrom: Set<LineID> {
        sections.reduce(into: []) { drawn, section in
            let plotted = Set(section.lines.indices.filter { section.lines[$0].plot != nil })
            let used = section.definitions(usedBy: plotted).map(\.index)
            drawn.formUnion((plotted.union(used)).map { section.lines[$0].id })
        }
    }

    /// Moves a slider, or changes its range (`Change`). The line keeps the
    /// range once either is done, so one only made wider to reach a value
    /// part way through being typed is not kept.
    mutating func applyToSlider(_ change: Change) throws(ChangeRefusal) {
        switch change {
        case .slide(let id, let value):
            let (slider, (section, index)) = try slider(id)
            let value = slider.range.clamped(value)
            guard value != slider.value else { return }
            if slider.range != sections[section].lines[index].range ?? .starting {
                sections[section].lines[index].range = slider.range
            }
            try write(value, of: slider, section, index)
        case .setRange(let id, let range):
            let (slider, (section, index)) = try slider(id)
            if range != sections[section].lines[index].range ?? .starting {
                sections[section].lines[index].range = range
            }
            let value = range.clamped(slider.value)
            if value != slider.value { try write(value, of: slider, section, index) }
        default: break
        }
    }

    private func slider(_ id: LineID) throws(ChangeRefusal) -> (slider: Slider, place: (section: Int, index: Int)) {
        guard let place = place(of: id) else { throw .noSuchLine(id) }
        guard let slider = Slider(sections[place.section].lines[place.index]) else { throw .notASlider(id) }
        return (slider, place)
    }

    private mutating func write(
        _ value: PlainNumber, of slider: Slider, _ section: Int, _ index: Int
    ) throws(ChangeRefusal) {
        guard let tree = Self.definition(of: slider.name, as: value) else { throw .notASlider(slider.id) }
        sections[section].lines[index].expression = tree
    }
}
