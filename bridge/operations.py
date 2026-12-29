"""The operations of the table in Sources/Operations/OperationTable.swift, by
their identifiers, each from built SymPy objects to a result's forms,
recording in the request's checks (check.py) how each root and
antiderivative was checked. The templates in the expression and the arguments
are worked out first (templates.py), so each operation works on what they
are worth; limit, sum and product are that and no more, as are
differentiate on a derivative and integrate on an indefinite integral, each
by its own variable.

- simplify gives what SymPy simplifies the expression to, where that is equal to the line as the app reads
  it. The app reads a power to a fraction whose denominator is odd, of a real number below 0, as the real
  power; SymPy reads it as the principal one, and joins the powers of one thing by rules that hold of
  principal roots alone: to it ∛a·⁶√a is √a, which the line is not where a is below 0. So a line with a root,
  or a power to what is no whole number, of what has a name in it is read as solve's own method reads one
  (inner.constant): each odd root that may be of a number below 0 is apart from every other power
  (rows.OddRoot). SymPy's answer is given where what it writes, read the same way, is shown to be equal to
  that at every real value of the names but 0 (`_reads_as`). Where it is not shown, the line as it is read
  is simplified, in which SymPy joins nothing with an odd root, and is given with its powers joined where
  that reads the same, and otherwise with each power that would be read otherwise held apart (`_apart`):
  ∛a·⁶√a stays as it is, and √a·⁶√a, which is a^(2/3) to SymPy and would be read as (∛a)², is (⁶√a)⁴. What
  is written so is read back and compared before it is given. None of this makes a refusal of a line that
  had an answer: where what would be written is not shown to read as the line does, or anything on the
  way fails or raises, as the reading does at ∞, the result is the line as it was typed. The names are read
  as real numbers. An integral, a sum, a product, a limit or a derivative in the line is what it came to
  as the line was settled, written, and is not worked out again: so the limit of ∛x at −8 is −2 there too.
  Where one has no writing, or was not worked out, as SymPy has 0 for 0 times one, the line is simplified
  as SymPy has it. A matrix is read whole, as one line is: where SymPy's answer to one entry is not shown
  to be equal, every odd root in the matrix is apart. A line of numbers alone, an equation and a list are
  simplified as SymPy has them.
- solve finds every root of an equation over the complex numbers; those of a
  polynomial with rational coefficients as roots.py says, those of a quotient
  of two as the roots of one (quotients.py), and those of one with other names in
  its coefficients as the roots of its factors (parameters.py). One root is given as
  `variable = root`, several as a list of those, in the order, checked and
  in the form roots.py gives them. An equation with no root, such as |x| =
  −1, says no-solution, and one every number solves, such as x = x, says
  every-number; any other set says cannot-solve, unless it is families of
  real solutions, as below. Neither is said on SymPy's word alone: the sides
  as typed must differ, but for such a quotient, or be equal, at each of
  samples.py's numbers, and for every-number their difference be shown to be
  zero as well, so √(x²) = x, false of −1, says cannot-solve. Each root is
  substituted back before it is given: into the equation as typed, with
  nothing cancelled, or, where that is a polynomial with rational
  coefficients or a quotient of two, into the polynomial whose roots are
  its own. A root at which the equation as typed has no value or divides
  by 0, as 0 for x²/x = 0, is no root, and an equation that divides by a
  number that is 0, whatever x is, says cannot-solve. An equation that is
  true wherever it has a value, held to the same, says every-number only
  if it has one at every number; otherwise its result lists the numbers at
  which it has none, as x = 0 for x/x = 1, and says every other is a
  solution (EVERY_EXCEPT), or, when they cannot all be found, as for
  tan x = tan x, it says cannot-solve (gaps.py). A power to a rational
  exponent whose denominator is odd, as ∛x, is its real power, so ∛x = −2
  has the root −8.
- Where SymPy lists no solution, and the sides differ at each of those numbers, solve's own method is
  asked (inner.py, stands.py). It reads the equation as typed, as a polynomial or a quotient of two in one
  inner piece, and undoes the piece by its row. Where it finds a solution, as of (ln x + b)⁷ = c, the result
  is cannot-solve; where it finds a row of its own to be wrong, check-failed; and otherwise no-solution, or
  no-real-solution over the real numbers, whether the method has shown that or has shown nothing.
- Where the routes above refuse an equation of numbers (cannot-solve, check-failed or could-not-do-this),
  or end in an exception of SymPy's own that is said as one of those, the method's solutions are given in
  their place, once it shows that each is one and that they are all of them: (ln x + 1)⁷ = 2 gives seven,
  written as the roots of x⁷ = 2 are, and ln x + ln(x + 3) = ln 10 gives 2. `roots.shown` lists them: exact
  and in order, or each a decimal whose digits are shown where one is long to read or comes of a root with
  no writing, as the nine of (ln x)⁹ + ln x = 1 do. Past limits.MOST_WORK the refusal stands.
  The result says REAL_ONLY where the method worked on the real line, and no-solution or no-real-solution
  where that is what it shows. An equation that is true wherever it has a value, or divides by a number
  that is 0 or is not told from it, is not asked of it.
- One with another name in it is given the method's solutions in the same place. The names are read as real
  numbers, and the result says exactly where it holds (`checks.only_where`, which coding.result writes): at
  each value of them where what it says holds and every solution listed has a value, the solutions listed
  are all there are, or all the real ones where REAL_ONLY is said, and where it does not hold they are not.
  So A = P(1 + r)ᵗ gives ln(A/P)/ln(1 + r) for t, only where A/P > 0 and 1 + r > 0, and e^(bx) = 1 gives 0,
  only where b ≠ 0. Each statement comes from the way a solution was found (decide.Asked): the range a row
  undoes to, a name divided by that may be 0 where the solution has a value, what the equation as typed is to
  have a value of there, and what is to be real. It is dropped, or a solution with it, only by a proof
  (decide.asks). Where nothing writes what is asked, or it is long, or no value of the names has all the
  solutions, as of |x| + |9x + 1| = c, the names are given in its place, once each solution is seen to be one
  at some values, and one of them not at others. Where a solution whose statements are met does not solve the
  equation at a point drawn for the names, the result is check-failed.
- Where a route answers such an equation, the method is asked what the same solutions ask (`_say_where`). That
  is said in place of the two remarks below, which hold no maths, or where neither is said: a/x = 3 gives
  a/3, only where a ≠ 0. Where the method does not give the same solutions the route's result stands as it is.
- A root with another name in it is one as the name is in general. Where the
  equation as typed divides by something with a name in it, and at some values of
  the names a root with a value makes that 0, as a/3 does for a/x = 3 where a is
  0, the result says that such a value is no solution
  (NOT_WHERE_IT_DIVIDES_BY_ZERO), and it says so too where parameters.py does not
  show that there are none. At other values the root as it is written may have no
  value, as 3/a has none where a is 0, and of that nothing is said.
- An equation with another name in it and its variable in one square root, as T = 2π√(L/g), or
  in one whole power of a·x + b, as A = P(1 + r)⁵, and nowhere else, is asked of the method before
  any route (stands.solutions, `is_in_one`). The roots of the power are as powers.py writes them, the
  plain one first. Where they are too long to list, the first is given if it is not too long itself, or
  the first two for an even power, and the result says that there are others (OTHERS_ARE_NOT_LISTED). So it is of the same power
  multiplied out, or as a factor, which is roots.py's.
- A root that a route gives of an equation with its variable under a root of an even index and another
  name in it, as of z = ln(x + √(x² + 1)), may be none where a square root would have to be what none is. The
  result says so (NOT_WHERE_A_ROOT_IS_NEGATIVE), unless each root is shown to be one wherever the
  equation has a value there (radicals.py), as a is of √x = √a.
- That the real roots alone are listed, and which numbers an equation leaves out, are
  said with nothing of the other names.
- When SymPy gives no finite list of roots over the complex numbers, or one
  that may be short (`reals.may_be_short`), as for (3/2)ˣ = 9/4, solve is
  tried over the real numbers (reals.py): |x| = 2, which SymPy does not
  undo over the complex numbers, gives x = −2, x = 2, and 2ˣ = 8, whose
  complex roots have no end, x = 3. The result then says that it lists the
  real solutions only (REAL_ONLY). An equation with no real root, as
  eˣ = −1, says no-real-solution, never no-solution; one SymPy cannot list,
  or one reals.py cannot be sure of, says cannot-solve. Each
  root is checked against the equation as typed, in its own variable, as
  any root is.
- An equation whose real roots have no end, as sin x = 0, gives them as
  families, each an offset plus a step times any whole number, as x = kπ,
  when SymPy's real solver gives families and families.py can hold each to
  the equation as typed; the result says what its whole number is, and
  whether it lists the real solutions only. Any other says cannot-solve.
- partial fractions writes a quotient of polynomials in the variable as a
  sum of quotients, each with a denominator SymPy cannot factor further over
  the rationals. Anything else says not-rational.
- substitute puts the replacement in place of the variable wherever it is
  free, so the derivative of x² with 2 in place of x is 4. The replacement
  is an expression; an equation, a list or a matrix in its place says
  arguments-do-not-fit.
- series gives the series of an expression in the variable about 0, each
  term whose power of the variable is at most the order, without its
  remainder: a sum of terms, each a number or a name other than the
  variable times a rational power of it, so a Laurent series about a pole,
  such as 1/x + x/6 + ... for 1/sin x, is given. It is worked out from the
  left of 0 and from the right, and the two must be the same: |x|, √(x²)
  and √x, whose series differ on the two sides, say no-series, as does
  anything with no series of powers, such as ln x or e^(1/x).
- integrate gives an antiderivative with no constant, and differentiates it
  and compares before it is given. One SymPy hands back undone says
  no-antiderivative.
- determinant, inverse, transpose, eigenvalues and row-reduce work on a
  matrix, as matrices.py says.
- approximate gives a value that is not rational as a decimal of DIGITS
  significant digits, or of more if more are asked for, and a rational value
  as itself, exact. Every digit of the decimal is shown to be right before
  it is given (decimals.py): it has fewer digits where fewer are shown, the
  value is an exact 0 where it is shown to be 0, and one whose digits are
  not shown, as one not told from 0 is, says could-not-do-this. A definite
  integral, a sum or a product SymPy cannot work out exactly is worked out
  in decimals; one that does not converge says so first, where SymPy can
  tell. The app rounds each decimal to the digits it shows
  (ExpressionCore's DecimalForm).
- A result that fails its check says check-failed and is not given.
- A result has one form. Its other forms come on a request of their own
  (`forms`), from that form alone: the decimal of DIGITS significant digits
  of one that is a number and not shown to have a rational real part and a
  rational imaginary one, as i has, such as 2√2, held to
  decimals.py as approximate's is, so an exact 0 where the number is shown
  to be 0 and no decimal where its digits are not shown, then its
  factored and its expanded forms, each where it differs from those before;
  an expanded form past the encoded form's bounds is not worked out.
  A rational number has no decimal from the engine: the app works it out
  from the exact value of a real one. Solutions, one or a list, have one
  other form, each with its decimal where it has one, unless none has
  (solutions.py). Any other result
  that is not an expression, such as a matrix or a list of eigenvalues, a
  family of solutions, and a result already approximate, have no other form.
"""

