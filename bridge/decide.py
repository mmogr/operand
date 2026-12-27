"""What solve's method (inner.py) asks of a number, or of an expression in names, in one place. Each
question has three answers: shown to be so, shown not to be, and None where neither is shown.

- Is this number 0 (`is_zero`)? Not, once its decimals are past NEAR. Otherwise it is 0 only where an exact
  test shows it (check.py, surds.py), and the test is asked only of a number within limits.MOST_OPERATIONS
  that holds no root of a polynomial that is only isolated and no root of a number that is not real. An
  expression in names is 0 where it is 0 whatever they are.
- Is it real, and on which side of 0 (`side`)? By its decimals where they are past NEAR. It is real
  where they have no imaginary part at all, and where that part is not told from 0, by what SymPy knows of
  the number or by the exact test.
- Is this expression real at every real value of its names (`is_real_valued`)? By what it is made of
  alone, and never by trying values. Which functions are real of what is real is in their records
  (rows.py), which this module and that one each read of the other only when asked.
- Does a statement of an expression in names hold at every real value of them (`holds`)? By what SymPy
  knows of the expression where its names are real numbers, and never by trying values.
- Is a decimal of a working told from 0 (`is_nothing`)? Beside the sizes of the terms it is the sum of,
  so that nothing turns on how large or small the numbers of an equation are. And is it on a cut
  (`is_on`)? Every figure for how near is near is here.
"""

import sympy

from . import check, decimals, limits, rows

# How near 0 a part of a number is not to be told from it by its decimals, beside the number where that
# is past 1; and the digits they are worked out to.
NEAR = sympy.Rational(1, 10**25)
DIGITS = 45
ABOVE, BELOW, ZERO, NOT_REAL = "above", "below", "zero", "not real"
NO_VALUE = (sympy.nan, sympy.zoo, sympy.oo, -sympy.oo)
# The points drawn for the names: an expression in them is tried at as many, to show that it is not 0 at
# every one, and so is an equation, for a root (stands.py).
POINTS = 3
# The digits a root that is only isolated is worked out to, which are more than any working asks for.
ISOLATED = 150
# The digits of the two workings of what an equation comes to at a candidate (stands.py), and how near
# a whole number a count of turns that a working gives is one (rewrites.py).
WORKINGS = (60, 120)
APART = sympy.Rational(1, 10**20)
# The decimals worked out in one asking, by the number and the digits, or by the isolated root.
_NEAR = {}


def near(number, digits=DIGITS):
    """The decimals of a number, or None where it has no value, or holds e to a power too large to work
    out. They are kept for the asking they are
    worked out in (`forget`), and those of a root that is isolated are worked out once, to more digits
    than any working asks for."""
    key = (number, digits)
    if key not in _NEAR and any(_is_past(power.args[0]) for power in number.atoms(sympy.exp)):
        _NEAR[key] = None
    if key not in _NEAR:
        roots = number.atoms(decimals.Isolated)
        for root in roots:
            if root not in _NEAR:
                _NEAR[root] = decimals.worked(root, ISOLATED)
        found = sympy.N(number.xreplace({root: _NEAR[root] for root in roots}), digits)
        _NEAR[key] = found if found.is_number and not found.has(*NO_VALUE) else None
    return _NEAR[key]


def _is_past(exponent):
    """Whether e to an exponent is one whose decimals are not asked for (limits.MOST_EXPONENT)."""
    found = near(exponent)
    return found is None or abs(found) > limits.MOST_EXPONENT


def forget():
    """Drops the decimals kept, before an asking and after it, so that none outlives its request."""
    _NEAR.clear()


def is_small(part, beside=1):
    """Whether a decimal is not told from 0, beside another."""
    return bool(abs(part) <= NEAR * max(1, abs(beside)))


