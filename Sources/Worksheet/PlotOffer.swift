import ExpressionCore
import Operations

/// Whether a line can be plotted as the worksheet is, and the worksheet once
/// it is.
///
/// A line drawn over one name may use others that have no value. Plot gives
/// each of them one, as a definition `a := 1`, so the line has a curve, and
/// so do the lines that use the name. Each goes above the first definition
/// that uses it and that the line, or any line below, is worked out from,
/// since `b := 2a` has to have `a` above it, and otherwise straight above the
/// line. It is not offered when that would take something away
/// (`PlotRefusal`): a name defined on a line below, a curve another line has,
/// or what another line comes to. That is judged by what each line is worked
/// out from (`Supposition`), not by answers that have not come.
enum PlotOffer {
    case offered(Worksheet)
    /// Not offered, for this reason, or for the one the line's state gives,
    /// or because the line is plotted and has its curve, when it is `nil`.
    case refused(PlotRefusal?)
}

extension Worksheet {
    /// Whether Plot is offered on the line `id`: it is not plotted and has a
    /// curve, or it has one, plotted or not, once names it uses are given a
    /// value.
    public func isOfferedPlot(_ id: LineID) -> Bool {
        if case .offered = plotOffer(for: id) { true } else { false }
    }

    /// Why the line `id`, which is plotted, has no curve, where its state
    /// does not say so already.
    public func plotSentence(of id: LineID) -> String? {
        guard let line = line(id), line.plot != nil, case .none(let refusal) = line.curve else { return nil }
        if case .refused(let refusal) = plotOffer(for: id) { return refusal?.sentence }
        return refusal?.sentence
    }

    func plotOffer(for id: LineID) -> PlotOffer {
        guard let (section, index) = place(of: id) else { return .refused(nil) }
        let line = sections[section].lines[index]
        switch line.curve {
        case .waiting: return .refused(nil)
        case .none(.withoutValues(let names, _)): return offer(on: line, defining: names, section, index)
        case .none(let refusal): return .refused(refusal)
        case .height, .plane, .rows:
            guard line.plot == nil, line.curve.isDrawn else { return .refused(nil) }
            var plotted = self
            plotted.sections[section].lines[index].plot = freePlot
            return .offered(plotted)
        }
    }

    /// The offer of Plot on `line`, at `index` in the section, whose curve
    /// needs a value for each of `names`.
    private func offer(on line: Line, defining names: [Name], _ section: Int, _ index: Int) -> PlotOffer {
        if let axis = names.first(where: Plot.axes.contains) { return .refused(.isAnAxis(axis)) }
        let lines = sections[section].lines
        let places = names.map { sections[section].placeToDefine($0, for: index) }
        for (name, place) in zip(names, places)
        where lines[place...].contains(where: { $0.origin == nil && $0.expression.nameDefined == name }) {
            return .refused(.definedBelow(name))
        }
        guard lineCount + names.count <= Self.maximumLines else { return .refused(.noRoom(names[0])) }
        var defined = self
        // From the last place up, so no place before is moved.
        for (name, place) in Set(places).sorted(by: >).flatMap({ place in
            zip(names, places).reversed().filter { $0.1 == place }
        }) {
            guard let identity = try? defined.makeIdentity(), let tree = Self.definition(of: name, as: .one) else {
                return .refused(.noRoom(name))
            }
            defined.sections[section].lines.insert(
                Line(id: LineID(identity), expression: tree, origin: nil), at: place)
        }
        defined.sections[section].lines[index + names.count].plot = line.plot ?? freePlot
        defined.sections[section].work()
        let change = Supposed(sections[section], defining: names, as: defined.sections[section])
        return change.refusal(of: line.id).map(PlotOffer.refused) ?? .offered(defined)
    }

    /// The line `name := number`, the number with at least `places` digits
    /// after the point, or `nil` for a name that cannot be written so.
    static func definition(of name: Name, as number: PlainNumber, places: Int = 0) -> ExpressionTree? {
        try? ExpressionTree(
            writing: .operation(.define, [.name(name), number.structure(places: places)]), ids: IdentitySource())
    }
}

