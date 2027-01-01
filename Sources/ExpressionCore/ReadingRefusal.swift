/// Why a tree was not read, and where: the run of a row the refusal is
/// about, which is empty for an empty row or slot. Reading never guesses:
/// what it cannot read one way it refuses, by one of these names.
public struct ReadingRefusal: Error, Hashable, Sendable {
    public let reason: Reason
    public let place: Selection
    /// What the line says, once the whole tree has been read
    /// (`ExpressionTree.read(with:)`).
    public let sentence: String

    /// Each name a refusal has, with why the row is not read.
    public enum Reason: String, Hashable, Sendable, CaseIterable {
        /// The line holds nothing.
        case emptyRow
        /// A template's slot holds nothing.
        case emptySlot
        /// An operator or a relation has nothing on a side it needs, or a
        /// plus stands where only a minus can, at the start of a row or after
        /// `×` or `÷`.
        case missingOperand
        /// A run of digits and decimal points with more than one point, or a
        /// point and no digit.
        case malformedNumber
        /// A sign straight after a minus that is itself a sign (`−−x`,
        /// `2+−−3`), or a plus after any sign. One minus after an operator,
        /// as `2+−3`, is read.
        case signAfterSign
        /// A number after another factor with no operator: `x2`, `π2`,
        /// `(x+1)2`, `x²3`. It could be a product, a power or a subscript.
        /// After a factorial, as `3!2!`, it is a product.
        case numberAfterFactor
        /// A name followed by brackets, or by a power of them, that no
        /// definition above gives a meaning: `f(x)` is a function applied,
        /// or `f` times `x`, depending on what `f` is, which a row alone
        /// cannot say.
        case nameBeforeBrackets
        /// A function defined above with no brackets after its name, as the
        /// `f` of `f + 1`.
        case functionWithoutArguments
        /// A power straight after a function that holds more than the
        /// brackets it draws first, as the `(2)!` of `f` and `(2)!` squared.
        case powerInsideACall
        /// A parameter in its own definition, or a template's variable in its
        /// body, before brackets, where a function is spelt the same: after
        /// `f(x) := x²`, the `f(2)` of `g(f) := f(2)`.
        case variableSpeltAsAFunction
        /// A function defined above given another count of arguments than
        /// its definition has parameters.
        case wrongArgumentCount
        /// A name defined as a value before brackets that hold a comma, as
        /// `a(1, 2)`, or such a parameter or variable: it is written as a
        /// call, and `a` is no function there.
        case valueBeforeArguments
        /// A definition that names one parameter twice, as `f(x, x) := x`.
        case repeatedParameter
        /// An implied product straight after `÷`: `1÷2x`, `6÷2(1+2)`.
        /// Calculators and textbooks read these differently.
        case impliedProductAfterDivide
        /// A factorial mark with no operand before it.
        case factorialWithoutOperand
        /// A degree mark on anything but the number straight before it: on a
        /// name, a constant, a template, a factorial or another degree mark,
        /// as `x°`, `(30)°`, `3!°` or `30°°`, or with nothing before it. The
        /// spec has the degree key mark a number.
        case degreeNotOnANumber
        /// A factorial of an angle, as `30°!` or `(30°)!`: the factorial of
        /// π/6 is not what anyone means by it.
        case factorialOfAnAngle
        /// Two factorial marks in a row: `n!!` is the double factorial in
        /// textbooks, and `(n!)!` on some calculators. `(n!)!` is written
        /// with brackets.
        case doubleFactorial
        /// Absolute-value bars straight around a matrix, `|[1 2; 3 4]|`,
        /// which most readers take for a determinant, not an absolute value.
        /// Bars around a name, `|A|`, read as an absolute value.
        case barsAroundAMatrix
        /// A whole number with a leading zero: `007`, `00.5`, or `1,000` in
        /// brackets, where the comma is a thousands separator and would read
        /// as a tuple. `0` and the `0` before a point are not refused.
        case leadingZero
        /// A power whose base starts with a digit, a point or a sign, straight
        /// after an operand: `2` then a power of `3` draws as `23²`.
        case powerAfterOperand
        /// A number straight before a fraction of two plain numbers, or
        /// before a power whose base starts with one, at any depth of
        /// nested bases: it draws as the mixed number `2½` (or `2½²`) and
        /// would read as `2 × ½`.
        case mixedNumber
        /// A relation, as `=`, `:=` or `<`, inside a template's slot, or one
        /// other than `=` in a tuple.
        case relationInsideASlot
        /// More than one relation in the line or in a row of a system, but for
        /// two that make a chain: `x = y = 3`, `1 < x > 0`, `0 < x = 3`. The one
        /// that is too many is the second, or the third after a chain.
        case moreThanOneRelation
        /// A row of a system with no `=` and no inequality's sign.
        case rowWithoutARelation
        /// A `:=` in a row of a system: no row defines a name.
        case definitionInARow
        /// A system in a template's slot, in a row of another, or beside
        /// anything in a row: it is the whole of a line.
        case systemNotWhole
        /// What stands left of `:=` is not a name, or a name with its
        /// parameters.
        case definitionLeftSide
        /// A comma anywhere but brackets, a function's arguments or a
        /// definition's parameters: at the top of a line, a comma is
        /// refused.
        case commaOutsideAnArgumentList
        /// The variable of an integral, a sum, a product, a limit or a
        /// derivative is not one name.
        case variableNotAName
        /// A function is named as a head of the encoded form, such as `add`,
        /// and would read as that head.
        case functionNameIsAHead
        /// The structure would nest deeper than `Structure.maximumDepth`.
        case tooDeep
    }

    init(_ reason: Reason, _ place: Selection, says sentence: String = Said.somethingMissing) {
        self.reason = reason
        self.place = place
        self.sentence = sentence
    }
}