def is_nothing(part, digits, beside=1):
    """Whether a decimal of a working to `digits` is not told from 0: it is a sum, and is within half the
    digits of the sizes of its terms, added up (`beside`), where the rounding of the working is in their
    last digits. So nothing turns on how large or small the numbers of an equation are."""
    return bool(abs(part) <= sympy.Float(10) ** -(digits // 2) * abs(beside))


def is_on(inside, digits, axis, low, high):
    """Whether a decimal of a working is on an axis (0 the real one, 1 the imaginary one), or not told
    from it, and there not strictly between `low` and `high`: on a cut that runs along the axis outside
    them, or beside it."""
    along, across = inside.as_real_imag()[::-1 if axis else 1]
    edge = sympy.Float(10) ** -(digits // 2) * abs(inside)
    return is_nothing(across, digits, inside) and not low + edge < along < high - edge


def is_zero(value):
    """Whether a number is 0, or an expression in names is 0 whatever they are."""
    if value.is_Rational:
        return value == 0
    if value.free_symbols:
        return _is_zero_in_general(value)
    found = near(value)
    if found is None:
        return None
    if not is_small(found):
        return False
    try:
        return True if _is_asked_exactly(value) and check.is_small_and_zero(value) else None
    except NotImplementedError:
        # SymPy has no way with some numbers, and says so as it is asked whether one is 0: of
        # tanh(1 + ⁵√(−1)·e^(4πi/5)), which is tanh 0, it does. Nothing is shown of such a number.
        return None


def _is_asked_exactly(value):
    """Whether a number is one that an exact test is given (limits.py)."""
    if value.has(decimals.Isolated, sympy.re, sympy.im) or sympy.count_ops(value) > limits.MOST_OPERATIONS:
        # A real or an imaginary part that SymPy does not work out is one that it shows nothing of.
        return False
    return not any(part.exp.is_Rational and not part.exp.is_Integer and part.base.is_real is not True
                   for part in value.atoms(sympy.Pow))


def _is_zero_in_general(value):
    """Of an expression in names: False where it is not 0 at a point, where only decimals of it are worked
    out (stands.AtPoint), True where SymPy makes it 0. One past limits.MOST_OPERATIONS is not worked on."""
    if sympy.count_ops(value) > limits.MOST_OPERATIONS:
        return None
    value = rows.reduced(value)
    if not value.free_symbols:
        return is_zero(value)
    # Asked for here, as that module reads this one as it is loaded.
    from . import stands
    points, names = check.Points(check.SEED), sorted(value.free_symbols, key=lambda name: name.name)
    for _ in range(POINTS):
        found = stands.at_point(value, {name: points.draw() for name in names}, True)
        if found is not None and not is_small(found[0]) and not is_nothing(found[0], WORKINGS[0], found[1]):
            return False
    if sympy.count_ops(value) > limits.MOST_SIMPLIFIED:
        return None
    return True if check.simplified_to_zero(value) else None


def side(number):
    """ABOVE or BELOW for a number shown to be real and on that side of 0, ZERO for one shown to be 0,
    NOT_REAL for one shown not to be real, and None where none is shown."""
    found = near(number)
    if found is None:
        return None
    real, imaginary = found.as_real_imag()
    if imaginary != 0:
        # Decimals with no imaginary part at all are of a number that is real by what it is made of.
        if not is_small(imaginary, found):
            return NOT_REAL
        if number.is_real is not True and is_zero(sympy.im(number)) is not True:
            return None
    if not is_small(real):
        return ABOVE if real > 0 else BELOW
    return ZERO if is_zero(number) else None


def holds(statement):
    """Whether a statement of expressions in names, as that one is not below 0, is so at every real value of
    the names at which they have values: True, False where it is so at none of them, and None where SymPy
    shows neither of the statement with each name a real number. It is a proof or nothing: no value is
    tried."""
    if sympy.count_ops(statement) > limits.MOST_OPERATIONS:
        return None
    real = {name: sympy.Dummy(real=True) for name in statement.free_symbols}
    try:
        found = statement.func(*(side.xreplace(real) for side in statement.args))
    except TypeError:
        # SymPy puts in no order what it takes not to be real, and it takes i·⁴√a so, which is 0 where a is.
        return None
    return True if found is sympy.S.true else False if found is sympy.S.false else None


def is_real_valued(part, of_letter=None):
    """Whether an expression is real wherever it has a value, each name in it being real: a quotient of
    polynomials in them is, and so is an odd root as the app reads one, a power of a number above 0, or
    a function whose record says so (rows.py), of what is. `of_letter` says so of a letter that stands for another."""
    if part.is_Symbol:
        return True if of_letter is None else of_letter(part)
    if not part.free_symbols:
        return part.is_real is True
    if part.is_Add or part.is_Mul:
        return all(is_real_valued(item, of_letter) for item in part.args)
    if part.is_Pow:
        if part.exp.is_Integer:
            return is_real_valued(part.base, of_letter)
        if part.exp.is_Rational and part.exp.q % 2 == 1:
            # SymPy's own is the principal one, which is not real where what is under it is below 0.
            return is_real_valued(part.base, of_letter) and holds(sympy.Ge(part.base, 0, evaluate=False)) is True
        return part.base.is_positive is True and is_real_valued(part.exp, of_letter)
    record = rows.RECORDS.get(type(part))
    return record is not None and bool(record.real) and is_real_valued(part.args[0], of_letter)
