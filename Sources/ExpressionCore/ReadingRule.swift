/// The rules a row is read by, one case each, with the reason for each. A
/// row that no rule reads is refused by name (`ReadingRefusal.Reason`), and
/// `fixtures/reading.tsv` holds a case of every rule and every refusal.
///
/// Reading is syntactic: it does not simplify, reorder, cancel or work
/// anything out, so `x + x` reads as a sum of two `x`. Templates settle
/// most of what a flat row leaves open: a fraction's bar, a power's raised
/// slot, brackets and a function's slot each say what they hold.
public enum ReadingRule: String, CaseIterable, Sendable {
    /// A run of digits and decimal points is one number, the run
    /// `ExpressionTree.operand(before:)` takes. A whole part with a leading
    /// zero is refused (`leadingZero`), since `1,000` in brackets would
    /// otherwise read as a tuple.
    case number
    /// A number with no point is a whole number of any length.
    case wholeNumber
    /// A number with a point is an exact decimal, its digits and its scale,
    /// with a digit on at least one side: `.5` and `5.` are both decimals.
    case decimal
    /// A name is one name however many letters it has, never a product.
    case name
    /// A constant is itself.
    case constant
    /// A factorial mark applies to the operand before it, as
    /// `operand(before:)` takes it, before any sign or product: `2x!` is
    /// `2·(x!)` and `−3!` is `−(3!)`. Two marks in a row are refused
    /// (`doubleFactorial`).
    case factorial
    /// A degree mark after a number marks it as an angle in degrees:
    /// `30°` is `["degrees",30]`. It applies to the number before any sign,
    /// so `−30°` is −1 times `30°`. Anywhere else it is refused
    /// (`degreeNotOnANumber`), and so is a factorial of an angle
    /// (`factorialOfAnAngle`).
    case degree
    /// A minus where an operand is due negates the operand after it alone:
    /// a nonzero number typed straight after it, with no factorial or degree
    /// mark,
    /// takes the sign, and anything else (0, `3!`, brackets holding a
    /// number) is multiplied by −1, as `fixtures/trial.json` writes it. So `−(−3)` is `−1·(−3)`, not 3:
    /// reading does not simplify. A power is one operand, so `−x²` is
    /// `−(x²)`. One minus may follow `+`, `−`, `×` or `÷`: `2+−3` and
    /// `x−−3` read; a second sign does not.
    case sign
    /// `a − b` is `a` plus `b` with its first operand negated, so `x − 1`
    /// reads as `x + (−1)`, the form the engine writes.
    case subtraction
    /// `+` and `−` join terms left to right into one sum of two or more;
    /// brackets keep a sum inside a sum.
    case sum
    /// `×` and implied products join factors left to right into one product;
    /// brackets keep a product inside a product.
    case product
    /// `÷` takes the product before it as numerator and the one factor
    /// after it as denominator, left to right: `8 ÷ 2 ÷ 2` is `(8 ÷ 2) ÷ 2`,
    /// as every calculator reads it.
    case quotient
    /// An operand followed straight by a name, a constant or a template is
    /// multiplied by it: `2x`, `xy`, `2√x`, `(a)(b)`, `2(x+1)`, `x sin(x)`,
    /// and a number after a factorial, `3!2!`. A name before brackets
    /// multiplies them only when a definition gives it a value: with `a := 3`
    /// above, `a(b + 1)` is `3(b + 1)`, or when it is a parameter in its own
    /// definition or a template's variable in its body, which are values:
    /// `f(x) := x(x + 1)`, unless a function is spelt the same
    /// (`variableSpeltAsAFunction`). A name with no definition is refused
    /// there (`nameBeforeBrackets`), as a product where a function was meant
    /// would be a wrong answer, so the sum's answer `n(n+1)(2n+1)/6` is typed
    /// with `×`. Not a power whose base starts
    /// with a digit, a point or a sign (`powerAfterOperand`), nor a fraction
    /// of two plain numbers after a number (`mixedNumber`), since each draws
    /// as one number.
    case impliedProduct
    /// A name a definition above gives a function, and the brackets after
    /// it, are one operand, the function of what they list, whatever stands
    /// around it: after `f(x) := x²`, `2f(3)` is twice `f(3)`, `f(2)!` its
    /// factorial and `f(2)²` its square. A definition's own name is read so
    /// in it.
    case call
    /// Each template reads its slots as rows: a fraction is a quotient, a
    /// power a power, a root `sqrt` or `root`, an absolute value `abs`,
    /// brackets what they hold, an integral, a sum, a product, a limit and a
    /// derivative their heads, with a slot left out absent, and a matrix a
    /// matrix of its cells, a row at a time.
    case template
    /// A function's argument slot is a list split by commas, and the
    /// function's name is the head: `sin(x)` is `["sin","x"]`.
    case function
    /// Round brackets holding commas are a tuple of two or more items, each
    /// an expression or an equation with one `=`. Equations in
    /// brackets stay a tuple, and are no system. The head is `tuple`;
    /// `list` in `fixtures/trial.json` is how an operation's arguments are
    /// passed, never a typed row.
    case tuple
    /// One `=` in the line's own row, with something on each side.
    case equation
    /// One `<`, `>`, `≤` or `≥` in the line's own row, with something on each
    /// side.
    case inequality
    /// Two of `<`, `>`, `≤` and `≥` in one row that point the same way, with
    /// something on each side of each, as `0 < x ≤ 3`: both hold, and it is kept
    /// as typed (`Chain`).
    case chain
    /// A system, which is the whole of a line: each of its rows, from the top
    /// down, is an equation, an inequality or a chain, and all of them hold.
    /// The head is `system`.
    case system
    /// One `:=` in the line's own row: on its left a name, or a name and
    /// its parameters, in brackets after it or as a function template.
    case definition
}
