"""The checks a result passes before it is given: a root substituted back
into its equation, and an antiderivative differentiated and compared with
the integrand. A result that fails says check-failed and is not given.

A number written with roots is shown to be a root of a polynomial with rational
coefficients by exact arithmetic where that shows it (surds.py). Any other
difference that should be zero is first simplified. If SymPy cannot make
it 0, it fails when it holds no name, as a number SymPy cannot show to be
zero is not taken for zero however small, and when SymPy finds it is not
zero. Only when SymPy cannot tell is it worked out at points in its names,
drawn from the seeded generator the check is given (`Points`), to DIGITS
significant digits: it fails at a point where SymPy can tell its value is
not zero, or where that value's magnitude is more than TOLERANCE, and
passes once neither holds at AGREEING points. A point where it has no
finite value is passed over, for at most TRIES draws; a difference that
never has one fails. So the same request is checked at the same points
every time. A root given as a decimal (`decimal_root`) is never exactly a
root, and is substituted back alone: it passes where what is left is within
TOLERANCE, or is no more than its own last digit accounts for. One of a
polynomial with rational coefficients is held to no tolerance: a root of the
polynomial is shown, in fractions, to be within half of one in its last digit.

The result records how it was checked (`Checks.how`): `no` when nothing was,
`numerically` when any check passed only at points or was of a root given as a
decimal, and otherwise `symbolically`.
"""

import sympy

from . import decimals, isolate, surds
from .sentences import Failed

# The seed each request's points are drawn from.
SEED = 0x5EED0F0BE7A1
TOLERANCE = sympy.Rational(1, 10**20)
DIGITS = 50
AGREEING = 4
TRIES = 16
# The generator's state is 64 bits.
_MASK = (1 << 64) - 1


class Points:
    """Rational points from -2 to 2, each a whole number over another from
    1,001 to 9,999, so not all on one grid, drawn by a xorshift generator
    from its seed."""

    def __init__(self, seed):
        self.state = seed & _MASK or 1

    def draw(self):
        state = self.state
        state ^= (state << 13) & _MASK
        state ^= state >> 7
        state ^= (state << 17) & _MASK
        self.state = state
        under = 1001 + state % 8999
        return sympy.Rational((state >> 16) % (4 * under + 1) - 2 * under, under)


def with_powers_of_e(value):
    """The number `value` with each hyperbolic function and each power of a
    positive number written as powers of e, and each logarithm split into
    those of primes: so SymPy can see that (3/2)^(ln 4/ln(3/2)) is 4."""
    def power(part):
        return isinstance(part, sympy.Pow) and part.base.is_positive and not part.exp.is_Rational
    return sympy.expand_log(value.rewrite(sympy.exp).replace(
        power, lambda part: sympy.exp(sympy.simplify(sympy.expand_log(part.exp * sympy.log(part.base), factor=True)))),
        factor=True)


def simplified_to_zero(value):
    """Whether SymPy simplifies `value` to 0, and its decimals do not show
    that it is not 0. It is worked out as it stands first: SymPy takes
    minutes to simplify 2^(1/100) - 2^(1/100). The decimals are those of
    `value` as it stands, at the first of the seeded points in its names,
    each made a number of the kind its name is:
    what SymPy makes 0 because it takes a number in it for 0, as it took
    acos(0.9999999999), is not 0, and a check that asks SymPy alone would
    pass by the mistake that made the answer."""
    if not (value.doit() == 0 or sympy.simplify(value) == 0):
        return False
    points = Points(SEED)
    at = value.subs({name: _of_its_kind(name, points.draw())
                     for name in sorted(value.free_symbols, key=lambda name: name.name)})
    return not (at.is_number and decimals.is_shown_not_zero(at))


def _of_its_kind(name, point):
    """`point` made a number of the kind SymPy takes `name` to be: a whole
    one for any whole number, as the k of a family of solutions is, and one
    above 0 or below it for a name that is so."""
    if name.is_integer:
        point = sympy.Integer(point.p)
    if name.is_positive or name.is_negative:
        point = (abs(point) or sympy.Integer(1)) * (1 if name.is_positive else -1)
    return point


def numerically_zero(value, points):
    """Whether `value` is zero, to TOLERANCE, at the points it is worked out
    at, as the docstring above says."""
    names = sorted(value.free_symbols, key=lambda name: name.name)
    agreed = 0
    for _ in range(TRIES):
        at = value.subs({name: points.draw() for name in names})
        found = sympy.N(at, DIGITS)
        if not found.is_number or found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
            continue
        # A value SymPy can tell is not zero at the point fails, however
        # small; only one it cannot tell is held to the tolerance.
        if (at.is_Rational and at != 0) or at.is_zero is False or abs(found) > TOLERANCE:
            return False
        agreed += 1
        if agreed == AGREEING or not names:
            return True
    return False


def is_zero(value):
    """Whether `value` is zero, as a matrix's determinant or a pivot must not
    be taken for something it is not: True or False once it is shown, and
    None when it is not. It is False once its magnitude, to DIGITS
    significant digits, is more than TOLERANCE, at a point in its names if it
    has any: a value with names in it is read as they are in general, and may
    be zero at some value of theirs. A value within TOLERANCE is True only if
    SymPy simplifies it to 0, and None if SymPy does not. The points are the
    same every time."""
    if value.is_zero is not None:
        return value.is_zero
    names = sorted(value.free_symbols, key=lambda name: name.name)
    points, finite = Points(SEED), False
    for _ in range(AGREEING if names else 1):
        found = sympy.N(value.subs({name: points.draw() for name in names}), DIGITS)
        if not found.is_number or found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
            continue
        if abs(found) > TOLERANCE:
            return False
        finite = True
    if simplified_to_zero(value):
        return True
    # A value in names SymPy cannot work out at a point, as f(a) is, is read
    # as they are in general.
    return False if names and not finite else None


