"""The operations of the table in Sources/Operations/OperationTable.swift, by
their identifiers, each from built SymPy objects to a result's forms,
recording in the request's checks (check.py) how each root and
antiderivative was checked. The templates in the expression and the arguments
are worked out first (templates.py), so each operation works on what they
are worth; limit, sum and product are that and no more, as are
differentiate on a derivative and integrate on an indefinite integral, each
by its own variable.

- A line is built once as the app reads it (build.power), and every operation works on that but solve, and
  eigenvalues, whose roots are found as solve finds them. The
  app reads a power to a fraction whose denominator is odd, of a real number below 0, as the real power;
  SymPy reads it as the principal one, and joins the powers of one thing by rules that hold of principal
  roots alone: to it ∛a·⁶√a is √a, which the line is not where a is below 0. So an odd root of what has a
  name in it, and is not shown never to be below 0, is a function of its own (rows.OddRoot), which SymPy
  joins with no other power and which has its own slope, its own value and its power in lowest terms. The
  names are read as real numbers. What an operation gives is written for the app to read it as what it is
  (write.py): an odd root as one, and a power of SymPy's own to a fraction whose denominator is odd, of
  what may be below 0, as the whole power of a root of twice the index: √a·⁶√a, which is a^(2/3) to SymPy
  and would be read as (∛a)², is (⁶√a)⁴, and the principal cube root of −1 is (⁶√(−1))². That writing
  is right of a power that is the principal one, as one is that the building made or that SymPy joined of
  such. So where SymPy makes a power after the line is built that is not that, it is read again before
  it is written: a power whose exponent a value was put into (`_substitute`), what a limit, a sum, a
  product or an integral from one number to another came to, which are worked out with SymPy's own
  powers, each as it was (build.OWN, templates.settle), an antiderivative (templates.antiderivative), and
  what a series makes of a root (`_on_a_side`).
- simplify, expand and factor give what SymPy makes of the line so read. Expand and factor work by rules
  that hold of an odd root as of any name: ∛a·⁶√a stays as it is, and ∛a·⁵√a is a^(8/15). Simplify has
  rules that do not hold of every line, so what it gives of any is held to the line at points, and is the
  line as it is read where the two differ there (`_simplify`).
  Where SymPy fails at a line with an odd root in it, or gives what cannot be written, the result is the
  line as it was typed, which is equal to itself: a line that had an answer is not refused for the root.
  One with an integral, a sum, a product, a limit or a derivative typed in it is refused as it was, as
  that is not given back unworked.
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
  is cannot-solve; where it finds a row of its own to be wrong, check-failed; where it shows that there is none,
  or no real one, no-solution or no-real-solution; and where it shows nothing, cannot-solve, as SymPy's
  empty list shows nothing. Nor is SymPy asked where it would list some and leave others out
  (`reals.is_past_formulas`), as two of the seven of (ln x)⁷ − (ln x)² = 1, or 1 alone of the six of
  (x − 1)((ln x)⁵ + ln x − 3) = 0.
- A list SymPy gives of an equation of numbers that is no polynomial in the variable is given only where it is
  shown to be all of them (`_in_place_of`): where the method shows as many, or the equation has one at most. Otherwise
  the method's are given. Of one with other names a list the method does not have is refused where the equation has
  more solutions than it at numbers drawn for the names (stands.has_more_at_a_point). A root at which the equation has no
  value as typed is none, as 1 of tanh(tanh⁻¹ x) = 1.
- Where the routes above refuse an equation of numbers (cannot-solve, check-failed or could-not-do-this),
  or end in an exception of SymPy's own that is said as one of those, the method's solutions are given in
  their place, once it shows that each is one and that they are all of them: (ln x + 1)⁷ = 2 gives seven,
  written as the roots of x⁷ = 2 are, and ln x + ln(x + 3) = ln 10 gives 2. `roots.shown` lists them: exact
  and in order, or each a decimal whose digits are shown where one is long to read or comes of a root with
  no writing, as the nine of (ln x)⁹ + ln x = 1 do. A polynomial past the second degree that the equation
  comes to, in its variable or in a piece, has all its roots: with fractions for coefficients those that solve
  gives of it typed alone, as long as there, and with other real numbers those of the formula for a cubic, or
  isolated, as the five of (ln x)⁵ + ln x = π are. Past limits.MOST_WORK the refusal stands.
  The result says REAL_ONLY where the method worked on the real line, and no-solution or no-real-solution
  where that is what it shows. An equation that is true wherever it has a value, or divides by a number
  that is 0 or is not told from it, is not asked of it.
- One with another name in it is given the method's solutions in the same place. The names are read as real
  numbers, and the result says exactly where it holds (`checks.only_where`, which cases.of_one writes): at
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
  show that there are none.
- All that the solutions of such an equation are under is kept beside them (`checks.needs`, stands.Needs), what
  each has a value at too, as 3/a has where a ≠ 0. whole.py has the other cases of it, and writes where each holds.
  A power with a name in its exponent is not told of: T = a·rⁿ⁻¹ gives T with nothing said, and rⁿ⁻¹, typed or shown,
  has no value where r is 0 and n is below 1. No one statement of a name says that. Nor is Γ of a name, or a factorial.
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
  tried over the real numbers (reals.py): 2ˣ = 8, whose complex roots have
  no end, gives x = 3. The result then says that it lists the
  real solutions only (REAL_ONLY). An equation with no real root, as
  eˣ = −1, says no-real-solution, never no-solution; one SymPy cannot list,
  or one reals.py cannot be sure of, says cannot-solve. Each
  root is checked against the equation as typed, in its own variable, as
  any root is. An absolute value of what holds the variable is no route's: reals.py refuses it, and
  the method undoes it by its row and its rewrite, so |x| = 2 gives x = −2, x = 2.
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
  arguments-do-not-fit. What is shown of a name is not so of what is put in
  its place, as a² is never below 0 and (√t)² is: so the line is built with
  each odd root as it stands (`root_for`), and what is shown of each is asked
  once the replacement is in. A power whose exponent has the variable in it
  is read then too, as the line with the value in it would be were it typed:
  a^b with 1/3 for b is ∛a. Powers with a name in each that SymPy joined as
  the line was built, as a^b·a^(b/2) and (√a)^b, are read as the one power
  they were joined to.
- series gives the series of an expression in the variable about 0, each
  term whose power of the variable is at most the order, without its
  remainder: a sum of terms, each a number or a name other than the
  variable times a rational power of it, so a Laurent series about a pole,
  such as 1/x + x/6 + ... for 1/sin x, is given. It is worked out from the
  left of 0 and from the right, and the two must be the same: |x|, √(x²)
  and √x, whose series differ on the two sides, say no-series, as does
  anything with no series of powers, such as ln x or e^(1/x). Of a line with
  a power in it to a fraction whose denominator is odd, or with a root or an
  absolute value of another name, SymPy is given on each side only powers it
  reads as they are meant (`_on_a_side`): (√(c²) + x)² has 2x·√(c²) in it and
  not 2cx, and √(a(x − 1)) starts at √(−a). ∛x has no
  series of whole powers, ∛(x − 1) starts at −1, and the a^(2/3) that SymPy
  makes of the ∛(a²) of (x + ∛(a²))² is written to be read as that. Such a
  line whose first term is past the order has the series 0. Any other line is
  SymPy's own to take the series of.
- differentiate gives the derivative as it is written by hand where that is shorter: over one bottom, with what is on
  both the top and the bottom cancelled, and with the values that leaves out said (tidy.py, `_by_hand`). So does
  simplify of a line that is a derivative as it is typed.
- integrate keeps the bracket of a power of a bracket that stands alone or beside a multiple of its slope, where that is
  shorter, and says which letters it divides by are not to be 0 (brackets.py, `_by_hand`). So does simplify of a line
  that is an indefinite integral as it is typed.
- integrate gives an antiderivative with no constant, and differentiates it
  and compares before it is given, on both sides of 0 for each name. One SymPy
  hands back undone says no-antiderivative, and one of SymPy's that is not the
  line's on each side is worked out again from the line's root, where it has
  one (templates.antiderivative). SymPy has no rule for an odd root as the app reads one,
  so it is asked with each as its own power, of the whole and then term by
  term, and what it finds is held to the line as it is read
  (templates.antiderivative).
- simplify, which every line that is typed is asked with, gives a line of numbers with an integral in it that has no
  exact form, or none that has a writing, as a decimal of 15 significant digits or a few more, once each such integral
  is held to itself worked out a second way (`of_no_exact_form`, undone.py). Its result is approximate.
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
- An exact answer of any of them has no root of a number with a root in it that can be written without the outer one and
  no longer for it: √(3 + 2√2) is 1 + √2 (nested.py).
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
    brackets, build, coding, decide, decimals, families, gaps, isolate, lengths, matrices, nested, parameters, pieces,
    quotients, radicals, reals, roots, rows, samples, stands, state, tidy, undone, write)
from .check import divides_by_zero, same_at_points, simplified_to_zero
from .remarks import (
    EVERY_EXCEPT, NOT_WHERE_A_ROOT_IS_NEGATIVE, NOT_WHERE_IT_DIVIDES_BY_ZERO, OTHERS_ARE_NOT_LISTED, REAL_ONLY)
from .sentences import Failed, key
from .templates import TEMPLATES, antiderivative, settle

DIGITS = 30
# What solve says where it refuses an equation: its own method is then asked.
REFUSED = ("cannot-solve", "check-failed", "could-not-do-this")
# What says why a root is none at some values of the other names, and not at which.
WHERE = {NOT_WHERE_A_ROOT_IS_NEGATIVE, NOT_WHERE_IT_DIVIDES_BY_ZERO}
# The highest order of a series that is given.
MAXIMUM_ORDER = 100
# The operations whose result is to be equal to the line, so that the line as it was typed is a result of each.
EQUAL = ("simplify", "expand", "factor")
# The operations that work on a line with SymPy's own powers, and whose answers are to be read as the app
# reads them: solve, whose routes make an odd root real themselves, and eigenvalues, whose roots are found
# and held to their polynomial as solve's are.
OWN = ("solve", "eigenvalues")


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
        is_past = checks.over_reals and reals.is_past_formulas_inside(typed, variable)
        found = None if checks.over_reals and not is_past \
            else _by_the_method(checks, typed, variable, passed, is_in_one=not is_past)
        if found is None:
            found = _by_a_route(checks, equation, variable, typed, difference)
            _say_where(checks, typed, variable, found)
            if any(isinstance(each, sympy.Equality) and stands.has_no_value(typed, variable, each.rhs) for each in found):
                # As 1 has none in tanh(tanh⁻¹ x) = 1, which SymPy reads as x = 1.
                raise Failed("cannot-solve")
        return found
    except reals.TryReals:
        raise
    except Exception as error:  # noqa: BLE001 - one of SymPy's own is a refusal too; a cancel is no Exception
        if key(error, "solve") not in REFUSED:
            if isinstance(error, Failed) and error.needs is None and typed.free_symbols != {variable}:
                error.needs = _needs_of_none(typed, variable, error.key)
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
    shown = _shown(typed, variable, is_in_one)
    return None if shown is None else _as_shown(checks, shown, typed, variable, passed, is_in_one)


def _needs_of_none(typed, variable, said):
    """Every statement that an equation with other names in it has no solution under (stands.Needs), where a route says
    that it has none and the method shows it; or None."""
    try:
        shown = _shown(typed, variable)
    except Failed:
        return None
    if shown is None or shown[0] or shown[2] and said != "no-real-solution":
        return stands.needs_of_numbers(typed, variable)
    return shown[4]


def _shown(typed, variable, is_in_one=False):
    """What solve's method shows of an equation (stands.solutions)."""
    try:
        return stands.solutions(typed, variable, is_in_one)
    except stands.WrongRow as wrong:
        raise Failed("check-failed") from wrong
    except stands.Nowhere as nowhere:
        # A route has the same ones, or runs to the limit of time on the way to them.
        raise Failed("cannot-solve") from nowhere