import sympy

from . import (
    build, coding, decide, decimals, families, gaps, inner, isolate, matrices, parameters, quotients, radicals,
    reals, roots, rows, samples, stands, state, write)
from .check import divides_by_zero, simplified_to_zero
from .remarks import (
    EVERY_EXCEPT, NOT_WHERE_A_ROOT_IS_NEGATIVE, NOT_WHERE_IT_DIVIDES_BY_ZERO, OTHERS_ARE_NOT_LISTED, REAL_ONLY)
from .sentences import Failed, key
from .templates import TEMPLATES, Untold, settle

DIGITS = 30
# What solve says where it refuses an equation: its own method is then asked.
REFUSED = ("cannot-solve", "check-failed", "could-not-do-this")
# What says why a root is none at some values of the other names, and not at which.
WHERE = {NOT_WHERE_A_ROOT_IS_NEGATIVE, NOT_WHERE_IT_DIVIDES_BY_ZERO}
# The highest order of a series that is given.
MAXIMUM_ORDER = 100
# The names of a line, and the sums under its roots, each of which is taken above 0 and below it in turn,
# for what is written to be shown to read as the line does (`_reads_as`): four make sixteen askings. And
# the terms that what is over a difference may come to once it is multiplied out there, past which it is not.
MOST_NAMES = 4
MOST_TERMS = 1000


