/// What the definition above a line gives a name, which says how the name
/// is read straight before brackets: `f(2)` calls a function, and
/// `a(b + 1)` is a value times what the brackets hold.
public enum NameMeaning: Hashable, Sendable {
    case value
    case function(parameters: Int)
}

/// The meaning each name has at each place of a line: what the definitions
/// above the line give it, and in a line that is a definition, what the
/// line gives the name it defines, so a definition in terms of itself is
/// read as one. A definition's own parameter, and the variable of a
/// template in the slot the template takes it over, is a value there,
/// whatever a definition gives the same name elsewhere: it is another name,
/// spelt alike.
struct NamesInLine {
    private var meanings: [Name: NameMeaning]
    /// The names that are parameters or variables in each slot, where there
    /// are any.
    private var variables: [SlotReference: Set<Name>] = [:]

    init(_ tree: ExpressionTree, above: [Name: NameMeaning]) {
        meanings = above
        let row = tree.root.nodes
        var parameters: Set<Name> = []
        if let defines = row.firstIndex(where: { $0.kind == .defines }) {
            switch (row.first?.kind, defines) {
            case (.name(let name), 1): meanings[name] = .value
            case (.name(let name), 2):
                if case .brackets(let slot) = row[1].kind { parameters = define(name, over: slot) }
            case (.function(let name, let slot), 1): parameters = define(name, over: slot)
            default: break
            }
        }
        var pending = [(tree.root, SlotReference.root, parameters)]
        while let (slot, reference, around) = pending.popLast() {
            if !around.isEmpty { variables[reference] = around }
            for node in slot.nodes {
                let held = node.kind.slots
                var inner = around
                if let variable = held.first(where: { $0.role == .variable })?.slot.nodes, variable.count == 1,
                    case .name(let name) = variable[0].kind
                {
                    inner.insert(name)
                }
                pending += held.map {
                    let isBody = $0.role == .body || $0.role == .integrand
                    return ($0.slot, .slot($0.role, template: node.id), isBody ? inner : around)
                }
            }
        }
    }

    /// Gives `name` the meaning of a function of what `slot` lists, and
    /// gives the names listed.
    private mutating func define(_ name: Name, over slot: Slot) -> Set<Name> {
        meanings[name] = .function(parameters: slot.nodes.count { $0.kind == .comma } + 1)
        return Set(slot.nodes.compactMap { if case .name(let parameter) = $0.kind { parameter } else { nil } })
    }

    /// What `name` means in `slot`, or `nil` when it is no variable there
    /// and nothing defines it.
    func meaning(of name: Name, in slot: SlotReference) -> NameMeaning? {
        variables[slot]?.contains(name) == true ? .value : meanings[name]
    }

    /// Whether `name` is a parameter or a template's variable in `slot`, and
    /// a function where it is not.
    func isVariableSpeltAsAFunction(_ name: Name, in slot: SlotReference) -> Bool {
        guard case .function = meanings[name] else { return false }
        return variables[slot]?.contains(name) == true
    }
}

extension ExpressionTree {
    /// The name the line would define, whether or not the rest of it reads:
    /// a name left of its first `:=`, alone or before one pair of brackets.
    public var nameDefined: Name? {
        let row = root.nodes
        guard let defines = row.firstIndex(where: { $0.kind == .defines }), (1...2).contains(defines) else {
            return nil
        }
        switch (row[0].kind, defines == 2 ? row[1].kind : nil) {
        case (.name(let name), nil), (.name(let name), .brackets), (.function(let name, _), nil): return name
        default: return nil
        }
    }
}