def _as_shown(checks, shown, typed, variable, passed, is_in_one=False):
    """What `stands.solutions` shows, as solve gives it, or None where a decimal of it is not shown."""
    found, only_where, real, leaves_out, needs = shown
    remark, kept = checks.remark, checks.passed[passed:]
    del checks.passed[passed:]
    if not found:
        raise Failed("no-real-solution" if real else "no-solution", needs)
    checks.needs = needs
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
        checks.remark, checks.only_where, checks.needs, checks.passed[passed:] = remark, (), None, kept
        return None


def _say_where(checks, typed, variable, found):
    """Has the roots of an equation with other names, as a route gives them, say exactly where they hold, in
    place of what says why they may not, where the method gives the same ones (stands.asked_of). Where it does not
    they are refused if at numbers drawn for the names the equation has more than they are, and otherwise those of a
    polynomial, or of a quotient of two, hold where what is over the line is of their degree and they have a value, and
    of a quotient it is still said that one is none where it divides by 0. Of any other the names are said, but where
    what may not be so is said beside them."""
    if typed.free_symbols == {variable} or checks.remark - WHERE - {REAL_ONLY}:
        return
    only_where, checks.needs = stands.asked_of(
        typed, variable, [each.rhs for each in found], REAL_ONLY in checks.remark) or (None, None)
    if only_where is None and stands.has_more_at_a_point(typed, variable, len(found), REAL_ONLY in checks.remark):
        raise Failed("cannot-solve")
    if only_where is not None:
        checks.remark, checks.only_where = checks.remark - WHERE, only_where
    elif not checks.remark - WHERE and all(side.is_rational_function(variable) for side in typed.args):
        is_a_quotient = not all(side.is_polynomial(variable) for side in typed.args)
        upper = sympy.fraction(sympy.together(typed.lhs - typed.rhs))[0] if is_a_quotient else typed.lhs - typed.rhs
        times = sympy.LC(sympy.expand(upper), variable)
        if decide.is_zero(times):
            # The roots divide by it: sin² 1 + cos² 1 − 1 is 0, and SymPy takes what it is times for of the second degree.
            raise Failed("cannot-solve")
        checks.needs = stands.needs_of_every(typed, variable, [each.rhs for each in found], [times])
        checks.remark = checks.remark if checks.needs is None or is_a_quotient else frozenset()
    elif not checks.remark:
        checks.needs = stands.needs_of_numbers(typed, variable)
    if checks.needs is None and not checks.remark:
        checks.only_where = [coding.Name(name) for name in sorted(map(str, typed.free_symbols - {variable}))]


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
        found = reals.roots(_real_roots(equation), typed, variable)
    else:
        if reals.is_past_formulas(equation, variable):
            # The method is asked in its place.
            raise Failed("cannot-solve")
        found = _complex_set(equation, variable)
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
        raise Failed(_said_of_none(typed, variable, checks.over_reals)
                     if samples.never_equal(typed, variable) else "cannot-solve")
    # A polynomial that SymPy is asked of has as many roots by its formula as its degree.
    if typed.free_symbols == {variable} and not difference.is_polynomial(variable):
        instead = _in_place_of(checks, kept, typed, variable)
        if instead is not None:
            return instead
    return answer(roots.given(checks, difference, variable, kept))