def _variable(argument):
    if not isinstance(argument, sympy.Symbol):
        raise Failed("arguments-do-not-fit")
    return argument


def _solve(checks, equation, variable, typed):
    variable = _variable(variable)
    if not isinstance(typed, sympy.Equality):
        raise Failed("arguments-do-not-fit")
    # The equation as typed, with nothing cancelled, its templates worked out.
    entered = typed
    with sympy.evaluate(False):
        typed = typed.replace(lambda part: isinstance(part, TEMPLATES), lambda part: _worked(part, checks))
    if samples.always_equal(typed, variable):
        return _every_number(checks, entered, typed, equation, variable)
    # And with odd roots real.
    with sympy.evaluate(False):
        difference = _real_roots(sympy.Add(typed.lhs, sympy.Mul(-1, typed.rhs)))
        # What is under an odd root was worked out as that was made real.
        under = [_real_roots(power.base) for power in typed.atoms(sympy.Pow)]
    # A number that is divided by, as in 1/x + 0/(ln 4 − 2 ln 2) = 1, is told from 0
    # here, before the part it is in is worked out, which would drop it.
    if divides_by_zero(sympy.Tuple(difference, *under), variable, variable):
        raise Failed("cannot-solve")
    passed = len(checks.passed)
    try:
        found = None if checks.over_reals else _by_the_method(checks, typed, variable, passed, is_in_one=True)
        if found is None:
            found = _by_a_route(checks, equation, variable, typed, difference)
            _say_where(checks, typed, variable, found)
        return found
    except reals.TryReals:
        raise
    except Exception as error:  # noqa: BLE001 - one of SymPy's own is a refusal too; a cancel is no Exception
        if key(error, "solve") not in REFUSED:
            raise
        if not isinstance(error, Failed):
            # SymPy raised partway, and may have left its state half done.
            state.restore()
        found = _by_the_method(checks, typed, variable, passed)
        if found is None:
            raise
        return found


def _by_the_method(checks, typed, variable, passed, is_in_one=False):
    """The solutions of an equation that the routes refuse, or of one with other names and its variable
    `is_in_one` root or power, as solve's method shows them (stands.py): every one, each a root, with what is
    said beside them, and "no solution" where it shows that. None where it does not show them all."""
    if is_in_one and typed.free_symbols == {variable}:
        return None
    try:
        shown = stands.solutions(typed, variable, is_in_one)
    except stands.WrongRow as wrong:
        raise Failed("check-failed") from wrong
    except stands.Nowhere as nowhere:
        # A route has the same ones, or runs to the limit of time on the way to them.
        raise Failed("cannot-solve") from nowhere
    if shown is None:
        return None
    found, only_where, real, leaves_out = shown
    remark, kept = checks.remark, checks.passed[passed:]
    del checks.passed[passed:]
    if not found:
        raise Failed("no-real-solution" if real else "no-solution")
    checks.remark = {REAL_ONLY} if real else {OTHERS_ARE_NOT_LISTED} if leaves_out else frozenset()
    checks.only_where = only_where or ()
    if only_where is None:
        checks.remark |= _said_of(
            any(power.exp.is_negative and power.base.free_symbols for power in typed.atoms(sympy.Pow)),
            needs_a_sign=not radicals.is_shown_at_all(typed.lhs - typed.rhs, variable, found))
    try:
        # Eq is not to ask whether its sides are equal: at the solutions of
        # (tanh⁻¹(tanh⁻¹((cosh⁻¹ x)² + 1) + 2))³ = e it took 16 s over that.
        return [sympy.Eq(variable, root, evaluate=False) for root in roots.shown(checks, found, is_in_one)]
    except Failed:
        # A decimal that is not shown: the refusal is as it was.
        checks.remark, checks.only_where, checks.passed[passed:] = remark, (), kept
        return None