extension Section {
    /// Where a definition of `name`, which has none above the line at
    /// `index`, goes for that line to use it: above the first definition that
    /// uses it and that the lines from there down are worked out from. Below
    /// one of those, the name would mean two things in a line that uses both.
    fileprivate func placeToDefine(_ name: Name, for index: Int) -> Int {
        var place = index
        while let above = definitions(usedBy: Set(place..<lines.count)).last(where: { $0.uses.contains(name) }),
            above.index < place
        {
            place = above.index
        }
        return place
    }
}

/// A section before and after Plot defines names in it as 1, with each line
/// after as it would be once worked out (`Supposition`).
private struct Supposed {
    let before: Section
    let after: Section
    let names: [Name]

    init(_ before: Section, defining names: [Name], as defined: Section) {
        var after = defined
        after.work(supposing: Supposition(before: before, names: names))
        (self.before, self.after, self.names) = (before, after, names)
    }

    /// Why Plot is not offered on the line `id`: it would be refused, or have
    /// no curve, or another line would lose what it has.
    func refusal(of id: LineID) -> PlotRefusal? {
        guard let line = after.lines.first(where: { $0.id == id }) else { return nil }
        if case .refused(let error) = line.state { return .isAVariable(name(behind: error, in: line)) }
        if case .none(let refusal?) = line.curve { return refusal }
        let changed = Dictionary(uniqueKeysWithValues: after.lines.map { ($0.id, $0) })
        for other in before.lines where other.id != id {
            guard let now = changed[other.id], let refusal = loss(from: other, to: now) else { continue }
            return refusal
        }
        return nil
    }

    /// What is lost by a line that was `line` and would be `now`: its curve,
    /// if it is plotted, or what it comes to.
    private func loss(from line: Line, to now: Line) -> PlotRefusal? {
        if line.plot != nil, let name = nameTakingCurve(of: line, now: now) { return .neededByAnother(name) }
        guard case .refused(let error) = now.state else { return nil }
        if case .refused = line.state { return nil }
        return .answersAnother(name(behind: error, in: line))
    }

    /// The name that takes its curve from a plotted line that was `line` and
    /// would be `now`, if one does.
    private func nameTakingCurve(of line: Line, now: Line) -> Name? {
        switch (line.curve, now.curve) {
        case (.none, _), (.plane, .plane), (.rows, .rows): return nil
        // What it will be over is not known, only what it may be.
        case (.waiting, _): return names.first(where: reached(by: line).contains)
        case (.height(let height), .height(let left)) where left.variable == height.variable: return nil
        case (.height(let height), _):
            if let across = height.variable, names.contains(across) { return across }
        case (.plane, _), (.rows, _): break
        }
        let error: LineError? = if case .refused(let error) = now.state { error } else { nil }
        return name(behind: error, in: line)
    }

    /// The name of `names` that `error` is about, looked for through the
    /// definitions it blames; or else the first of them `line` is worked out
    /// from.
    private func name(behind error: LineError?, in line: Line) -> Name {
        var error = error
        while let blamed = error {
            error = nil
            switch blamed {
            case .variableIsDefined(let name) where names.contains(name): return name
            case .inputFailed(let name), .definitionRefused(let name):
                let definition = after.lines.first { $0.origin == nil && $0.expression.nameDefined == name }
                if case .refused(let above)? = definition?.state, above != blamed { error = above }
            default: break
            }
        }
        return names.first(where: reached(by: line).contains) ?? names[0]
    }

    /// The names `line` is worked out from, through every definition.
    private func reached(by line: Line) -> Set<Name> {
        guard let index = before.lines.firstIndex(where: { $0.id == line.id }) else { return [] }
        return before.definitions(usedBy: [index]).reduce(into: line.uses) { $0.formUnion($1.uses) }
    }
}
