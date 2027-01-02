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
    /// `replacement` is what goes in place of the name for a badge that asks
    /// for it (`Offer.replacing`), and is the last of the line's arguments.
    ///
    /// Refused as `notOffered` when the selection is not a run of the line,
    /// `offer` is not among the badges offered on it (`Line.offers(for:)`) and does not
    /// solve it for others of its letters (`LetterChoice`), or
    /// `replacement` is given and not asked for, or the reverse, and as
    /// `notWritten` when its meaning cannot be written as a tree.
    public func operating(
        _ offer: Offer, replacement: Structure? = nil, on selection: Selection, in source: LineID
    ) throws(ChangeRefusal) -> Change {
        guard let (section, index) = place(of: source) else { throw .noSuchLine(source) }
        let line = sections[section].lines[index]
        guard let level = line.expression.path(from: selection, with: line.names).first, let meaning = level.meaning,
            line.isOffered(offer, on: level), (offer.replacing == nil) == (replacement == nil)
        else { throw .notOffered }
        let tree: ExpressionTree
        do {
            tree = try ExpressionTree(writing: meaning, ids: IdentitySource())
        } catch {
            throw .notWritten(error)
        }
        let below = sections[section].lines[(index + 1)...].prefix { $0.origin?.source == source }.count
        let arguments = offer.arguments + (replacement.map { [$0] } ?? [])
        return .insertLine(
            tree, origin: Origin(operation: offer.operation, arguments: arguments, source: source),
            section: sections[section].id, index: index + 1 + below)
    }
}
