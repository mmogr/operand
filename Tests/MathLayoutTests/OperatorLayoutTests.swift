import ExpressionCore
import MathLayout

extension LayoutTests {
    /// An integral, and a derivative.
    static func integrals() throws -> [Case] {
        let trees = Trees()
        let integral = trees.node(
            .integral(
                limits: IntegralLimits(lower: trees.row("0"), upper: trees.row("1")), integrand: trees.row("x"),
                variable: trees.row("x")))
        let derivative = trees.node(.derivative(variable: trees.row("x"), body: trees.row("x")))
        let afterSign = 0.5 + 0.375 + 0.0625 + thin
        return [
            Case(
                name: "the integral from 0 to 1 of x dx", tree: try Trees.tree([integral]),
                boxes: [
                    (.node(integral.id), rect(0, 0, afterSign + 1.5 + thin, 1.5625 + 0.875)),
                    (.slot(.upperLimit, of: integral), rect(0.5, 0, 0.375, 0.5625)),
                    (.slot(.lowerLimit, of: integral), rect(0.5, 1.875, 0.375, 0.5625)),
                    (.slot(.integrand, of: integral), rect(afterSign, 1.0625, 0.5, 0.5)),
                    (.slot(.variable, of: integral), rect(afterSign + 1 + thin, 1.0625, 0.5, 0.5)),
                ],
                pieces: [
                    (.largeOperator(.integral), rect(0, 0.3125, 0.5, 2)),
                    (.text("d", .upright), rect(afterSign + 0.5 + thin, 1.0625, 0.5, 0.5)),
                ]),
            Case(
                name: "d/dx x", tree: try Trees.tree([derivative]),
                boxes: [
                    (.node(derivative.id), rect(0, 0, 1.24 + thin + 0.5, 1.5)),
                    (.slot(.variable, of: derivative), rect(0.62, 1, 0.5, 0.5)),
                    (.slot(.body, of: derivative), rect(1.24 + thin, 0.5, 0.5, 0.5)),
                ],
                pieces: [
                    (.rule, rect(0.12, 0.71875, 1, 0.0625)),
                    (.text("d", .upright), rect(0.37, 0, 0.5, 0.5)),
                    (.text("d", .upright), rect(0.12, 1, 0.5, 0.5)),
                ]),
        ]
    }

    /// Sums and limits, whose limits sit above and below.
    static func bigOperators() throws -> [Case] {
        let trees = Trees()
        let sum = trees.node(
            .sum(variable: trees.row("k"), lowerLimit: trees.row("1"), upperLimit: trees.row("n"), body: trees.row("k"))
        )
        let sumOfARow = trees.node(
            .sum(
                variable: trees.row("k"), lowerLimit: trees.row("1"), upperLimit: trees.row("n"),
                body: trees.row("k+1")))
        let limit = trees.node(.limit(variable: trees.row("x"), target: trees.row("0"), body: trees.row("x")))
        let column = 1.5 + thin
        return [
            Case(
                name: "the sum from k=1 to n of k", tree: try Trees.tree([sum]),
                boxes: [
                    (.node(sum.id), rect(0, 0, column + 0.5, 2.8125)),
                    (.slot(.upperLimit, of: sum), rect(0.5625, 0, 0.375, 0.375)),
                    (.slot(.variable, of: sum), rect(0.09375, 2.4375, 0.375, 0.375)),
                    (.slot(.lowerLimit, of: sum), rect(1.03125, 2.25, 0.375, 0.5625)),
                    (.slot(.body, of: sum), rect(column, 1.125, 0.5, 0.5)),
                ],
                pieces: [
                    (.largeOperator(.sum), rect(0, 0.625, 1.5, 1.5)),
                    (.text("=", .upright), rect(0.46875, 2.4375, 0.5625, 0.375)),
                ]),
            Case(
                name: "the sum of k+1, a body holding an operator is bracketed", tree: try Trees.tree([sumOfARow]),
                boxes: [
                    (.node(sumOfARow.id), rect(0, 0, column + 2.5 + 2 * medium, 2.8125)),
                    (.slot(.body, of: sumOfARow), rect(column + 0.375, 0.875, 1.75 + 2 * medium, 0.75)),
                ],
                pieces: [(.delimiter(.close), rect(column + 2.125 + 2 * medium, 0.875, 0.375, 1))]),
            Case(
                name: "the limit of x as x goes to 0", tree: try Trees.tree([limit]),
                boxes: [
                    (.node(limit.id), rect(0, 0, column + 0.5, 1.1875)),
                    (.slot(.variable, of: limit), rect(0, 0.8125, 0.375, 0.375)),
                    (.slot(.target, of: limit), rect(1.125, 0.625, 0.375, 0.5625)),
                    (.slot(.body, of: limit), rect(column, 0, 0.5, 0.5)),
                ],
                pieces: [
                    (.text("lim", .upright), rect(0, 0, 1.5, 0.5)),
                    (.text("→", .upright), rect(0.375, 0.8125, 0.75, 0.375)),
                ]),
        ]
    }

    /// What follows a sum follows its body: a `+` after one is spaced as a
    /// binary operator.
    static func afterABigOperator() throws -> [Case] {
        let trees = Trees()
        let sum = trees.node(
            .sum(variable: trees.row("k"), lowerLimit: trees.row("1"), upperLimit: trees.row("n"), body: trees.row("k"))
        )
        let rest = trees.row("+1")
        let width = 2 + thin
        let plusOne = Case(
            name: "the sum of k, plus 1", tree: try Trees.tree([sum] + rest.nodes),
            boxes: [
                (.node(sum.id), rect(0, 0, width, 2.8125)),
                (.node(rest.nodes[0].id), rect(width + medium, 1.125, 0.75, 0.5)),
                (.node(rest.nodes[1].id), rect(width + 2 * medium + 0.75, 0.875, 0.5, 0.75)),
            ])
        return [plusOne]
    }
}
