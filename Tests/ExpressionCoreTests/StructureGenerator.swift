@testable import ExpressionCore

/// Structures drawn from a seeded generator, with every head the tree can
/// hold, nested, numbers of every sign and size, and the forms the engine
/// writes, such as `["mul",-1,x]` and `["add",x,-1]`.
struct StructureGenerator {
    private var random: SeededGenerator

    init(seed: UInt64) {
        random = SeededGenerator(seed: seed)
    }

    private mutating func pick<T>(_ items: [T]) -> T {
        items.randomElement(using: &random)!
    }

    private mutating func number() -> WholeNumber {
        let length = pick([1, 1, 1, 2, 3, 20, 160])
        let digits = (0..<length).map { index in String(Int.random(in: index == 0 ? 1...9 : 0...9, using: &random)) }
        return WholeNumber(digits: pick([digits.joined(), "1", "0"]), isNegative: Bool.random(using: &random))!
    }

    private mutating func leaf() -> Structure {
        switch Int.random(in: 0..<6, using: &random) {
        case 0, 1: .whole(number())
        case 2: .decimal(number(), scale: pick([0, 1, 2, 5]))
        case 3: .constant(pick(Constant.allCases))
        case 4: .minusOne
        default: .name(Name(pick(["x", "y", "k", "θ", "ab", "Ω"]))!)
        }
    }

    /// Two factors that reading refuses, or reads otherwise, when written
    /// side by side with nothing between: a name before brackets, a number
    /// after a name or a factorial, a sign after a factor, and −1 before a
    /// number.
    private mutating func adjacent(depth: Int) -> [Structure] {
        let name = Structure.name(Name("x")!)
        let bracketed = pick([
            Structure.operation(.add, [name, .whole(number())]), .operation(.mul, [.whole(number()), name]),
            .operation(.tuple, [name, .whole(number())]), .operation(.factorial, [.operation(.add, [name, name])]),
        ])
        let raised = pick([
            bracketed, .operation(.div, [name, .whole(number())]), .operation(.pow, [name, .whole(number())]),
            .operation(.sqrt, [name]), .operation(.factorial, [name]), .operation(.mul, [bracketed, name]),
        ])
        let pairs: [[Structure]] = [
            [name, .operation(.pow, [raised, name])],
            [name, .operation(.factorial, [.operation(.pow, [raised, name])])],
            [name, .operation(.pow, [.operation(.pow, [raised, name]), name])],
            [name, bracketed], [name, .whole(number())], [.operation(.factorial, [name]), .whole(number())],
            [name, .minusOne], [.minusOne, .whole(number())], [.minusOne, .minusOne, name],
            [name, .operation(.pow, [.whole(number()), name])],
            [.whole(number()), .operation(.div, [.whole(number()), .whole(number())])],
            [.operation(.factorial, [.operation(.factorial, [name])]), name],
            [.minusOne, .operation(.factorial, [.whole(number())])],
            [name, .operation(.factorial, [.operation(.pow, [.decimal(number(), scale: 1), name])])],
            [name, .operation(.pow, [.operation(.pow, [.whole(number()), name]), name])],
            [.whole(number()), .operation(.pow, [.operation(.div, [.whole(number()), .whole(number())]), name])],
            [expression(depth: depth - 1), .decimal(number(), scale: 1)],
            [angle(), name], [.whole(number()), angle()], [angle(), .whole(number())], [name, angle()],
            [angle(), .operation(.div, [.whole(number()), .whole(number())])], [.minusOne, angle()],
            [angle(), angle()],
        ]
        return pick(pairs)
    }

    /// A number with no sign, as an angle in degrees: the one thing a
    /// degree mark is written on.
    private mutating func angle() -> Structure {
        let size = WholeNumber(digits: number().digits)!
        return .operation(.degrees, [Bool.random(using: &random) ? .whole(size) : .decimal(size, scale: 1)])
    }

    private mutating func variable() -> Structure {
        .name(Name(pick(["x", "k", "t"]))!)
    }

