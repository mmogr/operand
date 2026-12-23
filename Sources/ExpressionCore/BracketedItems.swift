extension ExpressionTree {
    /// The brackets the line is, as `(1, 2)`, or is after `:=`, as
    /// `p := (1, 2)`; `nil` for any other line.
    public var brackets: Node? {
        guard let last = root.nodes.last, case .brackets = last.kind,
            root.nodes.count == 1 || root.nodes[root.nodes.count - 2].kind == .defines
        else { return nil }
        return last
    }

    /// The items of `brackets`, as the coordinates of `(1, 2)`: the nodes
    /// between its commas. None when an item holds nothing.
    public var bracketedItems: [ArraySlice<Node>] {
        guard case .brackets(let held) = brackets?.kind else { return [] }
        let items = held.nodes.split(omittingEmptySubsequences: false) { $0.kind == .comma }
        return items.contains(where: \.isEmpty) ? [] : items
    }

    /// The whole line, spoken, with "approximately" before each of its
    /// `bracketedItems` that starts with a node of `rounded`.
    public func spokenForm(rounded: Set<NodeID>, in language: SpokenLanguage = .english) -> String {
        let items = bracketedItems
        guard items.contains(where: { rounded.contains($0[$0.startIndex].id) }) else { return spokenForm(in: language) }
        let speaker = Speaker(language: language)
        let spoken = items.map { item in
            let value = speaker.speak(Slot(Array(item)))
            return rounded.contains(item[item.startIndex].id) ? speaker.say(.approximately, value) : value
        }
        let pair = speaker.bracketed(speaker.list(spoken))
        guard root.nodes.count > 1 else { return pair.text }
        return speaker.say(.definition, speaker.speak(Slot(Array(root.nodes.dropLast(2)))), pair).text
    }
}