def _say_where(checks, typed, variable, found):
    """Has the roots of an equation with other names, as a route gives them, say exactly where they hold, in
    place of what says why they may not, where the method gives the same ones (stands.asked_of)."""
    if typed.free_symbols == {variable} or checks.remark - WHERE - {REAL_ONLY}:
        return
    only_where = stands.asked_of(typed, variable, [each.rhs for each in found], REAL_ONLY in checks.remark)
    if only_where is not None:
        checks.remark, checks.only_where = checks.remark - WHERE, only_where


def _by_a_route(checks, equation, variable, typed, difference):
    """The roots by the first route that takes the equation, as the docstring above says."""
    reading = None if checks.over_reals else parameters.read(difference, variable)
    if reading is not None and reading.factors == []:
        raise Failed("no-solution")

    def answer(found, read=reading, is_whole=True):
        # The roots, or a dictionary of them each with its factor.
        divides = read is not None and read.may_be_none(found)
        needs_a_sign = not checks.over_reals and not radicals.is_shown_at_all(difference, variable, found)
        if divides or needs_a_sign or not is_whole:
            checks.remark = _said_of(divides, needs_a_sign, is_whole)
        return [sympy.Eq(variable, root) for root in found]

    if not checks.over_reals and isinstance(equation, sympy.Equality) \
            and isolate.polynomial(difference, variable) is not None:
        # It has a value at every number, and a root at one or more.
        found = roots.written(_real_roots(equation), variable)
        return answer(roots.given(checks, difference, variable, found))
    if not checks.over_reals:
        polynomial = quotients.numerator(difference, variable)
        if polynomial is not None:
            if polynomial.degree() == 0:
                # Shown by dividing polynomials, and not on SymPy's word.
                raise Failed("no-solution")
            over = polynomial.as_expr()
            return answer(roots.given(checks, over, variable, roots.written(over, variable)))
        if reading is not None and reading.factors is not None and not difference.is_polynomial(variable):
            found = roots.of_factors(checks, reading.factors, variable)
            if found is None:
                # solveset would look for the roots of the same polynomials.
                raise Failed("cannot-solve")
            return answer(found.roots, is_whole=found.is_whole)
        multiplied_out = reading or parameters.of_a_polynomial(difference, variable, roots.factors_with_powers)
        if multiplied_out and multiplied_out.factors and roots.is_of_powers(multiplied_out.factors, variable):
            found = roots.of_factors(checks, multiplied_out.factors, variable)
            if found is not None:
                return answer(found.roots, multiplied_out, is_whole=found.is_whole)
    if checks.over_reals:
        checks.remark = {REAL_ONLY}
        found, none = reals.roots(_real_roots(equation), typed, variable), "no-real-solution"
    else:
        found, none = _complex_set(equation, variable), "no-solution"
        if (found is sympy.S.EmptySet or isinstance(found, sympy.FiniteSet)) \
                and reals.may_be_short(equation, variable):
            raise reals.TryReals(raised=False)
    if found is not sympy.S.EmptySet and not isinstance(found, sympy.FiniteSet):
        if checks.over_reals:
            return families.given(checks, found, typed, difference, variable)
        raise reals.TryReals(raised=False)
    kept = roots.each_once(
        [root for root in found if _defined(difference.subs(variable, root))
         and not (root.is_number and divides_by_zero(difference, variable, root))])
    if not kept:
        raise Failed(_said_of_none(typed, variable, checks.over_reals, none)
                     if samples.never_equal(typed, variable) else "cannot-solve")
    return answer(roots.given(checks, difference, variable, kept))


def _said_of_none(typed, variable, over_reals, none):
    """What an equation of which SymPy lists no solution says: cannot-solve where the method finds one
    (stands.py), check-failed where it finds a row of its own to be wrong, and otherwise `none`, which the
    method has shown or has not."""
    try:
        found, _ = stands.verdict(typed, variable, over_reals)
    except stands.WrongRow as wrong:
        raise Failed("check-failed") from wrong
    except stands.Nowhere as nowhere:
        # A route has the same ones, or runs to the limit of time on the way to them.
        raise Failed("cannot-solve") from nowhere
    return "cannot-solve" if found == stands.ROOT else none


