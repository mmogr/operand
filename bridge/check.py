"""The checks a result passes before it is given: a root substituted back
into its equation, and an antiderivative differentiated and compared with
the integrand. A result that fails says check-failed and is not given.

A difference that should be zero is first simplified. If SymPy cannot make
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
root, and is checked at points, to TOLERANCE, alone.

The result records how it was checked (`Checks.how`): `no` when nothing was,
`numerically` when any check passed only at points, and otherwise
`symbolically`.
"""

import sympy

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


def simplified_to_zero(value):
    """Whether SymPy simplifies `value` to 0."""
    return sympy.simplify(value) == 0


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


class Checks:
    """The checks one request's result passes, and the points a check that
    falls back on numbers draws from."""

    def __init__(self, points):
        self.points = points
        self.passed = []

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
        equation taken one from the other, it gives zero."""
        if not self.zero(difference.subs(variable, root)):
            raise Failed("check-failed")
        return root

    def decimal_root(self, difference, variable, decimal):
        """`decimal`, a root's decimal, once substituted into `difference` it
        is zero to TOLERANCE, as a decimal is never exactly a root. The
        difference holds no name, as a decimal root is only given of an
        equation in its variable alone."""
        found = sympy.N(difference.subs(variable, decimal), DIGITS)
        if not found.is_number or found.has(sympy.nan, sympy.zoo) or abs(found) > TOLERANCE:
            raise Failed("check-failed")
        self.passed.append("numerically")
        return decimal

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
