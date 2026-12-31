/// What makes a tree malformed.
///
/// The types rule out these malformed shapes: a digit outside 0 to 9 and a
/// name outside its alphabet cannot be made, each kind carries exactly its
/// own slots, and an integral has both limits or none. What the types
/// cannot hold is checked here: every identity is in range and on one node
/// only, and the tree is within its bounds.
///
/// Well formed says nothing about whether a row reads as maths: `1 +`,
/// `1..2`, and `x + 1` as an integral's variable are all well formed, since
/// a row part way through being typed must be a tree. Whether a tree reads
/// as maths is a stricter question, which reading a row answers. A tree
/// promises only to be well formed.
public enum Malformation: Error, Hashable, Sendable {
    /// More than one node carries this identity.
    case repeatedIdentity(NodeID)
    /// An identity outside 1 to `NodeID.maximum`.
    case identityOutOfRange(NodeID)
    /// Templates nested more than `ExpressionTree.maximumDepth` deep.
    case tooDeep
    /// More than `ExpressionTree.maximumNodes` nodes, each cell of a matrix
    /// and each row of a system counted as one.
    case tooManyNodes
}

extension ExpressionTree {
    /// The most templates nested one inside another. A person rarely nests
    /// ten; the bound leaves room for an engine's result that nests deeper,
    /// and keeps every walk of a tree, reading and writing included, within
    /// the 512 KB stack of a secondary thread on a phone. `TreeBoundsTests`
    /// holds that on a thread of that size. On a Mac, in a debug build, the
    /// same test passed with the bound at 96 and overflowed at 128, so 32
    /// leaves a margin of three.
    public static let maximumDepth = 32

    /// The most nodes in a tree. An engine's result can be long, and a
    /// number of some thousands of digits is that many nodes, so the bound
    /// leaves room for several of them. Each cell of a matrix and each
    /// row of a system counts as a node too, since each takes bytes of its own in the encoded form.
    public static let maximumNodes = 10_000

    /// `nil` when the tree is well formed; otherwise the first thing wrong
    /// with it, in reading order. It walks the tree with a list of its own,
    /// not by calling itself, and stops at the first thing wrong, so a tree
    /// built far deeper than the bound is still checked without filling the
    /// stack.
    public var malformation: Malformation? {
        root.malformation(within: Self.maximumDepth, nodes: Self.maximumNodes)
    }
}

extension Slot {
    fileprivate func malformation(within depth: Int, nodes limit: Int) -> Malformation? {
        var seen = Set<NodeID>()
        var count = 0
        // Each entry is a slot's row still to visit, from its first node on,
        // and the slot's depth: 0 for the line's own slot.
        var pending: [(nodes: ArraySlice<Node>, depth: Int)] = [(nodes[...], 0)]
        while let (row, rowDepth) = pending.popLast() {
            guard let node = row.first else { continue }
            pending.append((row.dropFirst(), rowDepth))
            guard node.id.isInRange else { return .identityOutOfRange(node.id) }
            guard seen.insert(node.id).inserted else { return .repeatedIdentity(node.id) }
            let slots = node.kind.slots
            count += 1
            switch node.kind {
            case .matrix, .system: count += slots.count
            default: break
            }
            guard count <= limit else { return .tooManyNodes }
            guard slots.isEmpty || rowDepth < depth else { return .tooDeep }
            pending += slots.reversed().map { ($0.slot.nodes[...], rowDepth + 1) }
        }
        return nil
    }
}