class Checks:
    """The checks one request's result passes, and the points a check that
    falls back on numbers draws from."""

    def __init__(self, points, over_reals=False):
        self.points = points
        self.over_reals = over_reals
        self.passed = []
        # What is said beside the result, one of coding.REMARKS.
        self.remark = None
        # What each template worked out so far came to (templates.py), and
        # the checks their working passed.
        self.worked = {}
        self.of_templates = []

    def over_reals_again(self):
        """New checks for the same request asked again over the real
        numbers. They keep what each template came to and how it was
        checked: both are the same there, and none is worked out twice."""
        again = Checks(Points(SEED), over_reals=True)
        again.worked, again.of_templates = self.worked, self.of_templates
        again.passed = list(self.of_templates)
        return again

    def zero(self, value):
        """Whether `value` is zero, simplified or at points, as it records."""
        if simplified_to_zero(value):
            self.passed.append("symbolically")
            return True
        if not value.free_symbols or value.is_zero is False:
            return False
        if numerically_zero(value, self.points):
            self.passed.append("numerically")
            return True
        return False

    def root(self, difference, variable, root):
        """`root`, once substituted into `difference`, the two sides of its
        equation taken one from the other, it gives zero. A number is first
        put into a polynomial with rational coefficients by exact arithmetic
        (surds.py), which shows a root written with roots to be one in
        thousandths of a second. What that does not show, SymPy is to
        simplify to 0. A number put into a polynomial is multiplied out
        first: SymPy can take minutes to simplify the powers of a cubic's
        complex root as they stand, and hundredths of a second once they are.
        A root found over the real numbers, which is a number, is tried as
        powers of e too."""
        polynomial = isolate.polynomial(difference, variable) if root.is_number else None
        if polynomial is not None and surds.is_root(polynomial, root):
            self.passed.append("symbolically")
            return root
        value = difference.subs(variable, root)
        if root.is_number and difference.is_polynomial(variable):
            multiplied = sympy.expand(value)
            value = multiplied if simplified_to_zero(multiplied) else value
        elif self.over_reals and not simplified_to_zero(value):
            value = with_powers_of_e(value)
        if not self.zero(value):
            raise Failed("check-failed")
        return root

    def decimal_of_a_root(self, whole, shown, decimal):
        """`decimal`, once it is shown to be the decimal of a root of `whole`, a
        Poly over the rationals. `shown` is a factor and the parts of a number
        near the root, as isolate.py gives them, and neither is taken on its
        word: the factor is to divide `whole` with nothing left, and to have a
        root within half of one in the last digit of each part of the decimal,
        which is shown in fractions (isolate.is_root_to_last_place). So no
        decimal that is not a root's, rounded, is given.

        The value of `whole` at the decimal does not say that. It is as large
        as its slope there times what the decimal is off by, which for a steep
        polynomial is past TOLERANCE: (x − 100)(x − 200)…(x − 500) − 1 is 10⁻¹⁸
        at the 30 right digits of its largest root."""
        factor, near = shown
        if not whole.rem(factor).is_zero or not isolate.is_root_to_last_place(factor, near, decimal):
            raise Failed("check-failed")
        self.passed.append("numerically")
        return decimal

    def decimal_root(self, difference, variable, decimal):
        """`decimal`, a root's decimal, once substituted into `difference` it
        is zero to TOLERANCE, or as near zero as its last digit lets it be:
        no further from it than the difference moves when each part of the
        decimal moves by one in that digit, up and down. A decimal is never
        exactly a root, and where the difference is steep the digits given
        leave more than TOLERANCE: of the root 125.99… of
        x⁵ − 2(1000x − 1)² = 0, 30 digits leave 3·10⁻¹⁹. Both ways, as a
        decimal beside a pole moves the difference by more than it is on
        the pole's side, and by less on the other; and the difference is
        to have a finite value at all three. The difference holds no
        name, as a decimal root is only given of an equation in its
        variable alone."""
        found = self._at(difference, variable, decimal)
        if abs(found) > TOLERANCE:
            last = sum(decimals.last_place(part) * unit for part, unit in zip(decimal.as_real_imag(), (1, sympy.I)))
            if any(abs(found) > abs(self._at(difference, variable, decimal + way * last) - found) for way in (1, -1)):
                raise Failed("check-failed")
        self.passed.append("numerically")
        return decimal

    @staticmethod
    def _at(difference, variable, decimal):
        """`difference` at `decimal`, to DIGITS; check-failed where it has
        no finite value there."""
        found = sympy.N(difference.subs(variable, decimal), DIGITS)
        if not found.is_number or found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
            raise Failed("check-failed")
        return found

    def antiderivative(self, found, integrand, variable):
        """`found`, once its derivative by `variable` is found to be
        `integrand`. One SymPy hands back undone says no-antiderivative."""
        if found.has(sympy.Integral):
            raise Failed("no-antiderivative")
        if not self.zero(sympy.diff(found, variable) - integrand):
            raise Failed("check-failed")
        return found

    def how(self):
        """How the result was checked."""
        if not self.passed:
            return "no"
        return "numerically" if "numerically" in self.passed else "symbolically"
