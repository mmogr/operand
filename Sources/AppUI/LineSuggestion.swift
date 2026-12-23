import ExpressionCore

/// What the context row offers with nothing selected: the suggestions for
/// the slot the cursor is in, as `ExpressionTree.suggestions(at:)`
/// gives them, and a tap on one types it there as its key would.
extension Line {
    /// The suggestions for the cursor's slot; none while a selection's path
    /// fills the context row.
    public var suggestions: [SlotSuggestion] {
        selection == nil ? tree.suggestions(at: cursor) : []
    }

    /// Types `suggestion` at the cursor, if it is one the line offers.
    public mutating func choose(_ suggestion: SlotSuggestion) {
        guard suggestions.contains(suggestion) else { return }
        for edit in suggestion.edits { press(.edit(edit)) }
    }
}