def _said_of(divides, needs_a_sign=False, is_whole=True):
    """What is said of roots with other names in them: whether one is none where the
    equation divides by 0, or where a square root is to be negative, and whether they
    are all of the roots."""
    said = {NOT_WHERE_IT_DIVIDES_BY_ZERO} if divides else set()
    if not is_whole:
        return said | {OTHERS_ARE_NOT_LISTED}
    return said | {NOT_WHERE_A_ROOT_IS_NEGATIVE} if needs_a_sign else said


def _worked(template, checks):
    """A template worked out, though what holds it is left as typed."""
    with sympy.evaluate(True):
        return settle(template, checks)


def _complex_set(equation, variable):
    """The roots of `equation` over the complex numbers, as SymPy has them."""
    # SymPy decides some equations as they are built, as |x| = -1.
    if equation is sympy.S.true or equation is sympy.S.false:
        return sympy.S.Complexes if equation is sympy.S.true else sympy.S.EmptySet
    equation = _real_roots(equation)
    try:
        if equation.free_symbols == {variable} and all(side.is_polynomial(variable) for side in equation.args):
            return roots.of_polynomial(equation, variable)
        return sympy.solveset(equation, variable, sympy.S.Complexes)
    except reals.NO_WAY as error:
        raise reals.TryReals(raised=True) from error


def _without_odd_roots(value, variable):
    """`value` in a letter r whose power to the index of each odd root of the
    variable is the variable: ∛x, the real root or, of a number not real,
    the principal one, is r where x is r³. So what is true of every r is
    true of every number."""
    def exponent(part):
        with sympy.evaluate(True):
            found = part.exp.doit() if isinstance(part, sympy.Pow) and part.base == variable else None
        return found if isinstance(found, sympy.Rational) and found.q > 1 and found.q % 2 == 1 else None

    index = sympy.ilcm(1, 1, *(exponent(part).q for part in value.atoms(sympy.Pow) if exponent(part)))
    if index == 1:
        return value
    letter = sympy.Dummy("r")
    return value.replace(exponent, lambda part: letter ** (index * exponent(part))).subs(variable, letter**index)


def _real_roots(value):
    """`value` with each power to a rational exponent whose denominator is
    odd, as ∛x is, made the real power, as build.py makes such a power of a
    number: so ∛x = −2 has the root −8, and x = ∛(−8) as typed the root −2."""
    def real(part):
        with sympy.evaluate(True):
            return sympy.real_root(part.base, _exponent(part).q) ** _exponent(part).p
    return value.replace(_is_odd, real)


def _exponent(part):
    """What a power is to, worked out, where that is a number: as typed, 1/3 may be a power of 3 not yet
    worked out."""
    if not (isinstance(part, sympy.Pow) and part.exp.is_number):
        return None
    with sympy.evaluate(True):
        return part.exp.doit()


def _is_odd(part):
    """Whether a part is a power to a fraction whose denominator is odd: what the app reads as the real power
    of a real number below 0, and SymPy as the principal one."""
    found = _exponent(part)
    return isinstance(found, sympy.Rational) and found.q % 2 == 1 and found.q > 1


def _defined(value):
    """Whether a value has a finite value: a root at which the equation as
    typed divides by zero, as x²/x = 0 does at 0, is no root."""
    return not value.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo)


def _every_number(checks, entered, typed, equation, variable):
    """The answer to an equation whose sides are equal at every sample, once
    it is also shown to be true, SymPy having found it so as it built it or
    simplified the difference of its sides to zero: every-number when, as
    `entered`, it has a value at every one, and otherwise the numbers at
    which it has none, with EVERY_EXCEPT said of them. One not shown to be
    true says cannot-solve. `typed` is the equation with its templates worked
    out."""
    # As built, √x·∛x is a power to 5/6, which is not so of real odd roots.
    real = _real_roots(_without_odd_roots(typed, variable))
    if real != typed:
        equation = real if real is sympy.S.true else sympy.Eq(real.lhs, real.rhs)
    if equation is not sympy.S.true and not (
            isinstance(equation, sympy.Equality) and simplified_to_zero(equation.lhs - equation.rhs)):
        raise Failed("cannot-solve")
    found = gaps.found(entered, variable)
    if not found:
        raise Failed("every-number")
    checks.remark = {EVERY_EXCEPT}
    checks.passed.append("symbolically")
    return [sympy.Eq(variable, gap, evaluate=False) for gap in found]


def _simplify(checks, value, structure):
    """What SymPy simplifies `value` to, where that is equal to the line as the app reads it, and otherwise
    the line as it is read, simplified, with the powers SymPy would join left apart, as the docstring above
    says. `structure` is the line as it was sent.

    The rule of all that is done past SymPy's own answer: it never makes a refusal of a line that had an
    answer. Where what would be written is not shown to read as the line does, or anything on the way
    fails or raises, the reply is the line as it was typed, which is always equal to itself.

    The line is built as typed only where it holds a root or a power to what is no whole number, or SymPy's
    answer has a power that the app reads otherwise: building it so empties SymPy's cache, and the next
    request starts without it."""
    found = sympy.simplify(value)
    if not isinstance(value, sympy.Expr) or not (_holds_a_root(structure) or _is_read_otherwise(found)):
        return found
    try:
        typed = build.as_typed(structure)
        if not (_is_read_otherwise(typed) or _is_read_otherwise(found)):
            return found
        line = _with_templates_worked(structure, checks)
        typed = typed if line == structure else build.as_typed(line)
    except Exception as error:  # noqa: BLE001 - the line is then simplified as it was
        # What an integral, a sum, a product, a limit or a derivative in it comes to has no writing, or
        # was never worked out and is not now, as SymPy has 0 for 0 times one.
        _put_back(error)
        return found
    decide.forget()
    try:
        return _read_again(found, typed)
    except Exception as error:  # noqa: BLE001 - whatever stops the reading, the line as typed is its answer
        _put_back(error)
        return write.Written(line)
    finally:
        decide.forget()


