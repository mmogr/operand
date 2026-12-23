import ExpressionCore

/// A line's structure with each name a definition above gives a value
/// replaced by that value.
///
/// Names are lexical. The variable of a definite integral, a sum, a product
/// or a limit is bound in its body, as `Operations` reads it for a badge,
/// so a definition of the same name does not reach into that body. A value
/// that holds a name a template around it binds would be captured by it,
/// and is refused rather than read either way. The variable of a derivative
/// or an indefinite integral is the variable of the result, and is refused
/// when a definition above defines it, as a value or a function. A value that holds a name
/// defined after the value's own definition is refused, since the name is
/// symbolic in the value and has a value in the line. The result is held to the
/// structure's bounds as it is built, so a chain of definitions cannot
/// build one past them.
///
/// A call of a function a definition above gives is replaced by the
/// function's body with what the call gives in place of its parameters
/// (`Function`). What it gives is replaced first, where the call stands,
/// and what is put in is not read again.
struct Substitution {
    let values: [Name: Value]
    let functions: [Name: Function]
    /// Every name defined above the line, with a value or not.
    let defined: Set<Name>
    /// Whether the variable of a derivative or an indefinite integral
    /// captures as a bound one does: it does in a function's body, where
    /// what a parameter is given is no function of that variable.
    private let capturesEveryVariable: Bool
    /// The parameters of the definition being read, which are other names
    /// than any defined above.
    private var parameters: Set<Name> = []
    /// The count of nodes built so far.
    private var count = 0

    init(values: [Name: Value], functions: [Name: Function], defined: Set<Name>) {
        self.values = values
        self.functions = functions
        self.defined = defined
        capturesEveryVariable = false
    }

    /// The replacement of a function's parameters by what `given` holds.
    init(parameters given: [Name: Value]) {
        values = given
        functions = [:]
        defined = []
        capturesEveryVariable = true
    }

    /// A definition's value, with what replacing a name by it costs.
    struct Value {
        let structure: Structure
        let measure: Measure
        let free: Set<Name>

        init(_ structure: Structure) {
            self.structure = structure
            measure = Measure(structure)
            free = Set(measure.free)
        }
    }

    /// `structure` with the values replaced, or why it cannot be. The names
    /// in `parameters` are the line's own, and are left as they are.
    mutating func apply(
        to structure: Structure, parameters: Set<Name> = []
    ) throws(LineError) -> Structure {
        self.parameters = parameters
        return try rewrite(structure, bound: parameters, depth: 1)
    }

    private mutating func rewrite(_ structure: Structure, bound: Set<Name>, depth: Int) throws(LineError) -> Structure {
        count += 1
        guard count <= Structure.maximumNodes, depth <= Structure.maximumDepth else { throw .tooLarge }
        switch structure {
        case .whole, .decimal, .constant: return structure
        case .name(let name): return try replace(name, bound: bound, depth: depth)
        case .function(let name, let arguments):
            var rewritten: [Structure] = []
            for argument in arguments { rewritten.append(try rewrite(argument, bound: bound, depth: depth + 1)) }
            guard let function = functions[name] else { return .function(name, rewritten) }
            return try call(function, name, with: rewritten, bound: bound, depth: depth)
        case .matrix(let rows):
            var rewritten: [[Structure]] = []
            for row in rows {
                var entries: [Structure] = []
                for entry in row { entries.append(try rewrite(entry, bound: bound, depth: depth + 2)) }
                rewritten.append(entries)
            }
            return .matrix(rewritten)
        case .operation(let head, let children): return try rewrite(head, children, bound: bound, depth: depth)
        }
    }

    /// The value of `name`, if it has one and no template around binds it.
    private mutating func replace(_ name: Name, bound: Set<Name>, depth: Int) throws(LineError) -> Structure {
        guard !bound.contains(name), let value = values[name] else { return .name(name) }
        try check(value.free, of: name, bound: bound)
        return try take(value.structure, value.measure, depth: depth)
    }

    /// The body of `function`, called `name`, with `arguments` in place of
    /// its parameters. An argument that is the parameter itself changes
    /// nothing.
    private mutating func call(
        _ function: Function, _ name: Name, with arguments: [Structure], bound: Set<Name>, depth: Int
    ) throws(LineError) -> Structure {
        guard arguments.count == function.parameters.count else { throw .functionNotDefined(name) }
        try check(function.free, of: name, bound: bound)
        var given: [Name: Value] = [:]
        for (parameter, argument) in zip(function.parameters, arguments) where argument != .name(parameter) {
            given[parameter] = Value(argument)
        }
        var inner = Substitution(parameters: given)
        let body: Structure
        do {
            body = try inner.apply(to: function.body)
        } catch .variableIsDefined(let parameter) {
            throw .parameterIsVariable(parameter, function: name)
        } catch .captured(let parameter, let variable) {
            throw .argumentCaptured(parameter: parameter, function: name, variable: variable)
        }
        return try take(body, Measure(body), depth: depth)
    }

    /// Refuses what `name` gives, which holds the names `free`, where a
    /// template around it would capture one, or one has a value it did not
    /// have at the definition of `name`.
    private func check(_ free: Set<Name>, of name: Name, bound: Set<Name>) throws(LineError) {
        let free = free.sorted { $0.text < $1.text }
        if let captured = free.first(where: bound.contains) {
            guard parameters.contains(captured) else { throw .captured(name, variable: captured) }
            throw .capturedByParameter(name, parameter: captured)
        }
        // A name defined before the definition of `name` was replaced in
        // it, so one left was defined after it.
        if let later = free.first(where: defined.contains) { throw .definedBelow(name, uses: later) }
    }

    /// `structure` in place of one node, once it is held to the bounds.
    private mutating func take(
        _ structure: Structure, _ measure: Measure, depth: Int
    ) throws(LineError) -> Structure {
        count += measure.nodes - 1
        guard count <= Structure.maximumNodes, depth + measure.depth - 1 <= Structure.maximumDepth else {
            throw .tooLarge
        }
        return structure
    }

    /// An operation's children rewritten, a template's variable kept as it
    /// is.
    private mutating func rewrite(
        _ head: Head, _ children: [Structure], bound: Set<Name>, depth: Int
    ) throws(LineError) -> Structure {
        let variable = Measure.variable(head, children)
        if let variable, !Measure.binds(head, children.count), !parameters.contains(variable),
            values[variable] != nil || functions[variable] != nil
        {
            throw .variableIsDefined(variable)
        }
        var rewritten: [Structure] = []
        for (index, child) in children.enumerated() {
            if index == 1, variable != nil {
                count += 1
                rewritten.append(child)
            } else {
                var inner = index == 0 ? Measure.bound(head, children, within: bound) : bound
                if index == 0, capturesEveryVariable, let variable { inner.insert(variable) }
                rewritten.append(try rewrite(child, bound: inner, depth: depth + 1))
            }
        }
        return .operation(head, rewritten)
    }
}