def _in_place_of(checks, listed, typed, variable):
    """What is given in place of the solutions SymPy lists of an equation of numbers, or None where they are given,
    which is where they are shown to be all of them: solve's method shows as many, each once, or the equation has no
    more than one (stands.is_one_to_one). Where the method has others, or shows that there are none, it is what
    the method says. Where it shows nothing the real ones are looked for, and where those are not shown to be all of them
    either there is no answer."""
    shown, over_reals = _shown(typed, variable), checks.over_reals
    if shown is not None and len(shown[0]) == len(listed) and (over_reals or not shown[2]):
        # Looked for over the real numbers, and shown to be the complex ones too, as 0 is of x·sec x = 0.
        checks.remark = checks.remark if shown[2] else frozenset()
        return None
    if len(listed) == 1 and stands.is_one_to_one(typed, variable, over_reals):
        return None
    found = None if shown is None else _as_shown(checks, shown, typed, variable, len(checks.passed))
    if found is None:
        raise Failed("cannot-solve") if over_reals else reals.TryReals(raised=False)
    return found


def _said_of_none(typed, variable, over_reals):
    """What an equation of which SymPy lists no solution says: that there is none, or no real one, where the
    method shows that (stands.py), check-failed where it finds a row of its own to be wrong, and otherwise
    cannot-solve, as SymPy's empty list shows nothing."""
    try:
        found, real = stands.verdict(typed, variable, False)
        if over_reals and found != stands.NONE:
            found, real = stands.verdict(typed, variable, True)
    except stands.WrongRow as wrong:
        raise Failed("check-failed") from wrong
    except stands.Nowhere as nowhere:
        # A route has the same ones, or runs to the limit of time on the way to them.
        raise Failed("cannot-solve") from nowhere
    return "cannot-solve" if found != stands.NONE else "no-real-solution" if real else "no-solution"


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
        return settle(template, checks, None)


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
    found, factors = gaps.found(entered, variable)
    needs = stands.needs_of_every(entered, variable, found, factors) if typed.free_symbols != {variable} else None
    if factors and needs is None:
        raise Failed("cannot-solve")
    if not found:
        raise Failed("every-number", needs)
    checks.needs = needs
    checks.remark = {EVERY_EXCEPT}
    checks.passed.append("symbolically")
    return [sympy.Eq(variable, gap, evaluate=False) for gap in found]


