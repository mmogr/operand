import ExpressionCore
import Operations

/// What a tap on an operation's badge changes (docs/spec.md, Select, then
/// act): a new line beneath the line the selection is in, holding what the
/// selection means and made by the operation, which asks the engine for it
/// (`Working`). The line acted on is left as it was.
extension Worksheet {
    /// The change a tap on `offer` makes, with `selection` selected in the
    /// line `source`, for `History.applying(_:gesture:)` to make one step of.
    ///
    /// The new line holds the selection's meaning, as the whole line's
    /// reading gives it (`SelectionLevel.meaning`), written as a tree, so
    /// the term `3y` of `2x − 3y` is a line that means −3 times y. It goes
    /// beneath the
    /// source and beneath the lines operations made from the source that
    /// follow it there, so badges tapped one after another give lines in
    /// the order they were tapped.
    ///
    /// Refused as `notOffered` when the selection is not a run of the line
    /// or `offer` is not among the badges the table offers on it, and as
    /// `notWritten` when its meaning cannot be written as a tree.
    public func operating(_ offer: Offer, on selection: Selection, in source: LineID) throws(ChangeRefusal) -> Change {
        guard let (section, index) = place(of: source) else { throw .noSuchLine(source) }
        let line = sections[section].lines[index]
        guard let level = line.expression.path(from: selection).first, let meaning = level.meaning,
            OperationTable.offers(for: level).contains(offer)
        else { throw .notOffered }
        let tree: ExpressionTree
        do {
            tree = try ExpressionTree(writing: meaning, ids: IdentitySource())
        } catch {
            throw .notWritten(error)
        }
        let below = sections[section].lines[(index + 1)...].prefix { $0.origin?.source == source }.count
        return .insertLine(
            tree, origin: Origin(operation: offer.operation, arguments: offer.arguments, source: source),
            section: sections[section].id, index: index + 1 + below)
    }
}
