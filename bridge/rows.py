"""The rows of solve's method (inner.py): for each function that is undone, what undoes it, where it has
a value, and what it never is.

A row says of a value w whether its function is ever w (`fits`): True, False, or None where that is not
shown, and nothing is guessed at an edge. A row that `ends` gives the finitely many numbers its function is
w at (`undone`). One that does not, as eᵘ, which is w at ln w + 2πik for every whole k, is read on the real
line alone: `real` gives the real numbers it is w at.

- A function with one value for each number, in a strip (`Strip`): ln, with its imaginary part above −π and
  at most π, and the six inverses. At an edge of its strip it has the values on one side of the other
  axis, as sin⁻¹ has those at or above it where the real part is −π/2.
- A root (`Root`): the principal one, whose angle is above −π/q and at most π/q, and for an odd index the
  real root of a real number, as build.py makes it, in place of the principal root of one below 0.
- e to a power (`Exponential`), which is never 0, and an absolute value (`Size`), which is never below 0
  or off the real line.
- sin and cos (`Wave`) on the real line, where each is from −1 to 1.

With names in w, which are read as real numbers, a row says what it asks of them, each a whole statement
with its bound (`Asked`), where w is real by what it is made of. Of any other w a range is not decided.

RECORDS holds one record for each function, with its row and all else that the method knows of it. A
function is added by its record alone.
"""

import sympy

from . import decide, limits
from .remarks import NOT_WHERE_A_ROOT_IS_NEGATIVE, REAL_ONLY

HALF = sympy.pi / 2
PARTS = (sympy.re, sympy.im)
BOTH, NEITHER, UP, DOWN = (-1, 0, 1), (), (0, 1), (-1, 0)
# What a piece that is a root is, beside the functions the others are.
ROOT = "root"
# What a record says of a function that is real of any number.
ALWAYS = "always"


class Asked:
    """What a row asks of a value with names in it, for its function ever to be that value: a whole
    `statement`, as that the value is not below 0 or is below π/2, and the remark that says so beside an
    answer (remarks.py), or None where none says it yet."""

    def __init__(self, statement, said=None):
        self.statement, self.said = statement, said


def asked(*statements, said=None):
    """What statements of a value with names in it come to: True where each is shown at every real value of
    the names, False where one is shown at none, and otherwise those not shown, each to be asked."""
    shown = [decide.holds(statement) for statement in statements]
    if False in shown:
        return False
    return tuple(Asked(statement, said) for statement, one in zip(statements, shown) if not one) or True


def _not_below_0(value, said=None):
    return asked(sympy.Ge(value, 0, evaluate=False), said=said)


class Declined(Exception):
    """The method does not answer: the equation is outside it, or something is not shown."""


class NeedsReal(Exception):
    """A row with no end was reached, which is read on the real line alone."""


def _side(parts, place, value):
    """Which side of 0 the real part of a number (`place` 0) or its imaginary part (1) is on, by its
    decimals: 1, −1, 0 where the part itself is shown to be 0, or None. The part is written out only for
    that, as SymPy takes long over it: written each time, the parts were half of the time of
    (sin⁻¹(sinh⁻¹((ln x)³ + 1) + 2))¹⁰ = −1/2."""
    if not decide.is_small(parts[place]):
        return 1 if parts[place] > 0 else -1
    return 0 if decide.is_zero(PARTS[place](value)) else None


