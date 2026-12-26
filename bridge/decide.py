"""What solve's method (inner.py) asks of a number, or of an expression in names, in one place. Each
question has three answers: shown to be so, shown not to be, and None where neither is shown.

- Is a decimal of a working told from 0 (`is_nothing`)? Beside the sizes of the terms it is the sum of,
  so that nothing turns on how large or small the numbers of an equation are.
- Is this number 0 (`is_zero`)? Not, once its decimals are past NEAR. Otherwise it is 0 only where an exact
  test shows it (check.py, surds.py), and the test is asked only of a number within limits.MOST_OPERATIONS
  that holds no root of a polynomial that is only isolated and no root of a number that is not real. An
  expression in names is 0 where it is 0 whatever they are.
- Is it real, and on which side of 0 (`side`)? By its decimals where they are past NEAR. It is real
  where they have no imaginary part at all, and where that part is not told from 0, by what SymPy knows of
  the number or by the exact test.
- Is this expression real at every real value of its names (`is_real_valued`)? By what it is made of
  alone, and never by trying values.
"""

import sympy

from . import check, isolate, limits
from .sentences import Failed

# How near 0 a part of a number is not to be told from it by its decimals, beside the number where that
# is past 1; and the digits they are worked out to.
NEAR = sympy.Rational(1, 10**25)
DIGITS = 45
ABOVE, BELOW, ZERO, NOT_REAL = "above", "below", "zero", "not real"
# The functions that are real of what is real, wherever they have a value.
REAL_OF_REAL = (sympy.exp, sympy.sin, sympy.cos, sympy.tan, sympy.cot, sympy.sec, sympy.csc, sympy.sinh,
                sympy.cosh, sympy.tanh, sympy.atan, sympy.asinh, sympy.Abs)
NO_VALUE = (sympy.nan, sympy.zoo, sympy.oo, -sympy.oo)
# The points an expression in names is tried at, to show that it is not 0 at every one.
POINTS = 3
# The digits a root that is only isolated is worked out to, which are more than any working asks for;
# those it is isolated to, how near them Newton's method is to stay, its steps at most, and the digits
# it works with beyond those it gives.
ISOLATED = 150
START = 30
NEAR_START = sympy.Rational(1, 10**20)
STEPS = 12
SPARE = 10
# The decimals worked out in one asking, by the number and the digits, or by the isolated root.
_NEAR = {}


class Isolated(sympy.Function):
    """A root of a polynomial with fractions for coefficients that has no writing: the one root that
    isolate.py shows to be near a number. It holds the coefficients, and the parts of that number, as
    fractions. It is real where the number is, which isolate.py shows too."""
    nargs = 3

    @classmethod
    def eval(cls, coefficients, real, imaginary):
        return None

    def _eval_is_real(self):
        return self.args[2] == 0

    def _eval_evalf(self, prec):
        return self.decimals(sympy.core.evalf.prec_to_dps(prec))

    def decimals(self, digits):
        """The root to `digits`, by Newton's method from the number near it; Failed where the steps do
        not settle, or leave where they began."""
        coefficients, real, imaginary = self.args
        name, more = sympy.Dummy(), digits + SPARE
        polynomial = sympy.Poly.from_list(list(coefficients), name).as_expr()
        quotient = polynomial / sympy.diff(polynomial, name)
        start = point = sympy.N(real + sympy.I * imaginary, more)
        for _ in range(STEPS):
            step = sympy.N(quotient.subs(name, point), more)
            point = sympy.N(point - step, more)
            if abs(step) <= abs(point) / sympy.Integer(10) ** digits:
                break
        settled = abs(step) <= abs(point) / sympy.Integer(10) ** digits
        if not settled or abs(point - start) > NEAR_START * max(1, abs(start)):
            raise Failed("could-not-do-this")
        return sympy.N(point, digits)


def isolated(factor):
    """The roots of a polynomial over the fractions that does not factor further, each held as the one
    root near a number (`Isolated`). SymPy's own isolating of the roots that are not real took 2.6 s for
    t⁸ + 10³⁰·t + 1 and isolate.py 0.02 s. Failed where isolate.py does not tell them apart."""
    coefficients = sympy.Tuple(*factor.all_coeffs())
    return [Isolated(coefficients, *near) for _, _, _, (_, near) in isolate.roots(factor, START)]


def near(number, digits=DIGITS):
    """The decimals of a number, or None where it has no value, or holds e to a power too large to work
    out. They are kept for the asking they are
    worked out in (`forget`), and those of a root that is isolated are worked out once, to more digits
    than any working asks for."""
    key = (number, digits)
    if key not in _NEAR and any(_is_past(power.args[0]) for power in number.atoms(sympy.exp)):
        _NEAR[key] = None
    if key not in _NEAR:
        roots = number.atoms(Isolated)
        for root in roots:
            if root not in _NEAR:
                _NEAR[root] = root.decimals(ISOLATED)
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


def is_nothing(part, digits, beside):
    """Whether a decimal of a working to `digits` is not told from 0: it is a sum, and is within half the
    digits of the sizes of its terms, added up (`beside`), where the rounding of the working is in their
    last digits. So nothing turns on how large or small the numbers of an equation are."""
    return bool(abs(part) <= sympy.Float(10) ** -(digits // 2) * abs(beside))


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
    if value.has(Isolated, sympy.re, sympy.im) or sympy.count_ops(value) > limits.MOST_OPERATIONS:
        # A real or an imaginary part that SymPy does not work out is one that it shows nothing of.
        return False
    return not any(part.exp.is_Rational and not part.exp.is_Integer and part.base.is_real is not True
                   for part in value.atoms(sympy.Pow))


def _is_zero_in_general(value):
    """Of an expression in names: False where it is not 0 at a point, True where SymPy makes it 0."""
    points, names = check.Points(check.SEED), sorted(value.free_symbols, key=lambda name: name.name)
    for _ in range(POINTS):
        found = near(value.subs({name: points.draw() for name in names}))
        if found is not None and not is_small(found):
            return False
    if sympy.count_ops(value) > limits.MOST_OPERATIONS:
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


def is_real_valued(part, of_letter=None):
    """Whether an expression is real wherever it has a value, each name in it being real: a quotient of
    polynomials in them is, and so is a root of odd index, a power of a number above 0, or a function of
    REAL_OF_REAL, of what is.
    `of_letter` says so of a letter that stands for something else."""
    if part.is_Symbol:
        return True if of_letter is None else of_letter(part)
    if not part.free_symbols:
        return part.is_real is True
    if part.is_Add or part.is_Mul:
        return all(is_real_valued(item, of_letter) for item in part.args)
    if part.is_Pow:
        if part.exp.is_Rational and part.exp.q % 2 == 1:
            return is_real_valued(part.base, of_letter)
        return part.base.is_positive is True and is_real_valued(part.exp, of_letter)
    return isinstance(part, REAL_OF_REAL) and is_real_valued(part.args[0], of_letter)
