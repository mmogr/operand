/// Every sentence said beside or beneath a line, or of what is selected in one:
/// why it does not read, why it has no answer or no curve, where its answer
/// holds, and what it waits for. What is said is chosen where it is known, by
/// the refusals of each module, and worded here, so that all of it reads as one.
///
/// A sentence says what is wrong in the words of the maths, and names no part of
/// the app. It says what can be done next where there is something, and says of
/// the maths only what has been shown: that no way to solve an equation was
/// found, and not that it has no solution. `SaidTests` holds each to a
/// sentence's shape.
public enum Said {
    /// The most characters in a sentence with the names in it of a letter each:
    /// about three rows beside a line on the narrowest screen.
    public static let maximumLength = 110
}

/// Of a line that does not read.
extension Said {
    static let emptyLine = "This line is empty."
    static let emptyBox = "This box is empty."
    static let somethingMissing = "Something is missing here."
    static let twoPoints = "This number has more than one decimal point."
    static let pointAlone = "This decimal point has no digit beside it."
    static let twoSigns = "This is one sign too many. Use brackets for two, as −(−2)."
    static let productAfterDivide = "A product after ÷ can be read in two ways. Use a fraction, or brackets."
    static let factorialOfAnAngle = "An angle has no factorial."
    static let twoFactorials = "Two ! in a row can be read in two ways. Put brackets around the first."
    static let barsAroundAMatrix = "Bars around a matrix can mean its determinant. Use Determinant for that."
    static let leadingZero = "This number starts with a 0 too many."
    static let powerAfterNumber = "Put × before this power. Without it, this can be read in two ways."
    static let mixedNumber = "Put + or × before this fraction, as it can mean either."
    static let powerOfACall = "It is not clear what this is a power of. Put brackets around all of it."
    static let twoRelations = "This is one sign too many. Only two that point the same way go on a line, as 1 < x < 3."
    static let rowWithoutARelation = "Each row beside a brace needs a sign such as = or <."
    static let definitionInARow = "Nothing is defined beside a brace. Put the definition on a line above."
    static let braceNotAlone = "A brace goes on a line by itself."
    static let definitionLeftSide = "Only a name, as a, or a name and its brackets, as f(x), can be defined."
    static let commaOutside = "A comma goes only between the values in brackets."
    static let notAName = "Only a name goes here, as x."
    static let tooDeep = "Too much is nested in this line to work it out."
    static let relationInside = "A sign such as = or < goes only between the two sides of a line."
    static let degreeNotOnANumber = "° goes only straight after a number."

    /// Which sides of a sign have nothing on them.
    enum Side { case before, after, each }

    static func missing(_ side: Side, _ sign: String) -> String {
        switch side {
        case .before: "Something is missing before \(sign)."
        case .after: "Something is missing after \(sign)."
        case .each: "Something is missing on each side of \(sign)."
        }
    }
    static func relationInside(_ sign: String) -> String {
        "\(sign) goes only between the two sides of a line."
    }
    static func numberAfterFactor(_ number: String?) -> String {
        "Put × before \(number ?? "this number"), or make it a power."
    }
    static func notDefinedBeforeBrackets(_ name: String?) -> String {
        guard let name else { return "Put × before these brackets, or define what is before them on a line above." }
        return "Put × after \(name), or define \(name) as a function on a line above."
    }
    static func functionAlone(_ name: String?) -> String {
        "\(name ?? "This") is a function, so brackets go after it."
    }
    static func variableAsAFunction(_ name: String?) -> String {
        "\(name ?? "This name") is a variable here and a function above. Put × after it, or use another name."
    }
    static func argumentCount(_ name: String?, _ count: Int?) -> String {
        guard let count else { return "\(name ?? "This function") is given more or fewer values than it takes." }
        return "\(name ?? "This function") takes \(count == 1 ? "one value" : "\(count) values") in its brackets."
    }
    static func valueWithAList(_ name: String?) -> String {
        "\(name ?? "This name") is a value here and not a function, so it takes no list."
    }
    static func repeatedParameter(_ name: String?) -> String {
        "\(name ?? "One name") is in these brackets twice. Each needs a name of its own."
    }
    static func reservedName(_ name: String?) -> String {
        "\(name ?? "This name") cannot be the name of a function. Use another."
    }
}

