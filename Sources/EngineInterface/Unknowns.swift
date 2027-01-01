import ExpressionCore
import Operations

/// What Solve is asked to find: one name, two or more together, or a matrix of a
/// size. In a request it is the operation's one argument: `"x"`, `["list","x","y"]`
/// or `["matrix-of","X",2,2]`, its rows and then its columns.
public enum Unknowns: Hashable, Sendable {
    /// One or more, each once, in the order an answer gives them in.
    case names([Name])
    case matrix(Name, rows: Int, columns: Int)

    /// What the argument asks for, or `nil` for one that asks for nothing: a list of
    /// anything but names or with one twice, or a matrix larger than a line may hold.
    public init?(_ argument: Structure) {
        switch argument {
        case .name(let name): self = .names([name])
        case .operation(.list, let items):
            let names = items.compactMap { if case .name(let name) = $0 { name } else { nil } }
            guard names.count == items.count, Set(names).count == names.count else { return nil }
            self = .names(names)
        case .operation(.matrixOf, let parts):
            guard case .name(let name) = parts[0], let rows = parts[1].count(to: MatrixCells.maximumRows),
                let columns = parts[2].count(to: MatrixCells.maximumColumns)
            else { return nil }
            self = .matrix(name, rows: rows, columns: columns)
        default: return nil
        }
    }

    public var names: [Name] {
        switch self {
        case .names(let names): names
        case .matrix(let name, _, _): [name]
        }
    }
}

extension EngineRequest {
    /// What Solve is asked to find, or `nil` for any other operation.
    public var unknowns: Unknowns? {
        operation == .solve && arguments.count == 1 ? Unknowns(arguments[0]) : nil
    }

    /// The letters of an equation other than what it is solved for, each once, in the
    /// order they first appear: what an answer to it may turn on. None for any other
    /// operation.
    public var letters: [Name] {
        guard let asked = unknowns?.names else { return [] }
        return expression.freeNames.filter { !asked.contains($0) }
    }
}

extension Structure {
    /// The whole number this is, from 1 to `most`.
    func count(to most: Int) -> Int? {
        guard case .whole(let number) = self, !number.isNegative, number.digits.count <= 6,
            let count = Int(number.digits), (1...most).contains(count)
        else { return nil }
        return count
    }
}