def _simplify(checks, value):
    """What SymPy simplifies `value` to, each entry of a matrix by itself. Not every rule of its simplify
    holds: to it ¹²√(eᵇ − 1) is ¹²√(−1)·¹²√(1 − eᵇ), and cosh π + i·sinh π is √2·cosh(5π/4). So what it gives
    is held to the line at points drawn for the names (check.same_at_points), and where the two are not found
    equal there the result is the line as it is read. A line with a name in it is held as a number is, since
    a·(cosh π + i·sinh π) has the same fault, and it took 0.6 s of the 13.3 s that 577 such drawn at random
    took. What expand and factor give is not held: of 4,800 lines each neither made another number of one, and
    it would take expand of those 577 twice as long and factor half as long again."""
    found = sympy.simplify(value)
    if isinstance(value, sympy.MatrixBase) and isinstance(found, sympy.MatrixBase) and found.shape == value.shape:
        return type(found)(*value.shape, [_held_to(checks, *each) for each in zip(found, value)])
    return _held_to(checks, found, value)


def _held_to(checks, found, line):
    """`found` where it is the line, or the two are equal at points; the line where they are not. What has no
    writing is no result, and is not worked out at points, which can take long of what an integral came to."""
    if found == line or not isinstance(line, sympy.Expr) or not isinstance(found, sympy.Expr):
        return found
    try:
        write.write(found, True)
    except Failed:
        return found
    return found if same_at_points(found, line, checks.points, is_by_size=True) else line


