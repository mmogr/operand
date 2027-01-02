import ExpressionCore

/// What the axes of a graph are.
extension GraphModel {
    /// The name the horizontal axis has when no curve is over another.
    nonisolated static let usualName = name("x")
    /// The name the vertical axis has.
    nonisolated static let upwardName = name("y")

    nonisolated private static func name(_ text: String) -> Name {
        guard let name = Name(text) else { preconditionFailure("\(text) is a name") }
        return name
    }

    /// The names the curves drawn are over, each once, in the curves' order:
    /// what the horizontal axis is.
    var namesAcross: [Name] {
        curves.compactMap { planes.drawn[$0.id] == nil ? drawn[$0.id]?.variable : Self.usualName }.reduce(into: []) {
            if !$0.contains($1) { $0.append($1) }
        }
    }
}
