/// The letter a result shows any whole number by. A family of solutions, as
/// `x = kπ`, holds the constant `Constant.wholeNumber`, which is no name;
/// where the result is shown, the constant is written as the first letter
/// of `candidates` that the worksheet does not use, so it is never taken
/// for a name of the worksheet's, and the sentence beside the result names
/// the same letter.
extension Name {
    /// k, n, m and j, as they are conventionally written, then the rest of
    /// the lower-case Latin letters in order.
    static let wholeNumberCandidates: [Name] =
        ["k", "n", "m", "j"].compactMap(Name.init)
        + "abcdefghilopqrstuvwxyz".compactMap { Name(String($0)) }

    /// The letters for the numbers an answer leaves free, and for the whole numbers of one
    /// that can have more than one: those they are written with by hand, then the
    /// others, less e and i, which read as numbers.
    private static let freeCandidates = letters("tsruvwpqabcdfghjklmnoxyz")
    private static let countedCandidates = letters("kmnjpqrabcdfghlostuvwxyz")

    private static func letters(_ first: String) -> [Name] {
        (first + "ABCDEFGHIJKLMNOPQRSTUVWXYZ").compactMap { Name(String($0)) }
    }

    /// A letter for each of `free` numbers and of `whole` ones, none twice and none among
    /// `used`, or `nil` where there are not so many.
    public static func forNumbers(free: Int, whole: Int, avoiding used: Set<Name>) -> (free: [Name], whole: [Name])? {
        let frees = Array(freeCandidates.lazy.filter { !used.contains($0) }.prefix(free))
        let wholes = Array(
            countedCandidates.lazy.filter { !used.contains($0) && !frees.contains($0) }.prefix(whole))
        return frees.count == free && wholes.count == whole ? (frees, wholes) : nil
    }

    /// The first candidate not among `used`; `k` when every one is used.
    public static func wholeNumber(avoiding used: Set<Name>) -> Name {
        wholeNumberCandidates.first { !used.contains($0) } ?? wholeNumberCandidates[0]
    }
}

extension Structure {
    /// Whether the structure holds the constant for any whole number.
    public var holdsWholeNumber: Bool {
        var pending = [self]
        while let part = pending.popLast() {
            switch part {
            case .constant(.wholeNumber): return true
            case .whole, .decimal, .name, .constant: break
            case .operation(_, let children), .function(_, let children): pending += children
            case .matrix(let rows): pending += rows.joined()
            }
        }
        return false
    }

    /// Every name in the structure, a function's and a template's own
    /// variable among them.
    public var names: Set<Name> {
        var names: Set<Name> = []
        var pending = [self]
        while let part = pending.popLast() {
            switch part {
            case .name(let name): names.insert(name)
            case .whole, .decimal, .constant: break
            case .operation(_, let children): pending += children
            case .function(let name, let arguments):
                names.insert(name)
                pending += arguments
            case .matrix(let rows): pending += rows.joined()
            }
        }
        return names
    }

    /// The structure with the name `name` in place of each constant for any
    /// whole number: how a result that holds one is shown. It is for
    /// showing alone; what is saved, and what is sent to the engine, keeps
    /// the constant.
    public func naming(wholeNumber name: Name) -> Structure {
        switch self {
        case .constant(.wholeNumber): .name(name)
        case .whole, .decimal, .name, .constant: self
        case .operation(let head, let children): .operation(head, children.map { $0.naming(wholeNumber: name) })
        case .function(let function, let arguments):
            .function(function, arguments.map { $0.naming(wholeNumber: name) })
        case .matrix(let rows): .matrix(rows.map { $0.map { $0.naming(wholeNumber: name) } })
        }
    }
}

extension ExpressionTree {
    /// Every name in the tree, a function's among them.
    public var names: Set<Name> {
        var names: Set<Name> = []
        root.walk(in: .root) { node, _, _ in
            switch node.kind {
            case .name(let name), .function(let name, _): names.insert(name)
            default: break
            }
        }
        return names
    }
}