def _expand(_, value):
    """`value` multiplied out. SymPy multiplies out a power of a sum to a fraction past 1 as the whole power
    times the rest, and has no such rule for an odd root as the app reads one: so a power of an odd root of
    a sum past its index is made that first, as (∛u)⁵ is u·(∛u)² and 1/(∛u)⁴ is 1/(u·∛u)."""
    def is_past(part):
        return part.is_Pow and isinstance(part.base, rows.OddRoot) and part.exp.is_Integer \
            and part.base.args[0].is_Add and abs(part.exp) > part.base.args[1]

    def parted(part):
        (under, index), count = part.base.args, abs(part.exp)
        return (under ** (count // index) * part.base ** (count % index)) ** sympy.sign(part.exp)
    return sympy.expand(value.replace(is_past, parted) if isinstance(value, sympy.Basic) else value)


class Printed(rows.OddRoot):
    """An odd root that prints as its own power does, and is one in all else (`_factor`)."""

    def _sympystr(self, printer):
        return printer._print(self.args[0] ** (1 / self.args[1]))


def _factor(_, value):
    """`value` factored. SymPy puts the generators of a polynomial in the order of what each prints as, and
    draws the points it factors at from its seeded generator in that order: an odd root (rows.OddRoot)
    prints as no power does. So each prints as its own power while the line is factored, and a line whose
    odd roots are each one power of SymPy's is factored at the points that power would be:
    b² + a⁶/²⁰√(ab − 1) + ¹⁶√(−a)·¹³√(a³)·b^(5/6) took 20 s otherwise, and 4 thousandths of one so."""
    if not isinstance(value, sympy.Basic) or not value.has(rows.OddRoot):
        return sympy.factor(value)
    return sympy.factor(value.replace(rows.OddRoot, Printed)).replace(Printed, rows.OddRoot)


def _joined(value):
    """A result with the odd roots of one thing in each product of it joined (build.joined), each item of a
    list by itself."""
    if isinstance(value, list):
        return [_joined(item) for item in value]
    return build.joined(value) if isinstance(value, sympy.Basic) else value


def root_for(operation):
    """How an odd root of what has a name in it is built for an operation (build.power): as the app reads
    it, with what is shown of it (rows.odd_root); for substitute as it stands, since what is shown of a
    name is not so of what is put in its place; and for one of OWN as SymPy's own power."""
    return None if operation in OWN else rows.OddRoot if operation == "substitute" else rows.odd_root


def _integrate(checks, integrand, variable):
    return antiderivative(integrand, _variable(variable), checks)


def _partial_fractions(_, value, variable):
    return sympy.apart(value, _variable(variable))


class Raised(sympy.Function):
    """A power whose exponent has in it the name a value is put for, held unmade while the value is put in
    (`_substitute`): SymPy would make its own power of it there, the principal one."""
    nargs = 2


def _substitute(_, value, variable, replacement):
    """`value` with `replacement` for `variable`. What is shown of a name is not so of what is put in its
    place, so each odd root is made again once that is in (rows.odd_root). A power whose exponent has the
    variable in it is read then too, as the line with the value in it would be were it typed (build.power):
    with 1/3 for b, a^b is ∛a, the real root."""
    variable = _variable(variable)
    if not isinstance(replacement, sympy.Expr) or isinstance(replacement, sympy.MatrixBase):
        raise Failed("arguments-do-not-fit")
    # Asked once of the line, so that one with nothing to read again costs what it did.
    parts = value.atoms(sympy.Pow, rows.OddRoot)
    is_held = any(part.is_Pow and part.exp.has(variable) for part in parts)
    if is_held:
        value = value.replace(lambda part: part.is_Pow and part.exp.has(variable), lambda part: Raised(*part.args))
    put = value.subs(variable, replacement)
    if not is_held and not any(isinstance(part, rows.OddRoot) for part in parts):
        return put
    return put.replace(lambda part: isinstance(part, (Raised, rows.OddRoot)),
                       lambda part: (build.power if isinstance(part, Raised) else rows.odd_root)(*part.args),
                       simultaneous=False)


def _series(checks, value, variable, order):
    variable = _variable(variable)
    if not isinstance(order, sympy.Integer) or not 1 <= order <= MAXIMUM_ORDER:
        raise Failed("arguments-do-not-fit")
    # SymPy takes a series from the right of 0 unless told otherwise.
    if value.has(rows.OddRoot) or any(_is_odd(part) or _is_of_a_name(part, variable)
                                      for part in value.atoms(sympy.Pow, sympy.Abs)):
        # By its first term before all of them: SymPy took over a minute over the series of a quotient of five
        # roots of what is 0 at 0, whose first term is past the order. SymPy is asked for the terms before the
        # next whole power, so where the first is at that or past it there are none, on either side. One to a
        # fraction before it is no term of a series of whole powers.
        above = sympy.Dummy(positive=True)
        first = _first_power(value.subs(variable, above), above)
        if first is not None and first >= order + 1:
            return sympy.S.Zero
        if first is not None and not first.is_Integer:
            raise Failed("no-series")
        # Each side is made ready before the series of either is taken: one with no series says so at once.
        (line, right), (other, left) = (_on_a_side(value, variable, sign) for sign in (1, -1))
        right = right(int(order))
        # A line that is one about 0 has one series there: SymPy could take ten times as long as over that to
        # work out the other side's, which it writes otherwise, and to show that the two are the same.
        left = right if line == other and _is_one_about_0(line, variable) else left(int(order))
        if right != left and not same_at_points(right, left, checks.points):
            # Two that differ at a point are not one, and SymPy can take long to simplify their difference.
            raise Failed("no-series")
    else:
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


def _is_of_a_name(part, variable):
    """Whether a part is a root, or an absolute value, of what has a name in it other than `variable`: which
    of its values it has turns on whether that name is above 0 or below it."""
    is_one = isinstance(part, sympy.Abs) or part.is_Pow and part.exp.is_Rational and not part.exp.is_Integer
    return is_one and part.args[0].free_symbols - {variable} != set()


def _is_one_about_0(line, variable):
    """Whether a line is, by what it is made of, a quotient of two power series about 0, so that it has the
    same series on each side: of sums, products and whole powers of such, a power to a fraction of one that
    is a number above 0 at 0, and e to one, or a sine or the like of one, that has a value at 0."""
    if not line.has(variable) or line == variable:
        return True
    if not all(_is_one_about_0(part, variable) for part in line.args):
        return False
    if line.is_Add or line.is_Mul or line.is_Pow and line.exp.is_Integer:
        return True
    if line.is_Pow:
        return bool(line.exp.is_Rational and line.base.subs(variable, 0).is_positive)
    return isinstance(line, (sympy.exp, sympy.sin, sympy.cos, sympy.sinh, sympy.cosh)) \
        and not line.args[0].subs(variable, 0).has(sympy.zoo, sympy.nan, sympy.oo, sympy.AccumBounds)


def _on_a_side(value, variable, sign):
    """The line in the variable as SymPy is given it on one side of 0, and what gives, for an order, its
    series there: of a line with a power in it to a fraction whose denominator is odd, or with a root or an
    absolute value of another name (`_is_of_a_name`): the variable is there `sign` times a number above 0.
    SymPy takes a name in a series for a number above 0, and so makes a^(2/3) of ∛(a²), a of √(a²) and of
    |a|, and i·√a·√(1 − x) of √(a(x − 1)); it joins the roots of −1 that it takes out of two roots into one
    that the app reads otherwise; and it has no series of an odd root as the app reads one. So it is given
    none of those to read:

    - a root, or a power to a fraction, of what is u₀ at 0, where that has a name in it, is that of u₀
      times the same power of 1 + (u − u₀)/u₀, which is 1 at 0, so that SymPy's own power of it is the one
      meant, whatever the names are. But an even root of what is real at 0, may be below 0 there and has an
      i in it past 0, as of a + i·x, has another value on each side of 0 where a is below 0, and no series;
    - an absolute value of what is u₀ at 0, and not 0 there, is |u₀| times u/u₀, which is 1 at 0, where
      that is shown to be real just past 0. Where it is not, as of |a + i·x|, no series is given;
    - an odd root of what is a number at 0 is a power with that number's sign; of what is 0 there, or has
      no value, one with the sign of the first term of what is under it, or of what that tends to, where
      either has one; and is otherwise made again with the variable above 0 (rows.odd_root). Where it is
      still an odd root, as of x·sin(1/x), the line has no series of powers;
    - but an odd root of what is real at 0 and is not shown to be real just past it, as of i·x − 1, is not
      the real root there: it stays an odd root, or is the principal power where what is under it is not
      real at 0 either;
    - each power to a fraction, and each absolute value, with no variable in it, of what has a name in it, is
      a name of its own while the series is taken, and is put back after as it was: but one whose
      denominator is odd, of what is real and never below 0, of which the real power is the principal one;
    - and a power of what has a name in it that SymPy makes on the way, as it joins those, is read as the
      app reads it written (build.power). One of a number is the principal one, as SymPy joins the roots
      of −1 that it takes out of two roots of numbers below 0."""
    above = sympy.Dummy(positive=True)

    def is_root(part):
        return isinstance(part, rows.OddRoot) or part.is_Pow and part.exp.is_Rational and not part.exp.is_Integer

    def near(part):
        if isinstance(part, sympy.Abs):
            under, first = part.args[0], part.args[0].subs(above, 0)
            is_told = first != 0 and not first.has(sympy.zoo, sympy.nan, sympy.oo)
            ratio = under / first if is_told else under
            if not decide.is_real_valued(ratio) and not _is_real_past_0_as_at_0(ratio, above):
                raise Failed("no-series")
            return abs(first) * ratio if is_told else part
        under, count = (part.args[0], 1 / part.args[1]) if isinstance(part, rows.OddRoot) else part.args
        first = under.subs(above, 0)
        if first.free_symbols and not first.has(sympy.zoo, sympy.nan, sympy.oo):
            if part.is_Pow and under.has(sympy.I) and decide.is_real_valued(first) \
                    and not decide.is_never_below_0(first) and not decide.is_real_valued(under):
                raise Failed("no-series")
            return (rows.odd_root(first, part.args[1]) if isinstance(part, rows.OddRoot) else first ** count) \
                * (1 + (under - first) / first) ** count
        if not isinstance(part, rows.OddRoot):
            return part
        if not (first.is_extended_positive or first.is_extended_negative):
            try:
                first = under.as_leading_term(above)
                first = first if first.is_positive or first.is_negative else sympy.limit(first, above, 0, "+")
            except (NotImplementedError, ValueError, sympy.PoleError):
                first = sympy.S.Zero
        if first.is_extended_positive or first.is_extended_negative:
            return under ** count if first.is_extended_positive else -(-under) ** count
        return rows.odd_root(*part.args)

    there, roots = value.subs(variable, sign * above), None
    while roots != []:
        # Each odd root as it stands, before anything in it is made again.
        roots = [root for root in there.atoms(rows.OddRoot) if root.has(above)]
        for root in roots:
            under, first = root.args[0], root.args[0].subs(above, 0)
            # About a number above 0 the principal root is the real one, and is so just off the real line.
            if first.is_positive or _is_real_past_0_as_at_0(under, above):
                continue
            if not (under.is_extended_real is False or first.is_number and first.is_extended_real is False):
                raise Failed("no-series")
            there = there.xreplace({root: under ** (1 / root.args[1])})
            break
        else:
            roots = []
    there = there.replace(lambda part: part.has(above) and (is_root(part) or _is_of_a_name(part, above)), near,
                          simultaneous=False)
    if any(root.has(above) for root in there.atoms(rows.OddRoot)):
        raise Failed("no-series")
    line, names = there.xreplace({above: sign * variable}), {}
    there = there.replace(
        lambda part: isinstance(part, sympy.Abs) and not part.has(above) and part.free_symbols
        or part.is_Pow and is_root(part) and not part.has(above) and not part.base.is_number
        and not (part.exp.q % 2 and decide.is_real_valued(part.base) and decide.is_never_below_0(part.base)),
        lambda part: names.setdefault(part, sympy.Dummy()), simultaneous=False)

    def series(order):
        found = sympy.series(there, above, 0, order + 1, dir="+").removeO().replace(
            lambda part: part.is_Pow and not part.base.is_number, lambda part: build.power(*part.args),
            simultaneous=False)
        for power, name in reversed(names.items()):
            found = found.xreplace({name: power})
        found = found.subs(above, sign * variable).replace(rows.OddRoot, rows.odd_root, simultaneous=False)
        if found.has(sympy.zoo, sympy.nan):
            raise Failed("no-series")
        return found
    return line, series


# The functions that are 0 at 0 and have the slope 1 there: one of what is small is as small.
SMALL_OF_SMALL = (sympy.sin, sympy.tan, sympy.asin, sympy.atan, sympy.sinh, sympy.tanh, sympy.asinh, sympy.atanh)


def _first_power(part, above):
    """The power of `above`, a number above 0, that the first term of a part's series about 0 is to, where
    that is told with nothing worked out: of a product the sum of its factors', of a power to a fraction, or
    an odd root, that many times that of what is under it, of a sum its least where one term alone has it,
    so that nothing cancels it, and of a function that is as small as what it is of, that one's where it is
    above 0. None for anything else: SymPy's own search for a first term does not end at a sum that is 0 and
    is not seen to be."""
    if not part.has(above) or part == above:
        return sympy.Integer(part == above)
    if part.is_Add or part.is_Mul:
        each = [_first_power(item, above) for item in part.args]
        if None in each:
            return None
        return sum(each) if part.is_Mul else min(each) if each.count(min(each)) == 1 else None
    inner = _first_power(part.args[0], above)
    if isinstance(part, rows.OddRoot) or part.is_Pow and part.exp.is_Rational:
        return None if inner is None else inner * (part.exp if part.is_Pow else 1 / part.args[1])
    return inner if type(part) in SMALL_OF_SMALL and inner is not None and inner > 0 else None


def _is_real_past_0_as_at_0(under, above):
    """Whether what is under an odd root is real just past 0, where `above` is a number above 0, wherever it
    is real at 0: the root at 0 is then the root there. It is so where what it asks of the names to be real
    (decide.real_where) is, at 0, what it asks there, each as what is to be above 0 or is not to be 0, but
    for what is so at 0 with room. Where that is not told, or one of them is not so at 0, it is not shown.
    A power with no variable in it, of what is real and never below 0, is real, and is a name of its own
    for the asking: of (a⁻²)^(2/3) that is not otherwise told."""
    names = {}

    def named(part):
        if part.is_Atom or not part.free_symbols:
            return part
        if not part.has(above) and part.is_Pow and part.exp.is_Rational \
                and decide.is_real_valued(part.base) and decide.is_never_below_0(part.base):
            return names.setdefault(part, sympy.Dummy())
        return part.func(*map(named, part.args))

    def asked_at_0(part):
        asked = decide.real_where(part)
        if asked is None or decide.is_unsaid(asked):
            return None
        kept = set()
        for one in asked:
            at_0 = (one.value - one.bound if one.relation == decide.NE else decide.bounded(one)[0]).subs(above, 0)
            if at_0.free_symbols:
                kept.add((-at_0 if one.relation == decide.NE and at_0.could_extract_minus_sign() else at_0,
                          one.relation == decide.NE))
            elif not (at_0.is_nonzero if one.relation == decide.NE else at_0.is_positive):
                return None
        return kept

    under = named(under)
    first, asked = under.subs(above, 0), asked_at_0(under)
    return asked is not None and asked == (set() if first.has(sympy.zoo, sympy.nan, sympy.oo) else asked_at_0(first))


def _approximate(_, value, count):
    if not isinstance(count, sympy.Integer) or not 1 <= count <= 1000:
        raise Failed("arguments-do-not-fit")
    if value.is_Rational:
        return value
    if value.free_symbols or not isinstance(value, sympy.Expr) or isinstance(value, sympy.MatrixBase):
        raise Failed("could-not-do-this")
    return decimals.decimal(value, max(DIGITS, int(count)))


def _where_it_holds(checks, operation, arguments, found):
    """Has the result `found` say where it holds, where an integral in the line asks something of the letters in it for
    the line to have no pole between its ends (templates.py): with what is said of it already, or in place of that by
    the names alone where the two are too much to say. What Substitute puts in for a name is put in there too, and each
    solution for what an equation is solved for. Failed where what is asked never holds of a solution; where it does not
    of what is put in, that is left to be said (`checks.is_met`) once the line has been worked out with it in place, as
    it may have no value there."""
    asked = list(dict.fromkeys(checks.asked))
    if operation == "substitute" and arguments[1] in pieces.INFINITIES:
        # The line with ∞ put in it is worked out as well (__init__._worked), and says whether it has a value.
        return
    if operation in ("substitute", "solve") and any(arguments[0] in one.value.free_symbols for one in asked):
        put = [arguments[1]] if operation == "substitute" else _solutions(found)
        each = [_put_in(asked, arguments[0], value) for value in put]
        if None in each and operation == "substitute":
            checks.is_met = False
            return
        if None in each:
            raise Failed("check-failed")
        asked = [one for those in each for one in those]
    if not asked:
        return
    added = pieces.said(list(dict.fromkeys(asked)))
    both = [*checks.only_where, *(one for one in added if one not in checks.only_where)]
    if len(both) > coding.MAXIMUM_STATEMENTS or any(isinstance(one, str) for one in both):
        both = [coding.Name(name) for name in sorted({name for one in both for name in build.names(one)})]
    checks.only_where = both


def _solutions(found):
    """What each solution is; or Failed of a family of them, which goes on past any end."""
    if not isinstance(found, list) or not all(isinstance(each, sympy.Equality) for each in found):
        raise Failed("check-failed")
    return [each.rhs for each in found]


def _put_in(asked, variable, replacement):
    """What is asked with `replacement` for a name, or None where it never holds of that."""
    return decide.both(*(decide.asks(one.value.subs(variable, replacement), one.relation, one.bound) for one in asked))


# What a line says that its decimal is then looked for of.
NO_EXACT_FORM = ("no-antiderivative", "could-not-do-this", "check-failed", "too-large")


def _integrals(structure):
    """Each integral in a structure that is no matrix."""
    if isinstance(structure, list) and structure[0] not in ("constant", "decimal", "matrix"):
        if structure[0] == "integral":
            yield structure
        for part in structure[1:]:
            yield from _integrals(part)


def of_no_exact_form(structure, checks):
    """The decimal of a line of numbers with an integral in it that has no exact form SymPy finds, or none the app can
    write, each integral in it held to itself worked out a second way (undone.py); or None."""
    root = root_for("approximate")
    try:
        line = build.build(structure, True, root)
        # One that SymPy leaves out as the line is built, as of s + d − d, may have no value, and then nor has the line.
        is_whole = all(line.has(build.build(each, True, root)) for each in _integrals(structure))
        found = undone.decimal(line) if is_whole else None
    except Exception as error:  # noqa: BLE001 - what SymPy fails at here leaves what the line failed with
        if not isinstance(error, Failed):
            state.restore()
        return None
    if found is not None:
        checks.passed.append("numerically")
    return found


OPERATIONS = {
    "simplify": _simplify,
    "expand": _expand,
    "factor": _factor,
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
        return settle(expression, checks, root_for(operation))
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
        # The limits of an integral of an integral are both here, the inner one's first.
        return expression.limits[-1] == (arguments[0],)
    return False


def work(operation, expression, arguments, checks, typed):
    """The forms of the result of `operation`, each a SymPy object and whether
    it is approximate. What it checks, it records in `checks`. `typed` is the
    expression as typed, built with nothing worked out (build.as_typed),
    which solve checks its roots against, and for any other operation the
    structure it was built from. Solve raises TryReals to be asked again with
    checks that are `over_reals`, which solve over the real numbers. Where
    SymPy fails at a line with an odd root in it, or gives what cannot be
    written, the result of an operation that is to be equal to the line
    (EQUAL) is the line as it was typed, unless something in it was to be
    worked out first."""
    if len(arguments) != ARGUMENTS[operation]:
        raise Failed("arguments-do-not-fit")
    settled = _settled(operation, expression, checks)
    if operation not in OWN:
        settled = _joined(settled)
    arguments = [settle(argument, checks, root_for(operation) and rows.odd_root) for argument in arguments]
    # A line with an integral, a sum, a product, a limit or a derivative typed in it is no answer as it was typed.
    is_its_own = operation in EQUAL and isinstance(settled, sympy.Basic) and settled.has(rows.OddRoot) \
        and not expression.has(*TEMPLATES)
    try:
        if not _is_own_template(operation, expression, arguments):
            found = _of_the_piece(checks, operation, settled, expression)
            if found is None:
                found = OPERATIONS[operation](checks, settled, *arguments, *([typed] if operation == "solve" else []))
        else:
            found = settled
            if operation == "integrate":
                # The antiderivative worked out last is the operation's own, and so is how it was checked.
                checks.passed.append(checks.passed[-1])
        if operation == "approximate":
            return [(found, not found.is_Rational)]
        if operation not in OWN:
            found = _joined(_out_of_pieces(checks, operation, found, expression, arguments))
            found = _by_hand(checks, operation, found, settled, expression, arguments)
        # A result with a decimal in it, as roots of which one is given as a
        # decimal are, is approximate, and has no other form.
        approximate = any(isinstance(item, sympy.Basic) and item.has(sympy.Float)
                          for item in (found if isinstance(found, list) else [found]))
        if not approximate:
            found = _without_nested_roots(found)
        if is_its_own:
            # What cannot be written is no result either.
            found = write.Written(write.write(found, True))
        _where_it_holds(checks, operation, arguments, found)
    except Exception as error:  # noqa: BLE001 - of a line with an odd root in it, the line is its own answer
        if not is_its_own:
            raise
        if not isinstance(error, Failed):
            # SymPy raised partway, and may have left its state half done.
            state.restore()
        found, approximate = write.Written(typed), False
    return [(found, approximate)]


def _without_nested_roots(found):
    """`found`, one answer or a list of them, with no root in a root where one can be written without (nested.py)."""
    try:
        return nested.plain(found)
    except Exception:  # noqa: BLE001 - what SymPy fails at here leaves the answer as it was found
        state.restore()
        return found


def _by_hand(checks, operation, found, settled, expression, arguments):
    """`found` as it is written by hand where that is shorter: of a derivative one quotient with what cancels cancelled
    (tidy.py), and of an integral each power of a bracket kept (brackets.py), with what is said of the values either
    leaves out. It is so of one asked for and of one typed as the whole line."""
    try:
        if operation == "differentiate" or operation == "simplify" and isinstance(expression, sympy.Derivative):
            return _tidied(checks, operation, found, settled, expression, arguments)
        if operation == "integrate" or operation == "simplify" and isinstance(expression, sympy.Integral):
            return _in_brackets(checks, operation, found, settled, expression, arguments)
    except Exception:  # noqa: BLE001 - what SymPy fails at here leaves the answer as it was found
        state.restore()
    return found


def _tidied(checks, operation, found, settled, expression, arguments):
    """A derivative as one quotient. Where something is said of the names already, nothing is left out besides. Of a
    typed one what SymPy simplifies it to stands but where the other is shorter, and leaves out no value that has one
    there."""
    is_typed = operation == "simplify"
    # What comes of a derivative in the line may be fractions of one quotient, and is taken as one term.
    slope, line, by = found, None if expression.has(sympy.Derivative) else settled, arguments[0] if arguments else None
    if is_typed or _is_own_template(operation, expression, arguments):
        slope, line, by = settled, expression.expr, expression.variables[0]
        line = line if len(expression.variables) == 1 and not line.has(*TEMPLATES) else None
    made, said = tidy.derivative(slope, line, by)
    if is_typed:
        is_given = made not in (slope, found) and isinstance(found, sympy.Expr) and lengths.is_shorter(made, found)
        said = tidy.left_out(found, made) if is_given else None
    if said is None or said and (is_typed or checks.only_where or checks.asked):
        return found
    checks.only_where = [*checks.only_where, *said]
    return made


def _in_brackets(checks, operation, found, settled, expression, arguments):
    """An antiderivative with its brackets kept. That a letter it divides by is not 0 is said, unless the line divides by
    it too: it then has no value there itself."""
    line, by = settled, arguments[0] if arguments else None
    if operation == "simplify" or _is_own_template(operation, expression, arguments):
        line, (by, *ends) = _joined(expression.function), expression.limits[0]
        if ends or len(expression.limits) > 1:
            return found
    if line.has(*TEMPLATES) or checks.asked or (made := brackets.antiderivative(line, by, checks.points)) is None:
        return found
    made, clauses = pieces.main(made) or (made, None)
    if clauses is None or not lengths.is_shorter(made, found):
        return found
    only_where = pieces.where(made, clauses, {by})
    if only_where is None:
        return found
    of_the_line = pieces.where(line, [], {by}) or ()
    only_where = [one for one in only_where if one not in of_the_line or one in checks.only_where]
    if only_where and not checks.is_told_in_pieces:
        return found
    checks.only_where = only_where
    return made


def _of_the_piece(checks, operation, settled, expression):
    """What an operation that is to be equal to the line gives of a line in pieces, asked of the piece that holds
    for all but single values of the names, with those left out as the condition the result holds under (pieces.py):
    so what it gives is held to the piece as any other is to its line. None for a line in no pieces, or with no such
    piece. It is asked of the piece and not of the pieces first, as SymPy's simplify of 1 + ∫ sin(ax)·sin(bx) dx
    from 1 to 2 then took 35 s and not one."""
    if operation not in EQUAL or not isinstance(settled, sympy.Expr) or not settled.has(sympy.Piecewise) \
            or not checks.is_told_in_pieces or (whole := pieces.main(settled)) is None:
        return None
    found = OPERATIONS[operation](checks, _joined(whole[0]))
    only_where = pieces.where(found, whole[1], _run_over(expression))
    if only_where is None:
        return None
    checks.only_where, checks.is_of_the_piece = only_where, True
    return found


def _out_of_pieces(checks, operation, found, expression, arguments):
    """`found`, what an operation gives, or, where that is in pieces, the piece that holds for all but single
    values of the names, with those left out as the condition the result holds under. Where there is no such piece,
    or the operation was asked of one already (`_of_the_piece`), `found` is as it was, which has no writing."""
    if not isinstance(found, sympy.Expr) or not found.has(sympy.Piecewise) or operation in EQUAL \
            or (whole := pieces.main(found)) is None:
        return found
    only_where = pieces.where(*whole, _run_over(expression) | set(arguments if operation == "integrate" else ()))
    if only_where is None or not checks.is_told_in_pieces:
        raise Failed("could-not-do-this")
    checks.only_where, checks.is_of_the_piece = only_where, True
    return whole[0]


def _run_over(expression):
    """The names the templates in an expression run over."""
    return {name for each in expression.atoms(sympy.Integral, sympy.Sum, sympy.Product) for name, *_ in each.limits} \
        | {each.args[1] for each in expression.atoms(sympy.Limit)}


def forms(value):
    """`value`, exact, then its other forms, each a SymPy object and whether
    it is approximate, as the docstring above says."""
    value = _joined(value)
    found = [(value, False)]
    if not isinstance(value, sympy.Expr) or isinstance(value, sympy.MatrixBase) or value.has(sympy.Float):
        return found
    decimal = decimal_of(value)
    if decimal is not None:
        found.append((decimal, decimal != 0))
    expanded = [] if _expands_past_bounds(value) else [_expand(None, value)]
    for form in map(build.joined, [_factor(None, value)] + expanded):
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
