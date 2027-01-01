import ExpressionCore

/// A case of every kind of structure the encoded form has: a whole number
/// and a decimal of each sign, a name, each constant, each head with each
/// count of children it takes, a function and a matrix. The heads and the
/// constants are taken from their enumerations, so one added there is a
/// case here, or, for a head, a compile error until it has one.
public enum StructureCases {
    public static var all: [(name: String, structure: Structure)] {
        [
            ("a whole number", whole("7")), ("a negative whole number", whole("12", negative: true)),
            ("a decimal", .decimal(WholeNumber(digits: "150")!, scale: 2)),
            ("a negative decimal", .decimal(WholeNumber(digits: "5", isNegative: true)!, scale: 1)),
            ("a name", name("x")), ("a name in Greek", name("θ")),
        ] + Constant.allCases.map { ("the constant \($0.rawValue)", .constant($0)) }
            + Head.allCases.flatMap { head in
                children(of: head).map { children in
                    let count = children.count == 1 ? "1 child" : "\(children.count) children"
                    return ("the head \(head.rawValue), with \(count)", .operation(head, children))
                }
            } + [
                ("a chain", .operation(.greater, [.operation(.greaterOrEqual, [whole("3"), name("x")]), whole("1")])),
                ("a function", .function(Name("sin")!, [name("x")])),
                ("a function of two arguments", .function(Name("besselj")!, [whole("0"), name("x")])),
                ("a matrix", .matrix([[whole("1"), name("a")], [whole("0"), name("b")]])),
            ]
    }

    // The children of each case of `head`, one list for each count of children
    // it takes. One case per head; the lint counts each case as a branch.
    // swiftlint:disable:next cyclomatic_complexity
    private static func children(of head: Head) -> [[Structure]] {
        let (variable, counter, bound) = (name("x"), name("k"), name("n"))
        switch head {
        case .add, .mul, .list, .tuple: return [[variable, whole("1")], [variable, whole("2"), name("y")]]
        case .div, .pow, .root: return [[variable, whole("3")]]
        case .equation, .less, .greater, .lessOrEqual, .greaterOrEqual: return [[variable, whole("2")]]
        case .system:
            let equation = Structure.operation(.equation, [variable, name("y")])
            let chain = Structure.operation(.lessOrEqual, [.operation(.less, [whole("0"), variable]), whole("3")])
            return [[equation, chain], [equation, .operation(.greater, [variable, whole("1")]), chain]]
        case .define: return [[.function(Name("f")!, [variable]), .operation(.pow, [variable, whole("2")])]]
        case .sqrt, .abs, .factorial: return [[variable]]
        case .degrees: return [[whole("30")]]
        case .integral: return [[variable, variable], [variable, variable, whole("0"), whole("1")]]
        case .sum, .product: return [[counter, counter, whole("1"), bound]]
        case .limit, .limitFromLeft, .limitFromRight:
            return [[.operation(.div, [.function(Name("sin")!, [variable]), variable]), variable, whole("0")]]
        case .derivative: return [[.operation(.pow, [variable, whole("2")]), variable]]
        case .matrixOf: return [[name("X"), whole("2"), whole("3")]]
        // Each stands in an answer alone, and `ReplyCases` has answers with every one.
        case .free, .anyWhole, .notEqual, .holding: return []
        }
    }

    private static func whole(_ digits: String, negative: Bool = false) -> Structure {
        .whole(WholeNumber(digits: digits, isNegative: negative)!)
    }

    private static func name(_ text: String) -> Structure {
        .name(Name(text)!)
    }
}
