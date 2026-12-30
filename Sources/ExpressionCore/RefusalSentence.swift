/// What a line that does not read says, for each reason the reading refuses
/// it: one table, a sentence for each reason, naming what is wrong. The
/// line marks the part the refusal is about (`ReadingRefusal.place`), so a
/// sentence says "here" of it.
extension ReadingRefusal.Reason {
    /// The sentence the line says.
    public var sentence: String {
        switch self {
        case .emptyRow: "This line is empty."
        case .emptySlot: "A box here is empty."
        case .missingOperand: "This operator has nothing on one side of it."
        case .malformedNumber: "This number has more than one decimal point, or a point and no digit."
        case .signAfterSign: "This sign comes straight after another sign."
        case .numberAfterFactor:
            "This number follows a factor with no operator, so it could be a product, a power or a subscript."
        case .nameBeforeBrackets:
            "This name before brackets could be a function or a product. Put × between them, or define it above."
        case .functionWithoutArguments: "This name is a function, so brackets with what it is given go after it."
        case .powerInsideACall:
            "This power is of the brackets and not of the function before them. Put brackets around the whole call."
        case .variableSpeltAsAFunction:
            "This name is a variable here and a function elsewhere. Put × between it and the brackets, or rename one."
        case .wrongArgumentCount: "This function is given more or fewer values than its definition takes."
        case .valueBeforeArguments: "This name is a value here and not a function, so it cannot be given a list."
        case .repeatedParameter: "This definition names the same parameter twice."
        case .impliedProductAfterDivide:
            "A product straight after ÷ is read in more than one way. Use a fraction or brackets."
        case .factorialWithoutOperand: "This factorial mark has nothing before it."
        case .degreeNotOnANumber: "A degree mark goes only straight after a number."
        case .factorialOfAnAngle: "An angle has no factorial."
        case .doubleFactorial: "Two factorial marks in a row are read in more than one way. Use brackets."
        case .barsAroundAMatrix: "Bars straight around a matrix read as its determinant. Use Determinant instead."
        case .leadingZero: "This whole number starts with a zero."
        case .powerAfterOperand:
            "This power's base starts with a number straight after another, so it reads as one number."
        case .mixedNumber: "A number straight before this fraction reads as a mixed number. Put + or × between them."
        case .relationInsideASlot: "A sign such as = or < cannot go inside a template."
        case .moreThanOneRelation:
            "A line or a row holds one sign such as = or <, or two of <, ≤, > and ≥ that point the same way."
        case .rowWithoutARelation: "Each row of a system needs a sign such as = or <."
        case .definitionInARow: "A row of a system defines no name. Put the definition on a line above the system."
        case .systemNotWhole: "A system is a line of its own, so nothing goes beside its brace or around it."
        case .definitionLeftSide: "A definition starts with a name, or a name and its parameters, as f(x)."
        case .commaOutsideAnArgumentList: "A comma goes only between the items in brackets or a function's arguments."
        case .variableNotAName: "This variable must be one name."
        case .functionNameIsAHead: "This name is kept for the app's own use, so it cannot name a function."
        case .tooDeep: "This line is nested too deeply to work out."
        }
    }
}
