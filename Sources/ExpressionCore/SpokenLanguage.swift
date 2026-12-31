/// Every phrase a spoken form is made of, so another language is one more
/// table. A phrase's text holds `{1}`, `{2}` and so on where its parts go.
public enum Phrase: CaseIterable, Sendable {
    case plus, minus, times, dividedBy, equals, defines, less, greater, lessOrEqual, greaterOrEqual, notEqual,
        factorialMark, degreeMark, comma, decimalPoint
    case negative, approximately, list, matrix, matrixRow, empty
    case piConstant, euler, imaginaryUnit, infinity, wholeNumber
    case bracketed
    case shortFraction, fraction
    case squared, cubed, shortPower, power
    case shortSquareRoot, squareRoot, shortCubeRoot, cubeRoot, root
    case shortAbsoluteValue, absoluteValue
    case factorial
    case degree, degrees
    case shortFunction, function
    case integral, definiteIntegral
    case shortSum, sum, shortProduct, product, shortLimit, limit, shortDerivative, derivative
    case shortLimitFromLeft, limitFromLeft, shortLimitFromRight, limitFromRight
    case equation, definition, lessThan, greaterThan, atMost, atLeast, chain
    case systemOfEquations, systemOfRows, systemRow
    case numerator, denominator, base, exponent, index, radicand, argument, contents
    case lowerLimit, upperLimit, integrand, variable, target, body, cell, row
    case inSlot, ofSlot, inRow, ofRow, after, atStart, place
}

/// A language's phrases, its digit grouping, and its names for functions.
public struct SpokenLanguage: Sendable {
    let phrases: [Phrase: String]
    /// What groups the digits of a long whole number, three at a time.
    let groupSeparator: String
    /// How many digits a whole number has before they are grouped.
    let groupedFrom: Int
    /// Functions spoken by a name of their own, such as `sin` as "sine".
    let functionNames: [String: String]

    func text(_ phrase: Phrase, _ parts: String...) -> String { text(phrase, parts) }

    func text(_ phrase: Phrase, _ parts: [String]) -> String {
        var text = phrases[phrase] ?? ""
        for (place, part) in parts.enumerated() { text = text.replacing("{\(place + 1)}", with: part) }
        return text
    }

    /// British and Australian English. A part that could run on into what
    /// follows is closed with an end word ("end fraction"), as MathSpeak
    /// does; one leaf (a number, a letter or a constant) needs none, so
    /// "x over 2" stays short and "x plus 1 over 2" is x + ½. The constants
    /// e and i are said as constants, so they are not heard as the letters.
    public static let english = SpokenLanguage(
        phrases: [
            .plus: "plus", .minus: "minus", .times: "times", .dividedBy: "divided by", .equals: "equals",
            .defines: "is defined as", .less: "is less than", .greater: "is greater than",
            .lessOrEqual: "is less than or equal to", .greaterOrEqual: "is greater than or equal to",
            .notEqual: "is not equal to",
            .factorialMark: "factorial", .degreeMark: "degrees",
            .comma: "comma", .decimalPoint: "point",
            .negative: "negative {1}", .approximately: "approximately {1}", .list: "the list {1}",
            .matrix: "the {1} by {2} matrix, {3}, end matrix",
            .matrixRow: "row {1}: {2}", .empty: "empty",
            .piConstant: "pi", .euler: "the constant e", .imaginaryUnit: "the imaginary unit i", .infinity: "infinity",
            .wholeNumber: "the whole number k",
            .bracketed: "open bracket {1} close bracket",
            .shortFraction: "{1} over {2}", .fraction: "start fraction, {1}, over {2}, end fraction",
            .squared: "{1} squared", .cubed: "{1} cubed", .shortPower: "{1} to the power {2}",
            .power: "{1} to the power {2}, end power",
            .shortSquareRoot: "the square root of {1}", .squareRoot: "the square root of {1}, end root",
            .shortCubeRoot: "the cube root of {1}", .cubeRoot: "the cube root of {1}, end root",
            .root: "the root with index {1} of {2}, end root",
            .shortAbsoluteValue: "the absolute value of {1}",
            .absoluteValue: "the absolute value of {1}, end absolute value",
            .factorial: "{1} factorial", .degree: "{1} degree", .degrees: "{1} degrees",
            .shortFunction: "{1} of {2}", .function: "{1} of open bracket {2} close bracket",
            .integral: "the integral of {1}, d {2}", .definiteIntegral: "the integral from {1} to {2} of {3}, d {4}",
            .shortSum: "the sum from {1} equals {2} to {3} of {4}",
            .sum: "the sum from {1} equals {2} to {3} of {4}, end sum",
            .shortProduct: "the product from {1} equals {2} to {3} of {4}",
            .product: "the product from {1} equals {2} to {3} of {4}, end product",
            .shortLimit: "the limit as {1} approaches {2} of {3}",
            .limit: "the limit as {1} approaches {2} of {3}, end limit",
            .shortLimitFromLeft: "the limit as {1} approaches {2} from the left of {3}",
            .limitFromLeft: "the limit as {1} approaches {2} from the left of {3}, end limit",
            .shortLimitFromRight: "the limit as {1} approaches {2} from the right of {3}",
            .limitFromRight: "the limit as {1} approaches {2} from the right of {3}, end limit",
            .shortDerivative: "the derivative with respect to {1} of {2}",
            .derivative: "the derivative with respect to {1} of {2}, end derivative",
            .equation: "{1} equals {2}", .definition: "{1} is defined as {2}",
            .chain: "{1}, which {2} {3}",
            .systemOfEquations: "System of {1} equations", .systemOfRows: "System of {1} rows",
            .systemRow: "Row {1} of {2}: {3}",
            .lessThan: "{1} is less than {2}", .greaterThan: "{1} is greater than {2}",
            .atMost: "{1} is less than or equal to {2}", .atLeast: "{1} is greater than or equal to {2}",
            .numerator: "numerator", .denominator: "denominator", .base: "base", .exponent: "exponent",
            .index: "index", .radicand: "radicand", .argument: "argument", .contents: "contents",
            .lowerLimit: "lower limit", .upperLimit: "upper limit", .integrand: "integrand", .variable: "variable",
            .target: "target", .body: "body", .cell: "entry row {1} column {2}", .row: "row {1} of {2}",
            .inSlot: "in the {1}", .ofSlot: "{1} of the {2}", .inRow: "in {1}", .ofRow: "{1} of {2}",
            .after: "after {1}", .atStart: "at the start",
            .place: "{1}, {2}",
        ],
        groupSeparator: ",",
        groupedFrom: 5,
        functionNames: [
            "sin": "sine", "cos": "cosine", "tan": "tangent", "sec": "secant", "csc": "cosecant",
            "cot": "cotangent", "ln": "natural log", "log": "log", "exp": "exponential",
        ])
}
