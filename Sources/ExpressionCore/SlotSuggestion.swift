/// What a slot is likely to hold, offered in the keypad's context row while
/// the cursor is in that slot: the edits a tap makes there, one after the
/// other, the text its chip shows, and what it is called aloud.
///
/// The text is what the edits type as the line draws it: a digit, a name, or
/// the sign of a constant. Layout keeps its own copy of that text, as it
/// draws a name in italic and a constant upright, and `LineSuggestionTests`
/// holds the two to the same text. A side of a limit shows its raised sign
/// after a box, which stands for the target.
public struct SlotSuggestion: Hashable, Sendable {
    public let edits: [Edit]
    public let text: String
    public let name: String

    init(_ edits: [Edit], text: String, name: String? = nil) {
        self.edits = edits
        self.text = text
        self.name = name ?? text
    }

    static func digit(_ value: Int) -> SlotSuggestion {
        SlotSuggestion([.insert(.digit(Digit(value)!))], text: String(value))
    }

    static func name(_ name: Name) -> SlotSuggestion {
        SlotSuggestion([.insert(.name(name))], text: name.text)
    }

    static let infinity = SlotSuggestion([.insert(.constant(.infinity))], text: "∞", name: "infinity")
    static let negativeInfinity = SlotSuggestion(
        [.insert(.minus), .insert(.constant(.infinity))], text: "−∞", name: "negative infinity")
    static let fromTheLeft = SlotSuggestion([.nameSide(.left)], text: "□⁻", name: "from the left")
    static let fromTheRight = SlotSuggestion([.nameSide(.right)], text: "□⁺", name: "from the right")
}

/// What the context row offers for one empty slot of one kind of template.
enum SlotOffer: Equatable {
    /// These, in this order, less the name the template's own variable is.
    case values([SlotSuggestion])
    /// A variable's name: each name in the line, those in the template's
    /// own slots first and then the rest in reading order, each once; or
    /// `x` when the line holds no name.
    case variableName
    /// The name of a sum's or a product's variable: each name in the
    /// template's own slots, then k and n, each once.
    case counterName
}

extension SlotOffer {
    /// The offers, by the kind of the template and the role of its slot.
    static let table: [KindTag: [SlotRole: SlotOffer]] = [
        .integral: [.variable: .variableName, .lowerLimit: limits, .upperLimit: limits],
        .derivative: [.variable: .variableName],
        .sum: counted,
        .product: counted,
        .limit: [.variable: .variableName, .target: targets],
    ]

    /// A limit of integration: 0, 1 or ∞.
    static let limits = SlotOffer.values([.digit(0), .digit(1), .infinity])

    /// A sum's and a product's slots: the variable, and limits of 0, 1, n
    /// or ∞.
    private static let counted: [SlotRole: SlotOffer] = [
        .variable: .counterName, .lowerLimit: countedLimits, .upperLimit: countedLimits,
    ]
    static let countedLimits = SlotOffer.values([.digit(0), .digit(1), .name(Name("n")!), .infinity])

    /// What a limit's variable approaches: 0, ∞ or −∞.
    static let targets = SlotOffer.values([.digit(0), .infinity, .negativeInfinity])

    /// The name offered when the line holds none.
    static let defaultVariable = Name("x")!

    /// The names a sum's or a product's variable is offered in any line.
    static let counters = [Name("k")!, Name("n")!]
}

extension ExpressionTree {
    /// What fits the slot `cursor` is in: for an empty slot of a template,
    /// what `SlotOffer.table` offers its kind and role; at the end of a
    /// limit's target that holds something, the sides it can be approached
    /// from; and nothing anywhere else.
    public func suggestions(at cursor: Cursor) -> [SlotSuggestion] {
        guard case .slot(let role, let id) = cursor.slot, let held = slot(cursor.slot),
            let location = location(of: id), let template = node(at: location)
        else { return [] }
        guard held.nodes.isEmpty else {
            return role == .target && takesASide(held, at: cursor) ? [.fromTheLeft, .fromTheRight] : []
        }
        switch SlotOffer.table[template.kind.parts.tag]?[role] {
        case nil: return []
        case .values(let values):
            let variable = template.kind.slots.first { $0.role == .variable }?.slot.nodes
            guard variable?.count == 1, case .name(let name) = variable?[0].kind else { return values }
            return values.filter { $0 != .name(name) }
        case .variableName:
            let names = names(firstIn: template) { root.walk(in: .root, $0) }
            return (names.isEmpty ? [SlotOffer.defaultVariable] : names).map(SlotSuggestion.name)
        case .counterName:
            let names = names(firstIn: template) { _ in }
            return (names + SlotOffer.counters.filter { !names.contains($0) }).map(SlotSuggestion.name)
        }
    }

    /// Whether a sign raised at `cursor` would name the side of the limit
    /// whose target is `target`: at its end, after an operand, where no side
    /// is named yet. ∞ and −∞ are each approached from one side only, so
    /// neither takes one.
    private func takesASide(_ target: Slot, at cursor: Cursor) -> Bool {
        guard cursor.offset == target.nodes.count, target.sidedTarget == nil,
            operand(before: cursor)?.range.isEmpty == false
        else { return false }
        return target.nodes.last?.kind != .constant(.infinity)
    }

    /// Each name once: those under `template` in reading order, then those
    /// `rest` walks.
    private func names(
        firstIn template: Node, then rest: ((Node, SlotReference, Int) -> Void) -> Void
    ) -> [Name] {
        var names: [Name] = []
        let visit = { (node: Node, _: SlotReference, _: Int) in
            if case .name(let name) = node.kind, !names.contains(name) { names.append(name) }
        }
        for (role, slot) in template.kind.slots { slot.walk(in: .slot(role, template: template.id), visit) }
        rest(visit)
        return names
    }
}