class Strip:
    """A function with one value at each number, all of them in a strip: the part of each (the imaginary
    one, or the real one) from `low` to `high`, and at each end those whose other part is on a side
    (`at_low`, `at_high`). `right` is for cosh⁻¹, whose values are also to the right of the imaginary
    axis, or on its upper half."""
    ends = True

    def __init__(self, back, of_imaginary, low, high, at_low, at_high, right=False):
        self.back, self.of_imaginary, self.low, self.high = back, of_imaginary, low, high
        self.at_low, self.at_high, self.right = at_low, at_high, right

    def undone(self, value):
        return [self.back(value, evaluate=sympy.count_ops(value) <= limits.MOST_BUILT)]

    def fits(self, value, _=False):
        if value.free_symbols:
            return self._of_names(value) if decide.is_real_valued(value) else None
        found = decide.near(value)
        if found is None:
            return None
        parts = found.as_real_imag()
        within = self._within(parts, value)
        if within and self.right:
            real = _side(parts, 0, value)
            return None if real is None else real > 0 or real == 0 and self._above(parts, value)
        return within

    def _of_names(self, value):
        """Of a value that is real: it is in a strip along the real axis, though to the right of 0 alone
        where `right`, and in one along the other axis between its ends, each of them where 0 is on its
        side."""
        if self.of_imaginary:
            return _not_below_0(value) if self.right else True
        return asked((sympy.Ge if 0 in self.at_low else sympy.Gt)(value, self.low, evaluate=False),
                     (sympy.Le if 0 in self.at_high else sympy.Lt)(value, self.high, evaluate=False))

    @staticmethod
    def _above(parts, value):
        side = _side(parts, 1, value)
        return None if side is None else side >= 0

    def _within(self, parts, value):
        part, low, high = parts[self.of_imaginary], decide.near(self.low), decide.near(self.high)
        if not decide.is_small(part - low) and not decide.is_small(part - high):
            return bool(low < part < high)
        end, sides = (self.low, self.at_low) if decide.is_small(part - low) else (self.high, self.at_high)
        if not decide.is_zero(PARTS[self.of_imaginary](value) - end):
            return None
        if sides in (BOTH, NEITHER):
            return sides == BOTH
        side = _side(parts, not self.of_imaginary, value)
        return None if side is None else side in sides


class Root:
    """The root of index `index`, as the app reads one."""
    ends = True

    def __init__(self, index):
        self.index = index

    def undone(self, value):
        return [value ** self.index]

    def fits(self, value, _=False):
        odd = self.index % 2 == 1
        if value.free_symbols and not decide.is_real_valued(value):
            return None
        if value.free_symbols:
            # Of a real value: an odd root is every one, and an even root none below 0.
            return odd or _not_below_0(value, NOT_WHERE_A_ROOT_IS_NEGATIVE)
        side = decide.side(value)
        if side in (decide.ZERO, decide.ABOVE, decide.BELOW):
            return odd or side != decide.BELOW
        if side is None:
            return None
        real, imaginary = decide.near(value).as_real_imag()
        angle, edge = sympy.atan2(imaginary, real), decide.near(sympy.pi) / self.index
        if not decide.is_small(abs(angle) - edge):
            return bool(abs(angle) < edge)
        # On the edge its power is below 0, of which an odd root is the real one, and an even root this
        # only above the axis.
        if decide.side(value ** self.index) != decide.BELOW:
            return None
        return not odd and bool(angle > 0)


class OddRoot(sympy.Function):
    """The root of odd index of what has a name in it, as the app reads one: the real root where what is
    under it is real, and otherwise the principal one. SymPy's power to a fraction is the principal one
    throughout and it joins two of one thing, as √u·⁶√u is u^(2/3), which is right of principal roots
    alone. It joins nothing with this, so all of the method's working is right whatever the names are, and
    whether an answer can be written is asked once (inner.as_given)."""
    nargs = 2

    @classmethod
    def eval(cls, under, index):
        if under.is_Rational:
            return -(-under) ** (1 / index) if under < 0 else under ** (1 / index)
        return None

    def _eval_is_extended_real(self):
        return True if self.args[0].is_extended_real else None

    def _eval_evalf(self, prec):
        digits = sympy.core.evalf.prec_to_dps(prec) + 5
        under, index = sympy.N(self.args[0], digits), self.args[1]
        if not under.is_number:
            return None
        real, imaginary = under.as_real_imag()
        if real < 0 and decide.is_nothing(imaginary, digits, real):
            return -sympy.N((-real) ** (1 / index), digits)
        return sympy.N(under ** (1 / index), digits)


