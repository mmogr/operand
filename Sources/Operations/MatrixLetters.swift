import ExpressionCore

/// The letters of an equation, or of a system, that stand for a matrix, each with the size
/// that the matrices beside it give it: X in `A·X = B`, where A is 2×3 and B is 2×2, is 3×2.
///
/// It is worked out by one rule and no list of forms. Every part of an equation is a number
/// or a matrix of some rows and columns, the letter's own among them, and three things say
/// that two counts are one: the terms of a sum, and the sides of an equation, are of one size;
/// each matrix of a product has as many columns as the next has rows; and a matrix with a
/// power has as many rows as columns. The letter has a size where those fix both its rows and
/// its columns. The same is asked with a number in its place, and it may be either where both
/// hold, as K may in `K·[1; 2] = [3; 6]`. Another letter is a number all the while.
struct MatrixLetters: Hashable, Sendable {
    /// What Solve can be asked for, for each letter that has a size: the matrix, and the letter
    /// where a number may be there too. The number is first where the equation has fewer entries
    /// than the matrix, as they then leave some of its own free.
    private(set) var arguments: [Name: [Structure]] = [:]
    /// The letters that fit as a matrix of more than one size, as X does in `A·X = 0`.
    private(set) var unfixed: Set<Name> = []

    /// `names` are those that can be found. Only a capital letter is taken for a matrix, as a
    /// small one beside a matrix is a number; and one of a single row and column is a number
    /// where that fits.
    init(among names: [Name], in meaning: Structure) {
        let equations: [Structure]
        switch meaning {
        case .operation(.equation, _): equations = [meaning]
        case .operation(.system, _): equations = meaning.equationsOfASystem ?? []
        default: return
        }
        guard meaning.holdsMatrix else { return }
        for name in names where name.isACapital {
            var counts = Counts(of: name, isNumber: false)
            var number = Counts(of: name, isNumber: true)
            guard equations.allSatisfy({ counts.hold($0) }) else { continue }
            guard let rows = counts.rows, let columns = counts.columns else {
                unfixed.insert(name)
                continue
            }
            let mayBeANumber = equations.allSatisfy { number.hold($0) }
            guard rows * columns > 1 || !mayBeANumber else { continue }
            let size = [rows, columns].compactMap { WholeNumber(digits: String($0)) }
            let matrix = Structure.operation(.matrixOf, [.name(name)] + size.map(Structure.whole))
            if !mayBeANumber {
                arguments[name] = [matrix]
            } else {
                arguments[name] = counts.entries < rows * columns ? [.name(name), matrix] : [matrix, .name(name)]
            }
        }
    }

    /// Whether each letter that has a size may be a number too.
    var mayAllBeNumbers: Bool { arguments.allSatisfy { $0.value.contains(.name($0.key)) } }

    /// Whether `names` can be found as numbers with no other letter taken for one that is
    /// sooner a matrix: X is in `A·X = a·B`, so what `a` is there is not asked.
    func leaveNoMatrix(beside names: [Name]) -> Bool {
        let sooner = arguments.filter { $0.value.first?.holdsMatrix == true }.keys
        return unfixed.union(sooner).isSubset(of: names)
    }
}

/// How many rows and columns the letter has, as far as what has been read says, or whether
/// what has been read fits with a number in its place.
private struct Counts {
    /// A count of rows or of columns: one that is known, or one of the letter's.
    private enum Count {
        case known(Int)
        case rows
        case columns
    }
    /// What a part of an equation is. The number 0 is nothing beside a matrix, as the engine
    /// has it.
    private enum Size {
        case number
        case zero
        case matrix(Count, Count)

        var isMatrix: Bool { if case .matrix = self { true } else { false } }
    }

    private let name: Name
    private let isNumber: Bool
    /// The size of each equation read.
    private var sizes: [Size] = []
    private(set) var rows: Int?
    private(set) var columns: Int?
    private var isSquare = false