/// Of a line that reads and cannot be worked out as the lines above it are.
extension Said {
    public static let notAnExpression = "Only an expression can go in place of a name."
    public static let notToAnInequality = "This cannot be done to an inequality."
    public static let notToASystem = "This cannot be done to a system."
    public static let tooLargeWithValues = "With the values of its names in place, this is too large to work out."

    public static func definedTwice(_ name: Name, isDrawnAsEquation: Bool) -> String {
        "\(name.text) is defined above already."
            + (isDrawnAsEquation ? " For an equation, delete the = and type it again." : "")
    }
    public static func definesItself(_ name: Name) -> String { "\(name.text) is defined in terms of itself." }
    public static func inputFailed(_ name: Name) -> String { "The line above that defines \(name.text) has no value." }
    public static func holdsRounded(_ name: Name) -> String {
        "\(name.text) is rounded, so it has no exact value to use here."
    }
    public static func definitionRefused(_ name: Name) -> String {
        "Something is wrong in the line above that defines \(name.text)."
    }
    public static func variableIsDefined(_ name: Name) -> String {
        "\(name.text) is defined above, so it cannot be the variable here."
    }
    public static func captured(_ name: Name, variable: Name) -> String {
        "\(name.text) depends on \(variable.text), which is the variable here. Use another letter for the variable."
    }
    public static func capturedByParameter(_ name: Name, parameter: Name) -> String {
        "\(name.text) depends on \(parameter.text), which is in the brackets here. Use another letter in them."
    }
    public static func argumentCaptured(parameter: Name, function: Name, variable: Name) -> String {
        "\(function.text) is given \(variable.text) for \(parameter.text), "
            + "and has a variable \(variable.text) of its own. Use another letter."
    }
    public static func definedBelow(_ name: Name, uses later: Name) -> String {
        "\(name.text) depends on \(later.text), which is defined only below \(name.text)."
    }
    public static func functionIsBuiltIn(_ name: Name) -> String {
        "\(name.text) is a function already. Use another name."
    }
    public static func notDefinedAbove(_ name: Name, isEquation: Bool = false) -> String {
        "\(name.text) is not defined above."
            + (isEquation ? " To define it here, delete the = and type it again." : "")
    }
    public static func definedOnALineBelow(_ name: Name) -> String {
        "\(name.text) is defined on a line below this one."
    }
    public static func parameterIsVariable(_ parameter: Name, function: Name) -> String {
        "\(function.text) has a derivative or an integral by \(parameter.text) in it, "
            + "so nothing else can go in place of \(parameter.text)."
    }
}

/// Of a line's answer, or of why it has none.
extension Said {
    public static let notWorkedOut = "This could not be worked out."
    public static let noDecimal = "No decimal was found."
    public static let tooLarge = "This is too large to work out."
    public static let onlyAnEquation = "Only an equation can be solved."
    public static let needsAMatrix = "This needs a matrix."
    public static let doesNotFit = "This cannot be done to what is on this line."
    public static let engineDidNotLoad = "This could not be worked out. Opening the app again may help."
    public static let engineBusy = "Another line is still being stopped. Try again shortly."
    public static let noSolution = "There is no solution."
    public static let noRealSolution = "There is no real solution."
    public static let everyNumber = "Every number is a solution."
    public static let cannotSolve = "No way to solve this was found."
    public static let noEndOfSolutions =
        "There is no end of solutions, complex ones included, and they could not be listed."
    public static let noAntiderivative = "No antiderivative was found."
    public static let checkFailed = "The answer could not be confirmed, so it is not shown."
    public static let notDefined = "This is not defined."
    public static let notFinite = "This has no finite value."
    public static let noLimit = "The limit does not exist."
    public static let doesNotConverge = "This does not converge."
    public static let noInverse = "This matrix has no inverse."
    public static let notRational = "Partial fractions need one polynomial over another."
    public static let noSeries = "No series of this about 0 was found."
    public static let notSquare = "This needs a square matrix."
    public static let shapesDoNotFit = "The sizes of these matrices do not fit together."
    public static let noCurve = "No curve of this could be drawn."
    public static let noMarks = "No points of this curve could be marked."
    public static let dividesByZero = "This divides by zero."
    public static let notWritten = "The answer cannot be written here."
    public static let stopped = "This was cancelled. Change it to work it out again."

