import ExpressionCore

/// The names defined in a section so far, read from the top down: what each
/// gives the lines below it. A section starts with none.
///
/// A line typed as `name := expression` defines the name, unless a line
/// above it in the section already does, which makes it an error on its own
/// line while the first stands. The name's value is the line's answer, for
/// the lines below it, or what it is defined as when that asks nothing: one
/// name or constant, a matrix, an equation, a list or a tuple. It is what it
/// is defined as too unless the answer is one case that holds always and is all
/// there is (`EngineResult.standsForItsLine`), as that of `F := ∫ e^(ax) dx` is
/// not, which says where it holds: the answer alone would
/// lose that, and `a·F` would be e^(ax) where a is 0. So the engine is asked
/// with the integral in it, and says where that holds or refuses. A use above
/// the definition, and a name no line defines, is left as a name. A name
/// whose definition does not read, as `x := 3 +` part way through being
/// typed, is refused below it until the line reads or another defines it, as
/// a line below would otherwise take it for a name with no value. A value
/// that holds a name defined only below its own definition is refused where
/// it is used, as it could be read either way. A definition that reaches
/// its own name, directly as `x := x + 1` or through the definitions it
/// uses, is refused.
///
/// A line typed as `f(x) = expression`, where its sign defines
/// (`DefiningSign.swift`), gives a function: a call of it on a line below
/// is its expression as typed, with what the call gives in place of the
/// parameters (`Substitution`). It asks nothing itself, so what it says at a
/// value is not what the engine makes of it before: after `f(x) = x/x`, `f(0)`
/// divides by zero. The names in it that are not its parameters have the values
/// the lines above it give them.
struct Scope {
    private var definitions: [Name: Definition] = [:]
    /// The value of each definition that has one.
    private var values: [Name: Substitution.Value] = [:]
    /// Each function whose definition can be used.
    private var functions: [Name: Function] = [:]
    /// What each name defined means before brackets, for reading the lines
    /// below (`ExpressionTree.read(with:)`).
    private(set) var meanings: [Name: NameMeaning] = [:]
    /// The names whose definitions do not read, and so define nothing.
    private var unread: Set<Name> = []
    /// What the line last worked out says (`Line.reading`).
    private(set) var reading: Structure?

    /// What a line that waits is taken to come to, when the lines are worked
    /// out only to judge by.
    let supposition: Supposition?

    init(supposing supposition: Supposition? = nil) {
        self.supposition = supposition
    }

    /// What a definition gives the lines below it.
    private struct Definition {
        let given: Given
        /// The names its value is worked out from, through every definition
        /// it uses.
        let reach: Set<Name>
    }

    /// The line's state, worked out with the names defined above it. A
    /// name the line defines is kept for the lines below, `rest`, which are
    /// read only to say that one of them defines what this line does not find.
    mutating func work(_ line: Line, above rest: ArraySlice<Line>) -> LineState {
        reading = nil
        guard !line.expression.root.nodes.isEmpty else { return .empty }
        let structure: Structure
        do {
            structure = try line.expression.read(with: meanings)
        } catch {
            if line.origin == nil, let name = line.expression.nameDefined { unread.insert(name) }
            return .refused(reason(for: error, in: line, above: rest))
        }
        guard line.origin == nil, case .operation(.define, let parts) = structure else {
            return answer(structure, line).state
        }
        guard case .name(let name) = parts[0] else {
            guard case .function(let name, let parameters) = parts[0] else { return .asTyped }
            return define(name, of: parameters, as: parts[1], on: line)
        }
        guard definitions[name] == nil else { return .refused(.definedTwice(name, isDrawnAsEquation: false)) }
        meanings[name] = .value
        let reach = reach(of: parts[1])
        guard !reach.contains(name) else {
            definitions[name] = Definition(given: .failed, reach: reach)
            return .refused(.definesItself(name))
        }
        let (state, asked) = answer(parts[1], line)
        let given = line.rounded.isEmpty ? Self.given(by: state, asked: asked) : .rounded
        definitions[name] = Definition(given: given, reach: reach)
        if case .value(let value) = given { values[name] = value }
        return state
    }

