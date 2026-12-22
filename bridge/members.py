"""Holds the members of a family of solutions, offset + step·k for every
whole number k, to the equation as typed: which of them the equation has no
value at, and whether the rest solve it. Neither is taken on SymPy's word:
of sin x / tan x = 0 it gives π/2 + kπ, at none of which tan x has a value.

A member has no value where a part of the equation as typed has none: a
power to a negative exponent whose base is 0, the logarithm of 0, and tan,
sec, cot and csc where the cosine or the sine under them is 0. Each such
base, argument, cosine or sine is taken apart into its factors, and the k at
which a factor is 0 are found exactly (`lost`):

- of a polynomial, from its real roots, once SymPy gives as many roots as
  its degree: a root is a member only when the k that gives it is a whole
  number, which is settled from its decimal of DIGITS digits when it is far
  from one, and otherwise only by SymPy's simplifying the difference to 0;
- of a factor in which the variable is only under sin, cos, tan, cot, sec or
  csc, each of a multiple of it that the step moves by a rational multiple
  of π, from one member of each of the classes of k the factor repeats over.

Anything else, as a factor that mixes the two, says cannot-solve. A function
other than those of DEFINED is refused too.

Whether a member solves the equation (`solves`) is worked out as typed, from
the innermost part outwards, in decimals of LOW and then of HIGH digits: the
two sides are equal when their difference falls with the digits worked to,
as a difference that is not 0 does not. A member that is a multiple of π is
never exactly its decimal, so the difference is not compared with 0.

A family is tried (`all_solve`) at the whole numbers of TRIED, and at one
member of each class of k that the equation's functions repeat over along
it (`classes`), where there are such classes: for an equation that only
repeats, that is every member, and TRIED alone would pass a family false
only at one class in nine.
"""

import sympy

from .check import simplified_to_zero
from .sentences import Failed

# The functions with a value at every real number.
DEFINED = (sympy.sin, sympy.cos, sympy.exp, sympy.sinh, sympy.cosh, sympy.tanh, sympy.atan, sympy.asinh, sympy.erf)
# The functions that repeat every 2π, and those among them with no value
# where the cosine, or the sine, of what they hold is 0.
WAVES = (sympy.sin, sympy.cos, sympy.tan, sympy.cot, sympy.sec, sympy.csc)
OVER_COSINE = (sympy.tan, sympy.sec)
OVER_SINE = (sympy.cot, sympy.csc)
TEMPLATES = (sympy.Derivative, sympy.Integral, sympy.Sum, sympy.Product, sympy.Limit)
DIGITS = 60
# How far from a whole number, or from 0, a decimal of DIGITS digits is for
# the number not to be one.
FAR = sympy.Rational(1, 10**25)
# The most classes of k the parts with no value may repeat over, as a family
# is given as the classes it keeps, and the most a family is tried at one
# member of each of.
MOST_CLASSES = 60
MOST_TRIED = 720
# The digits the two sides are worked out to, and how far their difference
# falls from the first to the second when they are equal: by FALL, or to
# SMALL against the sides.
LOW, HIGH = 50, 110
FALL = sympy.Rational(1, 10**40)
SMALL = sympy.Rational(1, 10**100)
# The whole numbers a family is tried at: small, negative and large.
TRIED = (0, 1, -1, 2, -2, 3, -3, 5, -7, 12, -17, 100, -1001, 12345, -1000003, 10**9 + 7)


def _worked(part):
    with sympy.evaluate(True):
        return part.doit()


def without_a_value(typed, variable):
    """The parts of the equation `typed`, built with nothing worked out,
    whose zeros are the real numbers at which it has no value."""
    found = []
    pending = [typed.lhs, typed.rhs]
    while pending:
        part = pending.pop()
        if variable not in part.free_symbols:
            if _worked(part).has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
                raise Failed("cannot-solve")
            continue
        if isinstance(part, TEMPLATES):
            raise Failed("cannot-solve")
        pending += part.args
        if isinstance(part, sympy.Pow):
            exponent = _worked(part.exp)
            # reals.py lets the variable into an exponent only over a base
            # that is above 0.
            if not exponent.has(variable) and exponent.is_nonnegative is not True:
                found.append(part.base)
        elif isinstance(part, sympy.log):
            found.append(part.args[0])
        elif isinstance(part, OVER_COSINE):
            found.append(sympy.cos(part.args[0]))
        elif isinstance(part, OVER_SINE):
            found.append(sympy.sin(part.args[0]))
        elif isinstance(part, sympy.Function) and not isinstance(part, DEFINED):
            raise Failed("cannot-solve")
    return found


def whole(number):
    """The whole number `number` is, or None when it is not one."""
    decimal = sympy.N(number, DIGITS)
    if not decimal.is_real:
        raise Failed("cannot-solve")
    nearest = sympy.Integer(sympy.floor(decimal + sympy.Rational(1, 2)))
    if abs(decimal - nearest) > FAR:
        return None
    if not simplified_to_zero(number - nearest):
        raise Failed("cannot-solve")
    return nearest


def _is_zero(value):
    """Whether a number is 0, or has no value, as a part with none leaves
    what holds it with none."""
    if value.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
        return True
    if abs(sympy.N(value, DIGITS)) > FAR:
        return False
    if not simplified_to_zero(value):
        raise Failed("cannot-solve")
    return True