def _put_back(error):
    """Puts SymPy's state back where it was SymPy that raised, as it may have left it half done."""
    if not isinstance(error, (Failed, coding.Refused, rows.Declined, Untold)):
        state.restore()


def _read_again(found, typed):
    """SymPy's answer `found` to a line, where it reads as the line `typed` does; or the line as it is read,
    simplified, written with its powers joined where that reads the same, and otherwise with each that
    would be read otherwise held apart. rows.Declined where the last is not shown to read as the line."""
    line = inner.constant(typed)
    if _reads_as(found, _in_lowest_terms(line)):
        return found
    # SymPy takes an odd root for a function it knows nothing of, and joins nothing with it. What it
    # leaves under one is taken again as it would be were it read.
    line = sympy.simplify(line).replace(rows.OddRoot, rows.odd_root)
    read = _in_lowest_terms(line)
    for writing in (found, read.replace(rows.OddRoot, lambda under, index: under ** (1 / index))):
        if _reads_as(writing, read):
            return writing
    apart = _apart(_with_whole_out(line))
    if not _reads_as(build.as_typed(write.write(apart)), read):
        raise rows.Declined("what is held apart is not shown to read as the line")
    return apart


def _with_templates_worked(structure, checks):
    """A structure with each integral, sum, product, limit and derivative in it, the whole of it among them,
    written as what it came to. Each was worked out as the line was settled, and that is kept
    (templates.settle), so none is worked out again."""
    if not isinstance(structure, list) or structure[0] in ("constant", "decimal"):
        return structure
    if structure[0] in build.OVER_A_VARIABLE:
        return write.write(settle(build.build(structure), checks))
    if structure[0] == "matrix":
        return ["matrix"] + [[_with_templates_worked(entry, checks) for entry in row] for row in structure[1:]]
    return [structure[0]] + [_with_templates_worked(child, checks) for child in structure[1:]]


def _holds_a_root(structure):
    """Whether a structure holds a root, or a power to what is no whole number typed as one. A square root
    alone, with whole powers, comes to no power whose denominator is odd."""
    if not isinstance(structure, list) or structure[0] in ("constant", "decimal"):
        return False
    if structure[0] == "root" or structure[0] == "pow" and not isinstance(structure[2], int):
        return True
    rows_of = structure[1:] if structure[0] == "matrix" else [structure[1:]]
    return any(_holds_a_root(child) for row in rows_of for child in row)


def _is_read_otherwise(value):
    """Whether what is built has a power in it that the app reads otherwise than SymPy does: one to a fraction
    whose denominator is odd, of what has a name in it."""
    return any(_is_odd(power) and power.base.free_symbols for power in value.atoms(sympy.Pow))


def _in_lowest_terms(value):
    """A line as it is read with each power of an odd root as rows.reduced has it, and the power and the
    index in their lowest terms, so that one power of one root has one writing: (⁹√u)³ is ∛u, whatever u
    is."""
    def is_shared(part):
        return part.is_Pow and isinstance(part.base, rows.OddRoot) and part.exp.is_Integer \
            and sympy.igcd(part.exp, part.base.args[1]) > 1

    def lowered(part):
        (under, index), shared = part.base.args, sympy.igcd(part.exp, part.base.args[1])
        return rows.odd_root(under, index / shared) ** (part.exp / shared)
    return rows.reduced(value).replace(is_shared, lowered)