    /// What can be done next, after a sentence that says why there is no answer.
    public static let noExactValue = "No exact value was found."
    public static let tryADecimal = "Try it as a decimal."
    public static let tryNumbersForADecimal = "With numbers for its letters it may have a decimal."
    public static let tryBothEnds = "Between two numbers it may have a decimal."
    public static let tryThePlot = "Plotting each side may show where they meet."
    public static let tryNumbers = "Numbers in place of its other letters may help."
    public static let tryASide = "One from the left or the right may."

    public static let everyNumberExcept = "Every number except"
    public static let realSolutionsOnly = "Only the real solutions are listed. There may be complex ones."
    public static let othersLeftOut = "There are other solutions, which are not listed."
    public static let onlyWhere = "Only where"

    /// Of an answer of cases or of several unknowns: the words between its parts, before
    /// where a case holds and before what a number in it is held to, which VoiceOver
    /// reads as more of a sentence.
    public static let whereOneHolds = "where"
    public static let whereOneHoldsSpoken = "Where"
    public static let ofANumber = "for"
    public static let ofANumberSpoken = "for which"
    public static let orElse = "or"
    public static let and = "and"
    /// The button that opens the cases that are not shown, what is said of them where
    /// there is no button, and that some are not known.
    public static let otherCases = "Other cases"
    public static let thereAreOtherCases = "There are other cases."
    public static let otherCasesNotGiven = "Other cases are not given."

    public static func anyNumber(_ letters: [String]) -> String {
        letters.count == 1 ? "Here \(letters[0]) is any number." : "Here \(listed(letters)) are any numbers."
    }
    public static func anyWholeNumbers(_ letters: [String]) -> String {
        letters.count == 1
            ? anyWholeNumber(letters[0], butZero: false) : "Here \(listed(letters)) are any whole numbers."
    }
    /// An unknown matrix, with its size, as "matrix X (3 × 2)".
    public static func matrix(_ letter: String, rows: String, columns: String) -> String {
        "matrix \(letter) (\(rows) × \(columns))"
    }
    /// Words as VoiceOver is to read them, a size in them as "3 by 2".
    public static func spoken(_ words: String) -> String { words.replacing(" × ", with: " by ") }
    /// "a", "a and b", or "a, b and c".
    public static func listed(_ letters: [String]) -> String {
        guard let last = letters.last, letters.count > 1 else { return letters.first ?? "" }
        return letters.dropLast().joined(separator: ", ") + " and " + last
    }

    public static func anyWholeNumber(_ letter: String, butZero: Bool) -> String {
        "Here \(letter) is any whole number\(butZero ? " except 0" : "")."
    }
    /// Of values that are not solutions, each told by what it does.
    public static func notASolution(_ values: [String]) -> String {
        "A value that \(values.joined(separator: ", or "))\(values.count > 1 ? "," : "") is not a solution."
    }
    public static let dividingByZero = "makes the equation divide by 0"
    public static let rootOfANegative = "needs a square root to be negative"

    public static func onlySomeValues(of names: [Name]) -> String {
        "This holds only for some values of \(listed(names.map(\.text)))."
    }

    /// Of the letters of a system that lines above give values: each with its number, or not.
    public static func fromAbove(_ numbers: [(name: Name, text: String)]) -> String {
        "\(listed(numbers.map { "\($0.name.text) is \($0.text)" })), from above"
    }
    public static func haveValuesAbove(_ names: [Name]) -> String {
        "\(listed(names.map(\.text))) \(names.count == 1 ? "has a value" : "have values") above"
    }

    public static let whatToType = "Type a sum, or an equation to solve."
    public static let loading = "Getting ready to work this out."
    public static let working = "Being worked out."
    public static let systemWithAnInequalityIsNotSolved = "A brace with an inequality is not solved."
    public static let noLetterToFind = "There is no letter here to solve for."
    public static func sizeIsNotFixed(_ matrix: Name) -> String {
        "The other matrices do not say what size \(matrix.text) is."
    }
    public static let everyLetterHasAValue = "Every letter here has a value above."
    public static let inequalityIsKept = "An inequality is kept as it is typed."
}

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

    public static func rangeOfNumbers(decimalPlaces: Int) -> String {
        "Each end is one number below a billion, with at most \(decimalPlaces) decimal places."
    }
    public static let emptyRange = "The two ends are the same number, so there is nowhere to go between them."
    public static let reversedRange = "The range starts above where it ends."
}