    /// The letters of `line` that have a value here, each once, where it is a system.
    func given(to line: Line) -> [ValueAbove] {
        guard line.expression.holdsASystem, let system = try? line.expression.read(with: meanings) else { return [] }
        return system.freeNames.filter { meanings[$0] == .value }.map { ValueAbove($0, values[$0]?.structure) }
    }

    /// Why `line` is refused, where the reading refuses it: for a function
    /// that it starts with and no line above defines, as `f(x) = 4`, where f
    /// is defined or how it could be.
    private func reason(for refusal: ReadingRefusal, in line: Line, above rest: ArraySlice<Line>) -> LineError {
        if let name = unmet(by: refusal, in: line.expression) { return .definitionRefused(name) }
        guard line.origin == nil, refusal.reason == .nameBeforeBrackets,
            refusal.place == Selection(slot: .root, range: 1..<2), let name = line.expression.functionHead
        else { return .unreadable(refusal) }
        if rest.contains(where: { $0.defines(name) }) { return .definedOnALineBelow(name) }
        let isEquation = line.expression.firstRelation.map { line.expression.root.nodes[$0].kind } == .equals
        return .notDefinedAbove(name, isEquation: isEquation)
    }

    /// The name before brackets that `refusal` finds no definition of, when
    /// a line above would define it if that line read.
    private func unmet(by refusal: ReadingRefusal, in tree: ExpressionTree) -> Name? {
        guard refusal.reason == .nameBeforeBrackets, let row = tree.slot(refusal.place.slot)?.nodes,
            row.indices.contains(refusal.place.range.lowerBound - 1),
            case .name(let name) = row[refusal.place.range.lowerBound - 1].kind, meanings[name] == nil,
            unread.contains(name)
        else { return nil }
        return name
    }

    /// The state of a line that asks about `question`, with the names above
    /// it replaced by their values, there and in what its operation puts in
    /// place of a name; and the structure it asks about, once
    /// they are.
    private mutating func answer(_ question: Structure, _ line: Line) -> (state: LineState, asked: Structure?) {
        if let name = line.origin?.variables.first(where: { definitions[$0] != nil }) {
            return (.refused(.variableIsDefined(name)), nil)
        }
        var arguments = line.origin?.arguments ?? []
        let replacement = line.origin?.replacementIndex
        let read = [question] + (replacement.map { [arguments[$0]] } ?? [])
        if let state = missing(from: read) { return (state, nil) }
        var substitution = Substitution(values: values, functions: functions, defined: Set(definitions.keys))
        // Each structure is held to the bounds on its own.
        var beside = substitution
        do throws(LineError) {
            let asked = try substitution.apply(to: question)
            if let replacement { arguments[replacement] = try beside.apply(to: arguments[replacement]) }
            reading = asked
            let state = line.working(asked, arguments: arguments)
            guard let supposition, case .waiting(let request) = state else { return (state, asked) }
            return (supposition.state(of: line, waitingFor: request), asked)
        } catch {
            return (.refused(error), nil)
        }
    }

    /// The state of a line that defines the function `name`, whose
    /// parameters are the names in `parameters`, as `body`.
    private mutating func define(
        _ name: Name, of parameters: [Structure], as body: Structure, on line: Line
    ) -> LineState {
        guard !Name.engineFunctions.contains(name) else { return .refused(.functionIsBuiltIn(name)) }
        guard definitions[name] == nil else {
            return .refused(.definedTwice(name, isDrawnAsEquation: line.expression.definableFunction != nil))
        }
        meanings[name] = .function(parameters: parameters.count)
        let names = parameters.compactMap { if case .name(let name) = $0 { name } else { nil } }
        let reach = reach(of: body, besides: Set(names))
        guard !reach.contains(name) else {
            definitions[name] = Definition(given: .failed, reach: reach)
            return .refused(.definesItself(name))
        }
        if let state = missing(from: [body], besides: Set(names)) {
            let isWaiting = if case .waitingForInput = state { true } else { false }
            definitions[name] = Definition(given: isWaiting ? .waiting : .failed, reach: reach)
            return state
        }
        var substitution = Substitution(values: values, functions: functions, defined: Set(definitions.keys))
        do throws(LineError) {
            functions[name] = Function(
                parameters: names, body: try substitution.apply(to: body, parameters: Set(names)))
            definitions[name] = Definition(given: line.rounded.isEmpty ? .function : .rounded, reach: reach)
            reading = functions[name].map { .operation(.define, [.function(name, parameters), $0.body]) }
            return .asTyped
        } catch {
            definitions[name] = Definition(given: .failed, reach: reach)
            return .refused(error)
        }
    }

