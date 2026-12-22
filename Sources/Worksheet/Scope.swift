import ExpressionCore

/// The names defined in a section so far, read from the top down: what each
/// gives the lines below it. A section starts with none.
///
/// A line typed as `name := expression` defines the name, unless a line
/// above it in the section already does, which makes it an error on its own
/// line while the first stands. The name's value is the line's answer, for
/// the lines below it, or what it is defined as when that asks nothing: one
/// name or constant, a matrix, an equation, a list or a tuple. A use above
/// the definition, and a name no line defines, is left as a name. A value
/// that holds a name defined only below its own definition is refused where
/// it is used, as it could be read either way. A definition that reaches
/// its own name, directly as `x := x + 1` or through the definitions it
/// uses, is refused, and so is a function's definition, which is not worked
/// out yet.
struct Scope {
    private var definitions: [Name: Definition] = [:]
    /// The value of each definition that has one.
    private var values: [Name: Substitution.Value] = [:]

    /// What a definition gives the lines below it.
    private struct Definition {
        let given: Given
        /// The names its value is worked out from, through every definition
        /// it uses.
        let reach: Set<Name>
    }

    /// The line's state, worked out with the names defined above it. A
    /// name the line defines is kept for the lines below.
    mutating func work(_ line: Line) -> LineState {
        guard !line.expression.root.nodes.isEmpty else { return .empty }
        let structure: Structure
        do {
            structure = try line.expression.read()
        } catch {
            return .refused(.unreadable(error))
        }
        guard line.origin == nil, case .operation(.define, let parts) = structure else {
            return answer(structure, line).state
        }
        guard case .name(let name) = parts[0] else { return .refused(.functionDefinition) }
        guard definitions[name] == nil else { return .refused(.definedTwice(name)) }
        let reach = reach(of: parts[1])
        guard !reach.contains(name) else {
            definitions[name] = Definition(given: .failed, reach: reach)
            return .refused(.definesItself(name))
        }
        let (state, asked) = answer(parts[1], line)
        let given = Self.given(by: state, asked: asked)
        definitions[name] = Definition(given: given, reach: reach)
        if case .value(let value) = given { values[name] = value }
        return state
    }

    /// The state of a line that asks about `question`, with the names above
    /// it replaced by their values, there and in what its operation puts in
    /// place of a name; and the structure it asks about, once
    /// they are.
    private func answer(_ question: Structure, _ line: Line) -> (state: LineState, asked: Structure?) {
        if let name = line.origin?.variables.first(where: { definitions[$0] != nil }) {
            return (.refused(.variableIsDefined(name)), nil)
        }
        var arguments = line.origin?.arguments ?? []
        let replacement = line.origin?.replacementIndex
        let read = [question] + (replacement.map { [arguments[$0]] } ?? [])
        let used = read.flatMap { Measure($0).free }.filter { definitions[$0] != nil }
        if let failed = used.first(where: { if case .failed = definitions[$0]?.given { true } else { false } }) {
            return (.refused(.inputFailed(failed)), nil)
        }
        if let waiting = used.first(where: { if case .waiting = definitions[$0]?.given { true } else { false } }) {
            return (.waitingForInput(waiting), nil)
        }
        var substitution = Substitution(values: values, defined: Set(definitions.keys))
        // Each structure is held to the bounds on its own.
        var beside = substitution
        do throws(LineError) {
            let asked = try substitution.apply(to: question)
            if let replacement { arguments[replacement] = try beside.apply(to: arguments[replacement]) }
            return (line.working(asked, arguments: arguments), asked)
        } catch {
            return (.refused(error), nil)
        }
    }

    /// The names `structure` is worked out from: each it uses, and each
    /// that the definition of one of them reaches.
    private func reach(of structure: Structure) -> Set<Name> {
        Measure(structure).free.reduce(into: []) { reach, name in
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
        // The form the engine gave first, exact unless it was asked to approximate.
        case .answered(.result(let result), _): .value(Substitution.Value(result.forms[0].expression))
        case .answered(.divisionByZero, _), .answered(.tooLarge, _), .answered(.failed, _), .refused, .stopped, .empty:
            .failed
        case .waiting, .waitingForInput: .waiting
        }
    }
}

/// What a definition gives the lines below it.
private enum Given {
    case value(Substitution.Value)
    /// The line has no value yet.
    case waiting
    /// The line was refused, or its answer is not a value.
    case failed
}
