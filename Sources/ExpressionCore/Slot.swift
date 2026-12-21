/// A place in a template that holds a row of nodes, such as a fraction's
/// numerator, or the whole of a line.
///
/// An empty slot holds no nodes. A slot a template may leave out, such as a
/// root's index, is `nil` in that template when it is absent, which is not
/// the same as present and empty: a root with no index is a square root, and
/// a root with an empty index waits for one to be typed. Emptiness is not a
/// kind of node, so no row can hold an empty slot beside something else.
public struct Slot: Hashable, Sendable {
    /// The slot's row, in reading order.
    public var nodes: [Node]

    public init(_ nodes: [Node] = []) {
        self.nodes = nodes
    }
}