    private mutating func children(_ count: ClosedRange<Int>, depth: Int) -> [Structure] {
        (0..<Int.random(in: count, using: &random)).map { _ in expression(depth: depth - 1) }
    }

    /// The line: an expression, an equation, an inequality or a definition.
    mutating func line(depth: Int = 4) -> Structure {
        switch Int.random(in: 0..<10, using: &random) {
        case 0:
            let head = pick([Head.equation, .less, .greater, .lessOrEqual, .greaterOrEqual])
            return .operation(head, [expression(depth: depth), expression(depth: depth)])
        case 1:
            let head = pick([Structure.name(Name("a")!), .function(Name("f")!, [variable()])])
            return .operation(.define, [head, expression(depth: depth)])
        default: return expression(depth: depth)
        }
    }

    /// An equation, an inequality or a chain: what a row of a system holds, and,
    /// but for the equation, what a line of no other kind does.
    mutating func relation(depth: Int = 3) -> Structure {
        let signs = Bool.random(using: &random) ? [Head.less, .lessOrEqual] : [.greater, .greaterOrEqual]
        let first = expression(depth: depth)
        switch Int.random(in: 0..<3, using: &random) {
        case 0: return .operation(.equation, [first, expression(depth: depth)])
        case 1: return .operation(pick(signs), [first, expression(depth: depth)])
        default: return chain(first, pick(signs), expression(depth: depth), pick(signs), expression(depth: depth))
        }
    }

    private func chain(
        _ first: Structure, _ sign: Head, _ middle: Structure, _ next: Head, _ last: Structure
    ) -> Structure {
        .operation(next, [.operation(sign, [first, middle]), last])
    }

    /// A system of two to ten rows.
    mutating func system() -> Structure {
        .operation(
            .system,
            (0..<Int.random(in: SystemRows.minimum...SystemRows.maximum, using: &random)).map { _ in
                relation(depth: 2)
            })
    }

    // One case per head; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    mutating func expression(depth: Int) -> Structure {
        guard depth > 0, Int.random(in: 0..<4, using: &random) > 0 else { return leaf() }
        switch Int.random(in: 0..<19, using: &random) {
        case 0, 1: return .operation(.add, children(2...4, depth: depth))
        case 2, 3: return .operation(.mul, children(2...4, depth: depth))
        case 15:
            return .operation(
                .tuple,
                children(2...3, depth: depth).map { item in
                    Bool.random(using: &random) ? item : .operation(.equation, [item, leaf()])
                })
        case 16: return .operation(.mul, adjacent(depth: depth))
        case 17:
            let columns = Int.random(in: 1...3, using: &random)
            return .matrix(
                (0..<Int.random(in: 1...3, using: &random)).map { _ in children(columns...columns, depth: depth) })
        case 4: return .operation(.div, children(2...2, depth: depth))
        case 5: return .operation(.pow, children(2...2, depth: depth))
        case 6: return .operation(.sqrt, children(1...1, depth: depth))
        case 7: return .operation(.root, children(2...2, depth: depth))
        case 8:
            // Bars straight around a matrix are refused: they read as a
            // determinant.
            let contents = expression(depth: depth - 1)
            if case .matrix = contents { return .operation(.abs, [.operation(.mul, [leaf(), contents])]) }
            return .operation(.abs, [contents])
        case 9: return .operation(.factorial, children(1...1, depth: depth))
        case 10: return .function(Name(pick(["sin", "ln", "besselj"]))!, children(1...2, depth: depth))
        case 11:
            let bounds = Bool.random(using: &random) ? children(2...2, depth: depth) : []
            return .operation(.integral, [expression(depth: depth - 1), variable()] + bounds)
        case 12:
            let (body, lower, upper) = (
                expression(depth: depth - 1), expression(depth: depth - 1), expression(depth: depth - 1)
            )
            return .operation(pick([Head.sum, .product]), [body, variable(), lower, upper])
        case 18: return angle()
        case 13: return .operation(.limit, [expression(depth: depth - 1), variable(), expression(depth: depth - 1)])
        default: return .operation(.derivative, [expression(depth: depth - 1), variable()])
        }
    }
}
