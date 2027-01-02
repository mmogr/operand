/// Of a plotted line with no curve, and of a slider's range.
extension Said {
    public static let notAHeight =
        "Only an expression, a function of one name, or an equation or inequality in x and y can be plotted."
    public static let oneNumber = "This comes to one number, so it has no curve."
    public static let rightSideNotWorkedOut =
        "The right side is not worked out here. Put it on a line of its own to plot it."
    public static let partNotWorkedOut = "Part of this is not worked out here, so it is not plotted."
    public static let answerNotChecked = "This answer was not checked, so it is not plotted."
    public static let tooDetailed = "This is too detailed to draw here. A closer view may show it."

    public static func withoutValues(_ names: [Name]) -> String {
        names.map(\.text).joined(separator: ", ")
            + (names.count == 1
                ? " has no value here. Plot this again to give it one."
                : " have no value here. Plot this again to give each one.")
    }
    public static func isAnAxis(_ name: Name) -> String {
        "\(name.text) has no value here. A curve is over one name, so give \(name.text) a value on a line above."
    }
    public static func withoutValueAsDefinedBelow(_ name: Name) -> String {
        "\(name.text) has no value here, as it is defined on a line below."
    }
    public static func neededByAnotherCurve(_ name: Name) -> String {
        "\(name.text) has no value here, and with one, another line would lose its curve."
    }
    public static func neededByAnotherAnswer(_ name: Name) -> String {
        "\(name.text) has no value here, and with one, another line could not be worked out."
    }
    public static func withoutValueAsAVariable(_ name: Name) -> String {
        "\(name.text) has no value here, and cannot have one, as this differentiates or integrates by it."
    }
    public static func noRoomForAValue(_ name: Name) -> String {
        "\(name.text) has no value here, and there is no room for another line."
    }

    /// What is said of row `row` of a plotted system, counting from 1.
    public static func ofARow(_ row: Int, _ sentence: String) -> String { "Row \(row): \(sentence)" }
    public static let rowNotInXAndY = "This is no equation in x and y, so it is not plotted."
    public static func rowWithoutValues(_ names: [Name]) -> String {
        "\(listed(names.map(\.text))) \(names.count == 1 ? "has" : "have") no value here, so it is not plotted."
    }

    /// Why nothing, or not all, is marked where the rows of a plotted system cross.
    public static let solutionsHaveNoEnd = "There is no end of solutions."
    public static let solutionsWithoutAPlace = "The solutions do not give both x and y."
    public static let solutionsTurnOnLetters = "The solutions turn on other letters."
    public static let notEverySolutionIsReal = "Not every solution is real."
    public static let notEverySolutionIsPlaced = "Not every solution can be placed here."
    public static let mayBeOtherSolutions = "There may be other solutions."
    public static let longToSolve = "This takes too long to solve here."
    public static func marking(none isNone: Bool, _ sentence: String) -> String {
        sentence + (isNone ? " No crossing is marked." : " Not every crossing is marked.")
    }

    public static func rangeOfNumbers(decimalPlaces: Int) -> String {
        "Each end is one number below a billion, with at most \(decimalPlaces) decimal places."
    }
    public static let emptyRange = "The two ends are the same number, so there is nowhere to go between them."
    public static let reversedRange = "The range starts above where it ends."
}
