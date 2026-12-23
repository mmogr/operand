import ExpressionCore

/// What a structure uses and how large it is: the names free in it, each
/// once, in the order they first appear, read as `Substitution` reads them;
/// and its count of nodes and its depth, as the encoded form counts them.
/// It is walked with a list of its own, so a structure at the bounds is
/// walked on a small stack.
struct Measure {
    let free: [Name]
    /// The functions it applies, each once, in the order they first appear.
    let functions: [Name]
    let nodes: Int
    let depth: Int

    init(_ structure: Structure) {
        var free: [Name] = []
        var functions: [Name] = []
        var seen: Set<Name> = []
        var nodes = 0
        var deepest = 0
        var pending = [Part(structure: structure, bound: [], depth: 1)]
        while let part = pending.popLast() {
            let (structure, bound, depth) = (part.structure, part.bound, part.depth)
            nodes += 1
            deepest = max(deepest, depth)
            switch structure {
            case .name(let name):
                if !bound.contains(name), seen.insert(name).inserted { free.append(name) }
            case .whole, .decimal, .constant: break
            case .function(let name, let arguments):
                if !functions.contains(name) { functions.append(name) }
                pending += arguments.reversed().map { Part(structure: $0, bound: bound, depth: depth + 1) }
            case .matrix(let rows):
                pending += rows.joined().reversed().map { Part(structure: $0, bound: bound, depth: depth + 2) }
            case .operation(let head, let children):
                let binds = Self.binds(head, children.count) && Self.variable(head, children) != nil
                for (index, child) in children.enumerated().reversed() {
                    if binds, index == 1 {
                        // The variable a template binds is no occurrence of it.
                        nodes += 1
                    } else {
                        let inner = index == 0 ? Self.bound(head, children, within: bound) : bound
                        pending.append(Part(structure: child, bound: inner, depth: depth + 1))
                    }
                }
            }
        }
        self.free = free
        self.functions = functions
        self.nodes = nodes
        depth = deepest
    }

    /// A part of the structure still to walk, with the names bound around
    /// it and its depth.
    private struct Part {
        let structure: Structure
        let bound: Set<Name>
        let depth: Int
    }

    /// The name a template of `head` takes as its variable, second among
    /// its children: an integral's, a sum's, a product's, a limit's or a
    /// derivative's.
    static func variable(_ head: Head, _ children: [Structure]) -> Name? {
        guard [.integral, .sum, .product, .derivative].contains(head) || head.isLimit, children.count > 1,
            case .name(let name) = children[1]
        else { return nil }
        return name
    }

    /// The names bound in the first child of a template of `head`: those
    /// bound around it, and its own variable if it binds one.
    static func bound(_ head: Head, _ children: [Structure], within bound: Set<Name>) -> Set<Name> {
        guard binds(head, children.count), let variable = variable(head, children) else { return bound }
        return bound.union([variable])
    }

    /// Whether a template of `head` with `count` children binds its
    /// variable in its body, its first child: a definite integral, a sum, a
    /// product and a limit do.
    static func binds(_ head: Head, _ count: Int) -> Bool {
        head == .sum || head == .product || head.isLimit || (head == .integral && count == 4)
    }
}