def odd_root(under, index):
    """The root of odd index of what has a name in it, as the app reads one: SymPy's own power where that
    is shown not to be below 0, as the two are then one, less that of −u where u is shown not to be above
    0, and a number above 0 that SymPy takes out of a root taken out, as 2 is of ∛(8a). An odd root of an
    odd root is one root."""
    if decide.holds(sympy.Le(under, 0, evaluate=False)):
        return -odd_root(-under, index)
    number, rest = (under ** sympy.Rational(1, index)).as_independent(*under.free_symbols, as_Add=False)
    if number.is_positive and rest.is_Pow and rest.exp == sympy.Rational(1, index):
        under = rest.base
    else:
        number = sympy.S.One
    if isinstance(under, OddRoot):
        under, index = under.args[0], under.args[1] * index
    if decide.holds(sympy.Ge(under, 0, evaluate=False)):
        return number * under ** sympy.Rational(1, index)
    return number * OddRoot(under, index)


def reduced(value):
    """A value with each power of an odd root in it written with one from 0 to its index, as (∛u)⁴ is
    u·∛u and 1/∛u is (∛u)²/u: two that are the same power of the same root are then written alike."""
    def is_power(part):
        return part.is_Pow and isinstance(part.base, OddRoot) and part.exp.is_Integer

    def reduce(power):
        (under, index), count = power.base.args, power.exp
        return under ** (count // index) * power.base ** (count % index)
    return value.replace(is_power, reduce) if value.has(OddRoot) else value


class Exponential:
    """e to a power: never 0, and on the real line ln w, where w is above 0."""
    ends = False

    @staticmethod
    def fits(value, real=False):
        zero = decide.is_zero(value)
        if zero is None or zero or not (real and value.free_symbols):
            return None if zero is None else not zero
        # On the real line it is a value above 0 alone, and none that is a number off the real line beside
        # what is real. Where it is not above 0, ln w is no real number, and solves the equation still: the
        # answer says that the real solutions alone are listed.
        number, rest = value.as_independent(*value.free_symbols, as_Add=True)
        if decide.side(number) == decide.NOT_REAL and decide.is_real_valued(rest):
            return False
        return asked(sympy.Gt(value, 0, evaluate=False), said=REAL_ONLY)

    @staticmethod
    def real(value):
        if value.free_symbols:
            return [sympy.log(value)]
        side = decide.side(value)
        return None if side is None else [sympy.log(value)] if side == decide.ABOVE else []


class Size:
    """An absolute value: never below 0 or off the real line, and on the real line w and −w."""
    ends = False

    @staticmethod
    def fits(value, _=False):
        if value.free_symbols:
            return _not_below_0(value) if decide.is_real_valued(value) else None
        side = decide.side(value)
        return None if side is None else side in (decide.ABOVE, decide.ZERO)

    @staticmethod
    def real(value):
        return [value] if decide.side(value) == decide.ZERO else [value, -value]


class Wave:
    """sin or cos, which is every number somewhere, and on the real line those from −1 to 1 alone. Where
    it is one of those it is so at numbers with no end, which this row does not list."""
    ends = False

    @staticmethod
    def fits(_, __=False):
        return True

    @staticmethod
    def real(value):
        if value.free_symbols:
            return None
        side = decide.side(value)
        if side == decide.NOT_REAL:
            return []
        past = None if side is None else decide.side(value ** 2 - 1)
        if past == decide.ABOVE:
            return []
        raise Declined("solutions with no end" if past is not None else "a range is not decided")


class Record:
    """All that solve's method knows of one function, which each module reads from here:

    - `row`, how it is undone and where it has a value, where it has a row of its own; `on_the_line`,
      the row it has on the real line alone;
    - `of_e`, the function written with y, where y is e to what is inside it, or, where `turned`, e to i
      times that: it is solved for y (rewrites.py);
    - `real`, whether it is real of what is real, wherever it has a value, or ALWAYS;
    - `undoes`, the function it undoes: sin(sin⁻¹ u) is u wherever sin⁻¹ u has a value;
    - `divides`, the function it divides by, of the same number, and has no value where that is 0;
    - `cut`, the axis its cut runs along, 0 the real one and 1 the imaginary one, and the two numbers on
      it between which it is not cut (stands.py)."""

    def __init__(self, row=None, on_the_line=None, of_e=None, turned=False, real=False, undoes=None,
                 divides=None, cut=None):
        self.row, self.on_the_line, self.of_e, self.turned = row, on_the_line, of_e, turned
        self.real, self.undoes, self.divides, self.cut = real, undoes, divides, cut


def _sum(one):
    return one + 1 / one


def _difference(one):
    return one - 1 / one


ONE = sympy.Integer(1)
WAVE, PAST_ONE, PAST_I = Wave(), (0, -ONE, ONE), (1, -ONE, ONE)
RECORDS = {
    sympy.log: Record(Strip(sympy.exp, True, -sympy.pi, sympy.pi, NEITHER, BOTH), cut=(0, sympy.S.Zero, sympy.oo)),
    sympy.asin: Record(Strip(sympy.sin, False, -HALF, HALF, UP, DOWN), cut=PAST_ONE),
    sympy.acos: Record(Strip(sympy.cos, False, sympy.S.Zero, sympy.pi, UP, DOWN), cut=PAST_ONE),
    sympy.atan: Record(Strip(sympy.tan, False, -HALF, HALF, (-1,), (1,)), real=True, cut=PAST_I),
    sympy.asinh: Record(Strip(sympy.sinh, True, -HALF, HALF, DOWN, UP), real=True, cut=PAST_I),
    sympy.atanh: Record(Strip(sympy.tanh, True, -HALF, HALF, (1,), (-1,)), cut=PAST_ONE),
    sympy.acosh: Record(Strip(sympy.cosh, True, -sympy.pi, sympy.pi, NEITHER, BOTH, right=True),
                        cut=(0, ONE, sympy.oo)),
    sympy.exp: Record(Exponential(), real=True, undoes=sympy.log),
    sympy.Abs: Record(Size(), real=ALWAYS),
    OddRoot: Record(real=True),
    sympy.sinh: Record(of_e=lambda one: _difference(one) / 2, real=True, undoes=sympy.asinh),
    sympy.cosh: Record(of_e=lambda one: _sum(one) / 2, real=True, undoes=sympy.acosh),
    sympy.tanh: Record(of_e=lambda one: _difference(one) / _sum(one), real=True, undoes=sympy.atanh,
                       divides=sympy.cosh),
    sympy.sin: Record(on_the_line=WAVE, of_e=lambda one: _difference(one) / (2 * sympy.I), turned=True, real=True,
                      undoes=sympy.asin),
    sympy.cos: Record(on_the_line=WAVE, of_e=lambda one: _sum(one) / 2, turned=True, real=True, undoes=sympy.acos),
    sympy.tan: Record(of_e=lambda one: _difference(one) / (sympy.I * _sum(one)), turned=True, real=True,
                      undoes=sympy.atan, divides=sympy.cos),
    sympy.cot: Record(of_e=lambda one: sympy.I * _sum(one) / _difference(one), turned=True, real=True,
                      divides=sympy.sin),
    sympy.sec: Record(of_e=lambda one: 2 / _sum(one), turned=True, real=True, divides=sympy.cos),
    sympy.csc: Record(of_e=lambda one: 2 * sympy.I / _difference(one), turned=True, real=True, divides=sympy.sin),
}


def is_ranged(kind):
    """Whether a function has one value at each number, in a strip, and so is no value twice."""
    return kind in RECORDS and isinstance(RECORDS[kind].row, Strip)