def _reads_as(writing, read):
    """Whether `writing`, read as the app reads it, is shown to be equal to `read`, a line so read, at every
    real value of the names but 0. Where the two are not the same as they stand, each name is taken above 0
    and below it in turn, and so is each sum and each function under a root, as a name of its own: what is
    equal whatever that is, is equal. There a number times powers of the names is so many half turns from the numbers
    above 0 (`_turns`): an odd root of it is minus the root of its size where it is below 0, and SymPy's
    own power wherever else it is. What is left of each is powers of names above 0, which SymPy joins
    rightly, with numbers. Their difference is brought over one denominator and what is over it is
    multiplied out, the number of each term written by its size and its turns, so that one number has one
    writing: the two are equal where nothing is left. An odd root of anything else stays one
    (rows.odd_root), and is equal only to itself."""
    given = _in_lowest_terms(inner.constant(writing))
    if given == read:
        return True
    # A sum or a function under a root is taken above 0 and below it as a name is, where it is real
    # whatever its names are.
    roots = [power for each in (given, read) for power in each.atoms(sympy.Pow, rows.OddRoot)
             if isinstance(power, rows.OddRoot) or not power.exp.is_Integer]
    under = {factor.base if factor.is_Pow and factor.exp.is_Integer else factor
             for power in roots for factor in sympy.Mul.make_args(power.args[0])}
    sums = {each: sympy.Dummy() for each in sorted(under, key=str) if decide.is_real_valued(each)
            and (each.is_Add or each.is_Function and not isinstance(each, rows.OddRoot))}
    given, read = given.xreplace(sums), read.xreplace(sums)
    names = sorted(given.free_symbols | read.free_symbols, key=str)
    if len(names) > MOST_NAMES:
        return False
    above = [sympy.Dummy(positive=True) for _ in names]

    def parted(term):
        # A term as its half turns, its size and what else is in it.
        number, rest = term.as_independent(*above, as_Add=False)
        return _turns(number), sympy.Abs(number), rest

    def own(under, index):
        turns, size, rest = parted(under)
        if turns is None or not rest.is_positive:
            return rows.odd_root(under, index)
        turns, size = 1 - (1 - turns) % 2, (size * rest) ** (1 / index)
        return -size if turns == 1 else sympy.S.NegativeOne ** (turns / index) * size

    def turned(term):
        turns, size, rest = parted(term)
        return term if turns is None else sympy.S.NegativeOne ** turns * size * rest

    for signs in sympy.cartes(*[(-1, 1)] * len(names)):
        side = {name: sign * letter for name, sign, letter in zip(names, signs, above)}
        one, other = (_in_lowest_terms(each.xreplace(side).replace(rows.OddRoot, own)) for each in (given, read))
        if one == other:
            continue
        over = sympy.fraction(sympy.together(one - other))[0]
        if sympy.prod(len(part.args) for part in over.atoms(sympy.Add)) > MOST_TERMS:
            return False
        if sympy.Add(*map(turned, sympy.Add.make_args(sympy.expand(over, multinomial=False)))) != 0:
            return False
    return True


def _turns(number):
    """How many half turns from the numbers above 0 a number is, where it is made of those, of −1 and of i by
    products and powers to fractions alone: 0 for 2, 1 for −2, 1/2 for i, the sum of those of the factors of
    a product, and for a power its base's, from −1 to 1 as the principal power takes it, times the exponent.
    Two more or fewer is the same number. None for any other number."""
    if number.is_positive or number.is_negative:
        return sympy.Integer(bool(number.is_negative))
    if number.is_Mul:
        each = [_turns(factor) for factor in number.args]
        return None if None in each else sum(each)
    if number.is_Pow and number.exp.is_Rational:
        base = _turns(number.base)
        return None if base is None else (1 - (1 - base) % 2) * number.exp
    return sympy.S.Half if number == sympy.I else None


def _apart(part):
    """A line as it is read, with each power in it that would be read otherwise once it was written held as
    the app is to read it (write.Held), and nothing else of it made again, so that SymPy joins nothing more.
    A whole power of an odd root is the power to that fraction, which the app reads as it is: (∛a)² is
    a^(2/3). A power of SymPy's own to a fraction whose denominator is odd, of what may be below 0, is the
    principal one, which the app has no one power for: it is the whole power of a root of twice the index,
    as a^(2/3) is (⁶√a)⁴."""
    if part.is_Atom:
        return part
    root, count = part.args if part.is_Pow and part.exp.is_Integer else (part, sympy.S.One)
    if isinstance(root, rows.OddRoot):
        return write.Held(_apart(root.args[0]), abs(count) / root.args[1]) ** sympy.sign(count)
    if _is_odd(part) and inner.constant(part) != part:
        return write.Held(_apart(part.base), 1 / (2 * sympy.Integer(part.exp.q))) ** (2 * part.exp.p)
    return part.func(*map(_apart, part.args))


def _with_whole_out(line):
    """A line as it is read with what is whole taken out of each power of an odd root, above a quotient or
    under it as the power is: (∛a)⁴ is a·∛a, and 1/(∛a)⁴ is 1/(a·∛a), where rows.reduced has (∛a)²/a²."""
    def is_past(part):
        return part.is_Pow and isinstance(part.base, rows.OddRoot) and part.exp.is_Integer \
            and abs(part.exp) >= part.base.args[1]
    return line.replace(is_past, lambda part: rows.reduced(part) if part.exp > 0 else 1 / rows.reduced(1 / part))


def _integrate(checks, integrand, variable):
    variable = _variable(variable)
    return checks.antiderivative(sympy.integrate(integrand, variable), integrand, variable)


def _partial_fractions(_, value, variable):
    return sympy.apart(value, _variable(variable))


def _substitute(_, value, variable, replacement):
    variable = _variable(variable)
    if not isinstance(replacement, sympy.Expr) or isinstance(replacement, sympy.MatrixBase):
        raise Failed("arguments-do-not-fit")
    return value.subs(variable, replacement)


def _series(_, value, variable, order):
    variable = _variable(variable)
    if not isinstance(order, sympy.Integer) or not 1 <= order <= MAXIMUM_ORDER:
        raise Failed("arguments-do-not-fit")
    # SymPy takes a series from the right of 0 unless told otherwise.
    right, left = (sympy.series(value, variable, 0, int(order) + 1, dir=side).removeO() for side in ("+", "-"))
    if sympy.simplify(right - left) != 0:
        raise Failed("no-series")
    kept = []
    for term in sympy.Add.make_args(right):
        coefficient, power = term.as_coeff_exponent(variable)
        if coefficient.has(variable) or not power.is_Rational:
            raise Failed("no-series")
        if power <= order:
            kept.append(term)
    return sympy.Add(*kept)