    /// What a line says that uses, in `structures`, a function no line
    /// above defines, or a name whose definition does not read, failed, is
    /// rounded or has no value yet; `nil` when it uses none. The names in `parameters`
    /// are the line's own.
    private func missing(from structures: [Structure], besides parameters: Set<Name> = []) -> LineState? {
        let measures = structures.map { Measure($0) }
        let called = measures.flatMap(\.functions).filter { !Name.engineFunctions.contains($0) }
        if let unknown = called.first(where: { if case .function = meanings[$0] { false } else { true } }) {
            return .refused(.functionNotDefined(unknown))
        }
        let functionNames = Set(called)
        let free = measures.flatMap(\.free).filter { !parameters.contains($0) }
        if let unread = free.first(where: { definitions[$0] == nil && unread.contains($0) }) {
            return .refused(.definitionRefused(unread))
        }
        let used = free.filter { definitions[$0] != nil } + called
        if let failed = used.first(where: { if case .failed = definitions[$0]?.given { true } else { false } }) {
            return .refused(functionNames.contains(failed) ? .definitionRefused(failed) : .inputFailed(failed))
        }
        if let rounded = used.first(where: { if case .rounded = definitions[$0]?.given { true } else { false } }) {
            return .refused(.holdsRounded(rounded))
        }
        return used.first { if case .waiting = definitions[$0]?.given { true } else { false } }
            .map(LineState.waitingForInput)
    }

    /// The names `structure` is worked out from: each it uses but
    /// `parameters`, each function it calls, and each that the definition of
    /// one of them reaches.
    private func reach(of structure: Structure, besides parameters: Set<Name> = []) -> Set<Name> {
        let measure = Measure(structure)
        return (measure.free.filter { !parameters.contains($0) } + measure.functions).reduce(into: []) { reach, name in
            reach.insert(name)
            reach.formUnion(definitions[name]?.reach ?? [])
        }
    }

    /// What a definition whose line is in `state`, asking about `asked`,
    /// gives the lines below.
    private static func given(by state: LineState, asked: Structure?) -> Given {
        switch state {
        case .answered(.number(let number), _): .value(Substitution.Value(number.structure))
        case .asTyped: asked.map { .value(Substitution.Value($0)) } ?? .failed
        case .answered(.result, _) where state.isApproximate: .rounded
        case .answered(.result(let result), _) where result.sentence != nil: .failed
        case .answered(.result(let result), _):
            (result.standsForItsLine?.expression ?? asked).map { .value(Substitution.Value($0)) } ?? .failed
        case .answered(.divisionByZero, _), .answered(.tooLarge, _), .answered(.failed, _), .refused, .stopped, .empty:
            .failed
        case .waiting, .waitingForInput: .waiting
        }
    }
}

/// What a definition gives the lines below it.
private enum Given {
    case value(Substitution.Value)
    /// A function that can be called.
    case function
    /// A point of the graph with a rounded coordinate (`PointLine.swift`), or
    /// an answer whose first form is approximate, which a line that used it
    /// would show as exact.
    case rounded
    /// The line has no value yet.
    case waiting
    /// The line was refused, or its answer is not a value.
    case failed
}

extension LineState {
    /// Whether the engine answered, first, with an approximate form.
    var isApproximate: Bool {
        if case .answered(.result(let result), _) = self { result.forms.first?.isApproximate ?? false } else { false }
    }
}
