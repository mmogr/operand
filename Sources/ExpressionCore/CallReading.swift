/// Reading a call of a function defined above: its name and the brackets
/// after it, read as one operand, so `f(2)!` is a factorial of the call,
/// and `6 ÷ f(2)` divides by it.
extension TreeReader {
    /// The call at `index`, and the run it takes, when the name there is a
    /// function's; `nil` when it is not. A function's name with no brackets
    /// after it is refused: it stands for no value.
    ///
    /// The power key raises the brackets alone, so `f(2)²` is held as `f`
    /// and `(2)²`. It is drawn as, and is read as, the square of the call,
    /// and `(2)²` is then no part of what the line means. A power that holds
    /// more than the brackets, as `(2)!` or `(2)²`, is drawn with brackets
    /// around it and is refused: whether the call is all that is raised, or
    /// what it is given is, could be meant either way.
    ///
    /// The brackets and the power are templates, read before this row, so a
    /// call inside a call is read by no call to this from itself.
    func call(
        in part: ArraySlice<RowToken>, at index: Int, of slot: SlotReference
    ) throws(ReadingRefusal) -> (built: Built, place: Selection)? {
        guard case .name(let name) = part[index].kind,
            case .function(let parameters) = names.meaning(of: name, in: slot)
        else { return nil }
        let lower = part[index].range.lowerBound
        guard index + 1 < part.endIndex, case .template(let node) = part[index + 1].kind,
            case .brackets = node.drawnFirst.kind
        else { throw ReadingRefusal(.functionWithoutArguments, Selection(slot: slot, range: part[index].range)) }
        let held = Selection(slot: slot, range: part[index + 1].range)
        guard let brackets = node.bracketsOrTheirPower else { throw ReadingRefusal(.powerInsideACall, held) }
        let place = Selection(slot: slot, range: lower..<held.range.upperBound)
        let contents = SlotReference.slot(.contents, template: brackets.id)
        _ = try read(node, at: held)
        let arguments = try self.arguments(of: brackets)
        guard arguments.count == parameters else { throw ReadingRefusal(.wrongArgumentCount, held) }
        var built = try Built.function(name, arguments, at: place)
        if let exponent = exponents[node.id] {
            built = try Built.operation(.pow, [built, exponent], at: place)
            forget([held])
            let base = Selection(slot: .slot(.base, template: node.id), range: 0..<1)
            forget(list: contents, of: arguments.count, in: base)
        } else {
            forget(list: contents, of: arguments.count, in: held)
        }
        calls.append(place)
        return (built, place)
    }

    /// What `brackets`, already read, give the function before them: an
    /// expression for each item, and no equation, which only a tuple holds.
    private func arguments(of brackets: Node) throws(ReadingRefusal) -> [Built] {
        let items = arguments[brackets.id] ?? []
        guard items.contains(where: { if case .operation(.equation, _) = $0.structure { true } else { false } }),
            case .brackets(let held) = brackets.kind, let equals = held.nodes.firstIndex(where: { $0.kind == .equals })
        else { return items }
        let contents = SlotReference.slot(.contents, template: brackets.id)
        throw ReadingRefusal(.relationInsideASlot, Selection(slot: contents, range: equals..<equals + 1))
    }

    /// Refuses `token`, brackets or a power of them, straight after `name`,
    /// unless the name is a value for them to multiply: one a definition
    /// gives, a parameter, or a template's own variable. A parameter or a
    /// variable spelt as a function is spelt is refused too: a product where
    /// the function was meant would be a wrong answer.
    func checkBrackets(
        _ token: RowToken, after name: Name, at place: Selection
    ) throws(ReadingRefusal) {
        guard case .template(let node) = token.kind, let brackets = node.bracketsDrawnFirst else { return }
        guard names.meaning(of: name, in: place.slot) != nil else { throw ReadingRefusal(.nameBeforeBrackets, place) }
        if case .brackets(let held) = brackets.kind, held.nodes.contains(where: { $0.kind == .comma }) {
            throw ReadingRefusal(.valueBeforeArguments, place)
        }
        if names.isVariableSpeltAsAFunction(name, in: place.slot) {
            throw ReadingRefusal(.variableSpeltAsAFunction, place)
        }
    }

    /// Refuses a function template that names a function defined above when
    /// it gives it another count of arguments, or stands where the name is
    /// a variable.
    func checkCall(_ name: Name, arguments: Int, at place: Selection) throws(ReadingRefusal) {
        if names.isVariableSpeltAsAFunction(name, in: place.slot) {
            throw ReadingRefusal(.variableSpeltAsAFunction, place)
        }
        if case .function(let parameters) = names.meaning(of: name, in: place.slot), parameters != arguments {
            throw ReadingRefusal(.wrongArgumentCount, place)
        }
    }
}

extension Node {
    /// The brackets this node is, or that it is a power of and draws first
    /// with none drawn around them.
    fileprivate var bracketsOrTheirPower: Node? {
        switch kind {
        case .brackets: return self
        case .power(let base, _):
            guard base.nodes.count == 1, case .brackets = base.nodes[0].kind else { return nil }
            return base.nodes[0]
        default: return nil
        }
    }

    /// The brackets this node is, or that it is a power of, or a power of a
    /// power of, and so on down.
    fileprivate var bracketsDrawnFirst: Node? {
        var node = self
        while case .power(let base, _) = node.kind, base.nodes.count == 1 { node = base.nodes[0] }
        return node.bracketsOrTheirPower
    }
}