def _approximate(_, value, count):
    if not isinstance(count, sympy.Integer) or not 1 <= count <= 1000:
        raise Failed("arguments-do-not-fit")
    if value.is_Rational:
        return value
    if value.free_symbols or not isinstance(value, sympy.Expr) or isinstance(value, sympy.MatrixBase):
        raise Failed("could-not-do-this")
    return decimals.decimal(value, max(DIGITS, int(count)))


OPERATIONS = {
    "simplify": _simplify,
    "expand": lambda _, value: sympy.expand(value),
    "factor": lambda _, value: sympy.factor(value),
    "partial-fractions": _partial_fractions,
    "solve": _solve,
    "differentiate": lambda _, value, variable: sympy.diff(value, _variable(variable)),
    "integrate": _integrate,
    "limit": lambda _, value: value,
    "sum": lambda _, value: value,
    "product": lambda _, value: value,
    "series": _series,
    "substitute": _substitute,
    "approximate": _approximate,
    **matrices.OPERATIONS,
}
# The count of arguments each takes, as its parameters in the table.
ARGUMENTS = {"simplify": 0, "expand": 0, "factor": 0, "partial-fractions": 1, "solve": 1, "differentiate": 1,
             "integrate": 1, "limit": 0, "sum": 0, "product": 0, "series": 2, "substitute": 2, "approximate": 1,
             "determinant": 0, "inverse": 0, "transpose": 0, "eigenvalues": 0, "row-reduce": 0}


def _settled(operation, expression, checks):
    """The expression with its templates worked out. For approximate, one
    SymPy cannot work out exactly is left for its decimal to be worked out
    numerically."""
    try:
        return settle(expression, checks)
    except Failed as failed:
        if operation == "approximate" and failed.key in ("no-antiderivative", "could-not-do-this"):
            return expression
        raise


def _is_own_template(operation, expression, arguments):
    """Whether `expression` is the template of `operation` by the variable it
    is given: a derivative to differentiate, or an indefinite integral to
    integrate, by its own variable. The operation then works the template
    out, and goes no further."""
    if operation == "differentiate" and isinstance(expression, sympy.Derivative):
        return expression.variable_count == ((arguments[0], 1),)
    if operation == "integrate" and isinstance(expression, sympy.Integral):
        return expression.limits == ((arguments[0],),)
    return False


def work(operation, expression, arguments, checks, typed):
    """The forms of the result of `operation`, each a SymPy object and whether
    it is approximate. What it checks, it records in `checks`. `typed` is the
    expression as typed, built with nothing worked out (build.as_typed),
    which solve checks its roots against, and for simplify the structure
    it was built from. Solve raises TryReals to be asked again with checks
    that are `over_reals`, which solve over the real numbers."""
    if len(arguments) != ARGUMENTS[operation]:
        raise Failed("arguments-do-not-fit")
    settled = _settled(operation, expression, checks)
    arguments = [settle(argument, checks) for argument in arguments]
    found = settled if _is_own_template(operation, expression, arguments) else \
        OPERATIONS[operation](checks, settled, *arguments, *([typed] if operation in ("solve", "simplify") else []))
    if operation == "approximate":
        return [(found, not found.is_Rational)]
    # A result with a decimal in it, as roots of which one is given as a
    # decimal are, is approximate, and has no other form.
    approximate = any(isinstance(item, sympy.Basic) and item.has(sympy.Float)
                      for item in (found if isinstance(found, list) else [found]))
    return [(found, approximate)]


def forms(value):
    """`value`, exact, then its other forms, each a SymPy object and whether
    it is approximate, as the docstring above says."""
    found = [(value, False)]
    if not isinstance(value, sympy.Expr) or isinstance(value, sympy.MatrixBase) or value.has(sympy.Float):
        return found
    decimal = decimal_of(value)
    if decimal is not None:
        found.append((decimal, decimal != 0))
    expanded = [] if _expands_past_bounds(value) else [sympy.expand(value)]
    for form in [sympy.factor(value)] + expanded:
        if all(form != other for other, approximate in found if not approximate):
            found.append((form, False))
    return found


def decimal_of(value):
    """The decimal of an expression that is a number, or an exact 0 where it
    is shown to be 0; None for any other, for a number whose digits are not
    shown, and for one whose real and imaginary parts are shown to be
    rational, as i is: a decimal of it would round nothing."""
    if not value.is_number or not value.is_finite or decimals.rational_parts(value) is not None:
        return None
    try:
        return decimals.decimal(value, DIGITS)
    except Failed:
        return None


def _expands_past_bounds(value):
    """Whether expanding `value` gives a power of a sum more terms than the
    encoded form holds nodes, as (a + b + c + d + e + f)^40 does: working
    that out takes minutes, and it could not be sent."""
    for power in value.atoms(sympy.Pow):
        base, exponent = power.args
        if isinstance(base, sympy.Add) and exponent.is_Integer and exponent > 1 \
                and sympy.binomial(len(base.args) + exponent - 1, exponent) > coding.MAXIMUM_NODES:
            return True
    return False