def rate(inside, variable):
    """How fast `inside`, what a function of WAVES holds, moves with the
    variable, a real number that is not 0; or cannot-solve when it is not
    the variable times one, plus another."""
    try:
        line = sympy.Poly(inside, variable)
    except sympy.PolynomialError:
        raise Failed("cannot-solve") from None
    if line.degree() != 1 or not all(part.is_real and not part.free_symbols for part in line.all_coeffs()):
        raise Failed("cannot-solve")
    return line.all_coeffs()[0]


def waves(value, variable):
    """The functions of WAVES in `value` that hold the variable, if it is
    under those alone; None when it is anywhere else."""
    found = [wave for wave in value.atoms(*WAVES) if wave.has(variable)]
    bare = value.xreplace({wave: sympy.Dummy() for wave in found})
    return None if bare.has(variable) else found


def classes(found, variable, step):
    """The count of classes of k the functions `found`, of WAVES, repeat
    over along a family of the step `step`: after that many members each is
    what it was. None where one of them never is."""
    count = 1
    for wave in found:
        turns = sympy.simplify(rate(wave.args[0], variable) * step / (2 * sympy.pi))
        if not turns.is_Rational:
            return None
        count = sympy.ilcm(count, turns.q)
    return count


def _classes(factor, variable, offset, step):
    """The count of classes of k the factor repeats over along the family,
    and the classes at which it is 0."""
    count = classes(waves(factor, variable), variable, step)
    if count is None or count > MOST_CLASSES:
        raise Failed("cannot-solve")
    return count, {k for k in range(count) if _is_zero(factor.subs(variable, offset + step * k))}


def _roots(factor, variable, offset, step):
    """The k at which the polynomial `factor` is 0 along the family: those
    that give a real root of it, every root of it being known."""
    line = sympy.Poly(factor, variable)
    found = sympy.roots(line)
    if sum(found.values()) != line.degree() or any(root.is_real is None for root in found):
        raise Failed("cannot-solve")
    return {k for k in (whole((root - offset) / step) for root in found if root.is_real) if k is not None}


def _factors(value, variable):
    """The factors of `value` with the variable in them, one of which is 0
    wherever it is."""
    value = _worked(value)
    if not value.has(variable):
        if value.is_zero is not False:
            raise Failed("cannot-solve")
        return []
    if isinstance(value, sympy.Mul):
        return [factor for item in value.args for factor in _factors(item, variable)]
    if isinstance(value, sympy.Pow) and not value.exp.has(variable):
        if value.exp.is_positive:
            return _factors(value.base, variable)
        if value.exp.is_negative:
            return []
    return [value]


def lost(gaps, variable, offset, step):
    """The members of the family the equation has no value at: a count of
    classes of k, the classes that are lost whole, and the other k that
    are, each a whole number. `gaps` are `without_a_value`'s."""
    count, classes, single = 1, set(), set()
    for factor in (factor for gap in gaps for factor in _factors(gap, variable)):
        if isinstance(factor, sympy.exp):
            continue
        if factor.is_polynomial(variable):
            single |= _roots(factor, variable, offset, step)
        elif waves(factor, variable) is not None:
            repeats, zeros = _classes(factor, variable, offset, step)
            joined = sympy.ilcm(count, repeats)
            if joined > MOST_CLASSES:
                raise Failed("cannot-solve")
            classes = {k for k in range(joined) if k % count in classes or k % repeats in zeros}
            count = joined
        else:
            raise Failed("cannot-solve")
    return count, classes, {k for k in single if k % count not in classes}


def _value(part, variable, point, digits):
    """The decimal `part` is, as typed, with the variable at `point`, or
    None where it has no value."""
    if part == variable:
        return sympy.N(point, digits)
    if not part.args:
        return sympy.N(part, digits)
    if not all(isinstance(item, sympy.Expr) for item in part.args):
        return None
    values = [_value(item, variable, point, digits) for item in part.args]
    if None in values:
        return None
    if isinstance(part, sympy.Pow):
        base, exponent = values
        exact = None if part.exp.has(variable) else _worked(part.exp)
        if base == 0:
            return sympy.S.One if exponent == 0 else sympy.S.Zero if sympy.re(exponent) > 0 else None
        found = sympy.N(base ** (exact if isinstance(exact, sympy.Rational) else exponent), digits)
    else:
        found = sympy.N(part.func(*values), digits)
    return found if found.is_number and found.is_finite else None


def solves(typed, variable, point):
    """Whether the number `point` solves the equation `typed`, as the
    docstring above says. False where either side has no value."""
    gaps, sizes = [], []
    for digits in (LOW, HIGH):
        try:
            sides = [_value(side, variable, point, digits) for side in (typed.lhs, typed.rhs)]
        except (ArithmeticError, ValueError, TypeError):
            return False
        if None in sides:
            return False
        gaps.append(abs(sides[0] - sides[1]))
        sizes.append(max(1, abs(sides[0]), abs(sides[1])))
    return bool(gaps[1] <= FALL * gaps[0] or gaps[1] <= SMALL * sizes[1])


def all_solve(typed, variable, offset, step, but=()):
    """Whether each member tried of the family solves the equation, the k of
    `but` aside: those of TRIED, and one of each class of k the equation's
    functions repeat over. False where those classes are more than
    MOST_TRIED."""
    found = [wave for wave in typed.atoms(*WAVES) if wave.has(variable)]
    count = classes(found, variable, step) or 1
    if count > MOST_TRIED:
        return False
    return all(solves(typed, variable, offset + step * k) for k in sorted(set(TRIED) | set(range(count)))
               if k not in but)
