import ExpressionCore

extension Line {
    /// What the line says where an answer would be, when it has none: why it has
    /// none (`LineState.sentence`), or what its `=` means; `nil` when it says
    /// nothing.
    public var sentence: String? { state.sentence ?? meaningOfItsSign }

    /// "defines f" or "equation", for a line typed as `f(x) = …`, which is drawn
    /// the same for both. Why a line is refused goes before it, and a line that
    /// waits for a name says it already, as it has no answer to come.
    private var meaningOfItsSign: String? {
        switch state {
        case .asTyped, .waitingForInput: break
        case .empty, .waiting, .answered, .refused, .stopped: return nil
        }
        guard origin == nil, let function = expression.definableFunction, let place = expression.firstRelation else {
            return nil
        }
        switch expression.root.nodes[place].kind {
        case .defines: return "defines \(function.text)"
        case .equals: return "equation"
        default: return nil
        }
    }
}