    init(of name: Name, isNumber: Bool) { (self.name, self.isNumber) = (name, isNumber) }

    /// How many entries the equations read have together, each an equation of numbers.
    var entries: Int {
        func number(_ count: Count) -> Int {
            switch count {
            case .known(let count): count
            case .rows: rows ?? 0
            case .columns: columns ?? 0
            }
        }
        return sizes.map { if case .matrix(let rows, let columns) = $0 { number(rows) * number(columns) } else { 1 } }
            .reduce(0, +)
    }

    /// Takes what an equation says; `false` where it cannot be.
    mutating func hold(_ equation: Structure) -> Bool {
        guard case .operation(.equation, let sides) = equation, let size = one(of: sides) else { return false }
        sizes.append(size)
        return true
    }

    /// The size of a part, or `nil` where it has none that fits.
    private mutating func size(of part: Structure) -> Size? {
        switch part {
        case .name(name): return isNumber ? .number : .matrix(.rows, .columns)
        case .whole(let number) where number.digits == "0": return .zero
        case .whole, .decimal, .name, .constant: return .number
        case .matrix(let entries):
            guard areNumbers(Array(entries.joined())) else { return nil }
            return .matrix(.known(entries.count), .known(entries[0].count))
        case .function(_, let parts): return areNumbers(parts) ? .number : nil
        case .operation(let head, let parts): return size(of: head, parts)
        }
    }

    private mutating func size(of head: Head, _ parts: [Structure]) -> Size? {
        switch head {
        case .add: return one(of: parts)
        case .mul: return product(of: parts)
        case .div: return areNumbers([parts[1]]) ? size(of: parts[0]) : nil
        case .pow:
            guard let base = size(of: parts[0]), areNumbers([parts[1]]) else { return nil }
            guard case .matrix(let rows, let columns) = base else { return .number }
            return agree(rows, columns) ? base : nil
        default: return areNumbers(parts) ? .number : nil
        }
    }

    private mutating func areNumbers(_ parts: [Structure]) -> Bool {
        parts.allSatisfy { size(of: $0)?.isMatrix == false }
    }

    /// The one size of the terms of a sum, or of the sides of an equation.
    private mutating func one(of parts: [Structure]) -> Size? {
        var found = Size.zero
        for part in parts {
            guard let next = size(of: part) else { return nil }
            switch (found, next) {
            case (_, .zero): break
            case (.zero, _): found = next
            case (.number, .number): break
            case (.matrix(let rows, let columns), .matrix(let others, let across)):
                guard agree(rows, others), agree(columns, across) else { return nil }
            default: return nil
            }
        }
        return found
    }

    private mutating func product(of factors: [Structure]) -> Size? {
        var found = Size.number
        for factor in factors {
            guard let next = size(of: factor) else { return nil }
            switch (found, next) {
            case (.matrix(let rows, let inner), .matrix(let others, let columns)):
                guard agree(inner, others) else { return nil }
                found = .matrix(rows, columns)
            case (.matrix, _): break
            default: found = next
            }
        }
        return found
    }

    /// Takes two counts to be one; `false` where they are not.
    private mutating func agree(_ one: Count, _ other: Count) -> Bool {
        switch (one, other) {
        case (.known(let first), .known(let second)): return first == second
        case (.rows, .known(let count)), (.known(let count), .rows):
            guard rows ?? count == count else { return false }
            rows = count
        case (.columns, .known(let count)), (.known(let count), .columns):
            guard columns ?? count == count else { return false }
            columns = count
        case (.rows, .columns), (.columns, .rows): isSquare = true
        case (.rows, .rows), (.columns, .columns): break
        }
        guard isSquare, let count = rows ?? columns else { return true }
        guard rows ?? count == count, columns ?? count == count else { return false }
        (rows, columns) = (count, count)
        return true
    }
}

extension Name {
    /// Whether it is one capital letter.
    fileprivate var isACapital: Bool { text.count == 1 && text.allSatisfy(\.isUppercase) }
}
