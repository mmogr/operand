/// What an empty slot is likely to hold, offered in the keypad's context row
/// while the cursor is in that slot: an atom that a tap types there, through
/// `Edit.insert`, and the text its chip shows.
///
/// The text is the atom as the line draws it: a digit, a name, or the sign
/// of a constant. Layout keeps its own copy of that text, as it draws a
/// name in italic and a constant upright, and `LineSuggestionTests` holds
/// the two to the same text.
public struct SlotSuggestion: Hashable, Sendable {
    public let atom: Atom
    public let text: String

    /// The edit a tap on the suggestion makes at the cursor.
    public var edit: Edit { .insert(atom) }

    static func digit(_ value: Int) -> SlotSuggestion {
        SlotSuggestion(atom: .digit(Digit(value)!), text: String(value))
    }

    static func name(_ name: Name) -> SlotSuggestion {
        SlotSuggestion(atom: .name(name), text: name.text)
    }

    static let infinity = SlotSuggestion(atom: .constant(.infinity), text: "∞")
}

/// What the context row offers for one slot of one kind of template.
enum SlotOffer: Equatable {
    /// These atoms, in this order.
    case atoms([SlotSuggestion])
    /// A variable's name: each name in the line, those in the template's
    /// own slots first and then the rest in reading order, each once; or
    /// `x` when the line holds no name.
    case variableName
}

extension SlotOffer {
    /// The offers, by the kind of the template and the role of its slot.
    /// Only the integral and the derivative have any. A sum's, a product's
    /// and a limit's slots share these roles and offer nothing: their
    /// variables and limits are conventionally other letters and values.
    static let table: [KindTag: [SlotRole: SlotOffer]] = [
        .integral: [.variable: .variableName, .lowerLimit: limits, .upperLimit: limits],
        .derivative: [.variable: .variableName],
    ]

    /// A limit of integration: 0, 1 or ∞.
    static let limits = SlotOffer.atoms([.digit(0), .digit(1), .infinity])

    /// The name offered when the line holds none.
    static let defaultVariable = Name("x")!
}

extension ExpressionTree {
    /// What fits the slot `cursor` is in: nothing unless the slot is a
    /// template's, is empty, and its kind and role have an offer in
    /// `SlotOffer.table`.
    public func suggestions(at cursor: Cursor) -> [SlotSuggestion] {
        guard case .slot(let role, let id) = cursor.slot, slot(cursor.slot)?.nodes.isEmpty == true,
            let location = location(of: id), let template = node(at: location),
            let offer = SlotOffer.table[template.kind.parts.tag]?[role]
        else { return [] }
        switch offer {
        case .atoms(let atoms): return atoms
        case .variableName:
            let names = names(firstIn: template)
            return (names.isEmpty ? [SlotOffer.defaultVariable] : names).map(SlotSuggestion.name)
        }
    }

    /// Each name in the tree once: those under `template` in reading
    /// order, then the rest in reading order.
    private func names(firstIn template: Node) -> [Name] {
        var names: [Name] = []
        let visit = { (node: Node, _: SlotReference, _: Int) in
            if case .name(let name) = node.kind, !names.contains(name) { names.append(name) }
        }
        for (role, slot) in template.kind.slots { slot.walk(in: .slot(role, template: template.id), visit) }
        root.walk(in: .root, visit)
        return names
    }
}
