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
/// when a definition above gives it a value. A value that holds a name
/// defined after the value's own definition is refused, since the name is
/// symbolic in the value and has a value in the line. The result is held to the
/// structure's bounds as it is built, so a chain of definitions cannot
/// build one past them.
struct Substitution {
    let values: [Name: Value]
    /// Every name defined above the line, with a value or not.
    let defined: Set<Name>
    /// The count of nodes built so far.
    private var count = 0

    init(values: [Name: Value], defined: Set<Name>) {
        self.values = values
        self.defined = defined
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

    /// `structure` with the values replaced, or why it cannot be.
    mutating func apply(to structure: Structure) throws(LineError) -> Structure {
        try rewrite(structure, bound: [], depth: 1)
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
            return .function(name, rewritten)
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
        if let captured = value.free.sorted(by: { $0.text < $1.text }).first(where: bound.contains) {
            throw .captured(name, variable: captured)
        }
        // A name defined before this value's own definition was replaced
        // in it, so one left was defined after it.
        if let later = value.free.sorted(by: { $0.text < $1.text }).first(where: defined.contains) {
            throw .definedBelow(name, uses: later)
        }
        count += value.measure.nodes - 1
        guard count <= Structure.maximumNodes, depth + value.measure.depth - 1 <= Structure.maximumDepth else {
            throw .tooLarge
        }
        return value.structure
    }

    /// An operation's children rewritten, a template's variable kept as it
    /// is.
    private mutating func rewrite(
        _ head: Head, _ children: [Structure], bound: Set<Name>, depth: Int
    ) throws(LineError) -> Structure {
        let variable = Measure.variable(head, children)
        if let variable, !Measure.binds(head, children.count), values[variable] != nil {
            throw .variableIsDefined(variable)
        }
        var rewritten: [Structure] = []
        for (index, child) in children.enumerated() {
            if index == 1, variable != nil {
                count += 1
                rewritten.append(child)
            } else {
                let inner = index == 0 ? Measure.bound(head, children, within: bound) : bound
                rewritten.append(try rewrite(child, bound: inner, depth: depth + 1))
            }
        }
        return .operation(head, rewritten)
    }
}
