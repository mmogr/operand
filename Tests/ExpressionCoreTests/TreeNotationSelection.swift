import TestSupport

@testable import ExpressionCore

// Both are among what the tests share, and are named here for the whole of
// these tests.
typealias TreeNotation = TestSupport.TreeNotation
typealias SeededGenerator = TestSupport.SeededGenerator

extension TreeNotation {
    /// The tree `text` writes and the selection it marks with `{` and `}`,
    /// both in one slot, with identities counted from 1. The marks make no
    /// nodes, so reading the text with a cursor at either mark gives the
    /// same identities, and the two cursors give the run.
    static func selection(_ text: String) throws -> (tree: ExpressionTree, selection: Selection) {
        let start = text.replacing("{", with: "|").replacing("}", with: "")
        let end = text.replacing("{", with: "").replacing("}", with: "|")
        let (tree, first) = try place(start)
        let (_, last) = try place(end)
        guard first.slot == last.slot, first.offset <= last.offset else {
            throw NotationError(text: text, position: 0)
        }
        return (tree, Selection(slot: first.slot, range: first.offset..<last.offset))
    }
}
