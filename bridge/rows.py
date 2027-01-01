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
- sin and cos (`Wave`) on the real line, where each is from −1 to 1, and erf (`Rising`) there, which is each
  number between those once.

With names in w, which are read as real numbers, a row says what it asks of them, each a whole statement
with its bound (decide.Asked). Where w may be no real number the range is written of a w whose parts are
known there (decide.Parted), and of any other nothing writes it (decide.UNSAID).

RECORDS holds one record for each function, with its row and all else that the method knows of it, and
`of_power` gives that of a power, by its exponent. A function is added by its record alone. This is the one
place that says where a function is real, where it has no value and where it has a corner: `needed` says it of
a part of a line, and what has no record is told nothing of, and so is refused.
"""

import sympy

from . import decide, decimals, limits

HALF = sympy.pi / 2
PARTS = (sympy.re, sympy.im)
BOTH, NEITHER, UP, DOWN = (-1, 0, 1), (), (0, 1), (-1, 0)
# What a piece that is a root is, beside the functions the others are.
ROOT = "root"
# What a record says of a function that is real of any number.
ALWAYS = "always"


def asked(value, *bounds):
    """What a row asks of a value with names in it, by the relation and the number of each bound: True where
    each holds at every real value of the names, False where one holds at none, and otherwise statements
    that come to the same, the shortest (decide.asks)."""
    found = decide.both(*(decide.asks(value, *bound) for bound in bounds))
    if found and decide.is_short(value):
        # (−a − 1/a)/a is −(a² + 1)/a², which is below 0 whatever a is.
        whole = sympy.together(value)
        shown = found if whole == value else decide.both(*(decide.asks(whole, *bound) for bound in bounds))
        found = found if shown else shown
    return False if found is None else tuple(found) or True


def _unsaid(value):
    return (decide.Asked(value, decide.UNSAID),)


def _between(value, low, high, at_low, at_high):
    """What is asked of a value with names in it to have its real part from `low` to `high`, and at an end its
    other part on a side of 0 that is among those for it."""
    def bounds(way):
        return [bound for bound in ((decide.GE if way in at_low else decide.GT, low),
                                    (decide.LE if way in at_high else decide.LT, high)) if bound[1].is_finite]

    def is_in(end, sides, inner):
        # Whether what is not real is on the inner side of an end, at all of the names or at none.
        if not end.is_finite:
            return True
        if parts.plain == end:
            return None if (0 in sides) != (parts.way in sides) else parts.way in sides
        return next((found for found, relation in ((True, inner), (False, decide.MIRRORED[inner]))
                     if decide.asks(parts.plain, relation, end) == []), None)

    if decide.is_real_valued(value):
        return asked(value, *bounds(0))
    parts = decide.parted(value)
    if parts is None:
        return _unsaid(value)
    if parts.under is None:
        return asked(parts.plain, *bounds(parts.way))
    ends = is_in(low, at_low, decide.GT), is_in(high, at_high, decide.LT)
    if False in ends:
        # It is in the range only where it is real.
        return asked(value, *bounds(0))
    if None in ends:
        return _unsaid(value)
    # It is in the range wherever it is not real, and where it is, up to the end its root goes to.
    end, sides = (high, at_high) if parts.way > 0 else (low, at_low)
    return True if end.is_infinite else asked(
        (end - parts.plain) ** 2 - parts.number ** 2 * parts.under, (decide.GE if 0 in sides else decide.GT,))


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
    return {decide.ZERO: 0, decide.ABOVE: 1, decide.BELOW: -1}.get(decide.side(PARTS[place](value)))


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
        return [self.back(value, evaluate=sympy.count_ops(value) <= limits.MOST_BUILT and not value.has(decimals.Isolated))]

    def fits(self, value, _=False):
        if value.free_symbols:
            return self._of_names(value)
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
        """Of a value with names in it. Where it is real it is in a strip along the real axis, though to the
        right of 0 alone where `right`, and where it is not its other part is between the ends."""
        if not self.of_imaginary:
            return _between(value, self.low, self.high, self.at_low, self.at_high)
        to_the_right = _between(value, sympy.S.Zero, sympy.oo, UP, NEITHER) if self.right else True
        if decide.is_real_valued(value) or to_the_right is False:
            return to_the_right
        turns = decide.turns(value)
        if turns is not None and not self.right:
            # Of a sum of logarithms the other part is π for each that is of what is below 0, times its number.
            within = [-1 < turn <= 1 if self.at_high == BOTH else abs(turn) < sympy.S.Half for turn in turns[0]]
            real = decide.both(*(decide.asks(inside, decide.GT) for inside in turns[1]))
            return True if all(within) else _unsaid(value) if any(within) else False if real is None else tuple(real) or True
        parts = decide.parted(value)
        if parts is None or self.right:
            # Of cosh⁻¹ alone what is not real and is to the left of 0 is out of the strip.
            is_left = parts is not None and decide.asks(parts.plain, decide.GE) is None
            return to_the_right if is_left else _unsaid(value)
        end, sides = (self.high, self.at_high) if parts.way > 0 else (self.low, self.at_low)
        side = None if parts.plain.free_symbols or sides in (BOTH, NEITHER) else decide.side(parts.plain)
        if side is not None:
            sides = BOTH if {decide.ABOVE: 1, decide.ZERO: 0, decide.BELOW: -1}[side] in sides else NEITHER
        if parts.under is not None:
            return _unsaid(value) if sides not in (BOTH, NEITHER) else asked(
                parts.under, (decide.GE if sides == BOTH else decide.GT, -(end / parts.number) ** 2))
        past = decide.side(parts.way * (parts.number - end))
        if past in (decide.ABOVE, decide.BELOW):
            return past == decide.BELOW
        return sides == BOTH if past == decide.ZERO and sides in (BOTH, NEITHER) else _unsaid(value)

    @staticmethod
    def _above(parts, value):
        side = _side(parts, 1, value)
        return None if side is None else side >= 0

    def _within(self, parts, value):
        part, low, high = parts[self.of_imaginary], decide.near(self.low), decide.near(self.high)
        if not decide.is_small(part - low) and not decide.is_small(part - high):
            return bool(low < part < high)
        end, sides = (self.low, self.at_low) if decide.is_small(part - low) else (self.high, self.at_high)
        past = decide.side(PARTS[self.of_imaginary](value) - end)
        if past in (decide.ABOVE, decide.BELOW):
            return past == (decide.ABOVE if end == self.low else decide.BELOW)
        if past != decide.ZERO:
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
        if not value.free_symbols:
            return [value ** self.index]
        if self.index % 2 == 0:
            # (b − d)², and not (−b + d)².
            value = min(value, sympy.signsimp(-value), key=lambda one: (len(str(one)), len(sympy.srepr(one))))
        # −i·a²/2, and not (1 − i)²·a²/4.
        number, thing = value.as_independent(*value.free_symbols, as_Add=False)
        return [(sympy.expand(number ** self.index) if number.has(sympy.I) else number ** self.index) * thing ** self.index]

    def fits(self, value, _=False):
        odd = self.index % 2 == 1
        if value.free_symbols:
            return self._of_names(value, odd)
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


    def _of_names(self, value, odd):
        """Of a value with names in it. Where it is real, an odd root is every one, and an even root none below
        0; and where it is not, its angle is to be less than π over the index, or that of an even one."""
        if odd and decide.is_real_valued(value):
            return True
        number, thing = value.as_independent(*value.free_symbols, as_Add=False)
        if decide.side(number) == decide.NOT_REAL and decide.is_real_valued(thing):
            # It is on one line through 0, to one side of it where the thing is above 0 and to the other below.
            ways = self.fits(number), self.fits(-number)
            return _unsaid(value) if None in ways else asked(
                thing, *[bound for is_in, bound in zip(ways, ((decide.LE,), (decide.GE,))) if not is_in])
        parts = None if self.index == 2 or decide.is_real_valued(value) else decide.parted(value)
        if parts is None:
            return _between(value, sympy.S.Zero, sympy.oo, UP, NEITHER) if not odd and (
                self.index == 2 or decide.is_real_valued(value)) else _unsaid(value)
        slope, at_edge = sympy.tan(sympy.pi / self.index), not odd and parts.way > 0
        if parts.under is None:
            return asked(parts.plain, (decide.GE if at_edge else decide.GT, abs(parts.number) / slope))
        square = parts.number ** 2 * parts.under
        if decide.asks(parts.plain, decide.GT) is None:
            # Where it is not real it is not to the right of 0, and so past every edge.
            return asked(value, (decide.GE,)) if not odd else asked(parts.under, (decide.GE,))
        if decide.asks(parts.plain, decide.GT) != []:
            return _unsaid(value)
        found = decide.both(decide.asks((slope * parts.plain) ** 2 + square, decide.GE if at_edge else decide.GT),
                            decide.asks(parts.plain ** 2 - square, decide.GE) if not odd and parts.way < 0 else [])
        return False if found is None else tuple(found) or True


class OddRoot(sympy.Function):
    """The root of odd index of what has a name in it, as the app reads one: the real root where what is
    under it is real, and otherwise the principal one. SymPy's power to a fraction is the principal one
    throughout and it joins two of one thing, as √u·⁶√u is u^(2/3), which is right of principal roots
    alone. It joins nothing with this, so all of the method's working is right whatever the names are, and
    whether an answer can be written is asked once (inner.as_given). A line is built with it for every
    other operation too (build.power), which work by its slope, its value and its power in lowest terms."""
    nargs = 2

    @classmethod
    def eval(cls, under, index):
        # Of a number it is the number the app reads: the real root of one below 0, and SymPy's own of one
        # that is not below 0 or is not real. One whose sign is not told stays as it is.
        if under.is_number and under.is_extended_negative:
            return -(-under) ** (1 / index)
        is_own = under.is_number and (under.is_extended_nonnegative or under.is_extended_real is False)
        return under ** (1 / index) if is_own else None

    def fdiff(self, argindex=1):
        """Its slope by what is under it, as SymPy has that of a power: itself over the index times that. It
        is so of the real root and of the principal one."""
        return self / self.args[0] / self.args[1]

    def _eval_power(self, count):
        """A whole power of it with the power and the index in their lowest terms, as SymPy has a power to a
        fraction: (⁹√u)³ is ∛u and (∛u)³ is u, whatever u is."""
        under, index = self.args
        shared = sympy.igcd(count, index) if count.is_Integer else 1
        if shared == index:
            return under ** (count / index)
        return OddRoot(under, index / shared) ** (count / shared) if shared > 1 else None

    def _eval_is_extended_real(self):
        return True if self.args[0].is_extended_real else None

    def _eval_is_finite(self):
        return True if self.args[0].is_finite else None

    def _eval_evalf(self, prec):
        digits = sympy.core.evalf.prec_to_dps(prec) + 5
        under, index = sympy.N(self.args[0], digits), self.args[1]
        if not under.is_number or under.has(sympy.nan):
            return None
        real, imaginary = under.as_real_imag()
        if real < 0 and decide.is_nothing(imaginary, digits, real):
            return -sympy.N((-real) ** (1 / index), digits)
        return sympy.N(under ** (1 / index), digits)


def odd_root(under, index, turned=False):
    """The root of odd index of what has a name in it, as the app reads one: SymPy's own power where that
    is shown not to be below 0, as the two are then one, less that of −u where u is shown not to be above
    0, and what is above 0 that SymPy takes out of a root taken out, as 2 is of ∛(8a). An odd root of an
    odd root is one root, as is one of a whole power of an odd root of what is real, and one of a product of
    its own powers of what is real is the product of that. Of what has no name and is no number, as f(2),
    it stays as it is. Where `turned` it is that of −u, of which the same is not asked again: both are shown
    of what is 0 at every value, as √(x⁴) − x² is."""
    if under == 0 or not is_told(under):
        return under if under == 0 else OddRoot(under, index)
    number, thing = under.as_independent(*under.free_symbols, as_Add=False)
    powers = [factor.args if factor.is_Pow else (factor, sympy.S.One) for factor in sympy.Mul.make_args(thing)]
    if under.free_symbols and number.is_real and all((count / index).is_Integer and decide.is_real_valued(base)
                                                     for base, count in powers):
        return odd_root(number, index) * sympy.Mul(*(base ** (count / index) for base, count in powers))
    if not turned and decide.holds(decide.Asked(under, decide.LE)):
        return -odd_root(-under, index, True)
    # A function is a name to SymPy here, which looks for the sign of one, and for over 8 s of tanh w, w of 20 operations.
    named = {part: sympy.Dummy() for part in under.atoms(sympy.Function) if part.free_symbols}
    number, rest = (under.xreplace(named) ** sympy.Rational(1, index)).as_independent(
        *(name for name in under.free_symbols if not name.is_positive), *named.values(), as_Add=False)
    if number.is_positive and rest.is_Pow and rest.exp == sympy.Rational(1, index):
        under = rest.base.xreplace({name: part for part, name in named.items()})
    else:
        number = sympy.S.One
    root, count = under.as_base_exp()
    if isinstance(root, OddRoot) and count.is_Integer and (count == 1 or decide.is_real_valued(root.args[0])):
        return number * odd_root(root.args[0], root.args[1] * index) ** count
    # One of what is never below 0 is the principal one, SymPy's own power, wherever it has a value.
    return number * (under ** sympy.Rational(1, index) if decide.is_never_below_0(under) else OddRoot(under, index))


def is_told(under):
    """Whether anything can be shown of the sign of what is under a root: nothing of a name of which nothing
    is known, nor of what has no name and is no number, as f(2), either of which may be below 0."""
    return bool(under.free_symbols) and not (under.is_Symbol and under.is_extended_real is None)


def reduced(value):
    """A value with each power of an odd root in it written with one from 0 to its index, as (∛u)⁴ is
    u·∛u and 1/∛u is (∛u)²/u: two that are the same power of the same root are then written alike. One of a
    whole power is taken again, as ∛(u³) is u where u is real."""
    def is_power(part):
        return part.is_Pow and isinstance(part.base, OddRoot) and part.exp.is_Integer

    def reduce(power):
        (under, index), count = power.base.args, power.exp
        return under ** (count // index) * power.base ** (count % index)
    if not value.has(OddRoot):
        return value
    whole = [part for part in value.atoms(OddRoot) if part.args[0].is_Pow and (part.args[0].exp / part.args[1]).is_Integer]
    return value.xreplace({part: odd_root(*part.args) for part in whole}).replace(is_power, reduce)


class Exponential:
    """e to a power: never 0, and on the real line ln w, where w is above 0."""
    ends = False

    @staticmethod
    def fits(value, real=False):
        zero = decide.is_zero(value)
        if zero is None or zero or not (real and value.free_symbols):
            return None if zero is None else not zero
        # On the real line it is a value above 0 alone. Elsewhere ln w is no real number.
        return asked(value, (decide.GT,))

    @staticmethod
    def real(value):
        if value.free_symbols:
            return [sympy.log(value)]
        side = decide.side(value)
        return None if side is None else [sympy.log(value)] if side == decide.ABOVE else []

    @staticmethod
    def is_turned_to(value):
        """Whether e to i times a real number is ever a number: False where the size of that is not 1, and None
        of any other, as it is one of size 1 at numbers with no end, and of one with names."""
        found = None if value.free_symbols else decide.near(value)
        return None if found is None or decide.is_small(decide.size(found) - 1) else False


class Size:
    """An absolute value: never below 0 or off the real line, and on the real line w and −w."""
    ends = False

    @staticmethod
    def fits(value, _=False):
        if value.free_symbols:
            return asked(value, (decide.GE,))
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


class Rising:
    """A function that on the real line goes up from one number to another, each its limit alone, as erf does from −1
    to 1: every number between them once, and none past them or at them. `back` is what undoes it there, as SymPy has
    it, which the app has no key for: a number of it is given as its decimals."""
    ends = False

    def __init__(self, back, low, high):
        self.back, self.low, self.high = back, low, high

    def fits(self, value, _=False):
        if value.free_symbols:
            raise Declined("the inverse of what has no key for it, of a name")
        sides = decide.side(value - self.low), decide.side(self.high - value)
        return None if None in sides else sides == (decide.ABOVE, decide.ABOVE)

    def real(self, value):
        return [self.back(value)]


class Record:
    """All that solve's method knows of one function, which each module reads from here:

    - `row`, how it is undone and where it has a value, where it has a row of its own; `on_the_line`,
      the row it has on the real line alone;
    - `of_e`, the function written with y, where y is e to what is inside it, or, where `turned`, e to i
      times that: it is solved for y (rewrites.py);
    - `real`, whether it is real of what is real, wherever it has a value, or ALWAYS;
    - `undoes`, the function it undoes: sin(sin⁻¹ u) is u wherever sin⁻¹ u has a value;
    - `divides`, the function it divides by, of the same number, and has no value where that is 0;
    - `under`, the function it is 1 over wherever that has a value, as sec is 1/cos, and what SymPy undoes it by, of
      which the app has no key;
    - `cut`, the axis its cut runs along, 0 the real one and 1 the imaginary one, and the two numbers on
      it between which it is not cut (stands.py): along the real one it is real between them alone;
    - `ends`, whether it has a value at those two, or None where that is not told;
    - `corners`, the numbers at which it is real on both sides, and is not smooth: a corner, a cusp, or a
      slope with no end, or one that turns with no end, as that of x^(4/3);
    - `once`, whether it is no number twice, and so is real of nothing that is not real."""

    def __init__(self, row=None, on_the_line=None, of_e=None, turned=False, real=False, undoes=None,
                 divides=None, under=None, cut=None, ends=False, corners=(), once=False):
        self.row, self.on_the_line, self.of_e, self.turned = row, on_the_line, of_e, turned
        self.real, self.undoes, self.divides, self.under, self.cut = real, undoes, divides, under, cut
        self.ends, self.corners, self.once = ends, corners, once or isinstance(row, Strip)

    def off_its_ends(self, inside):
        """How far `inside`, any number, is off each end of the cut that has no value: i times the number of `cut`
        where that is along the imaginary axis, as tan⁻¹ has none at ±i."""
        ends = () if self.cut is None or self.ends else [end * sympy.I ** self.cut[0] for end in self.cut[1:] if end.is_finite]
        return [inside - end if end else inside for end in ends]

    def without_a_value(self, inside):
        """What is 0 where the function of `inside`, any number, has no value."""
        return self.off_its_ends(inside) + ([] if self.divides is None else [self.divides(inside)])

    def needed(self, inside, *others):
        """What it asks of `inside`, and of what else it is of, to be a real number (`Needed`)."""
        bounds = [] if self.cut is None or self.cut[0] else [
            decide.Asked(inside, relation if self.ends else decide.STRICT[relation], end)
            for relation, end in zip((decide.GE, decide.LE), self.cut[1:]) if end.is_finite]
        # ±i is no real number, and what tanh divides by, cosh, is 0 at none.
        apart = self.off_its_ends(inside) if bounds else []
        if self.divides is not None and self.divides(REAL).is_zero is not False:
            apart.append(self.divides(inside))
        return Needed([*others, *([] if self.real == ALWAYS else [inside])], bounds, self.once, self.ends is not None,
                      apart, [inside - corner for corner in self.corners])


class Needed:
    """What a part asks to be a real number: that each of `insides` is real, and that each of `bounds`, statements of
    them (decide.Asked), holds. `is_once` says that it is real of nothing that is not real, and `is_told` that it is
    real nowhere else. `apart` is what is 0 at a real number at which it has no value, among them an end of the
    bounds that does not belong, and `corners` what is 0 at a corner."""

    def __init__(self, insides, bounds, is_once, is_told, apart, corners):
        self.insides, self.bounds, self.is_once, self.is_told = insides, bounds, is_once, is_told
        self.apart, self.corners = apart, corners


# What stands for any real number.
REAL = sympy.Dummy(real=True)
UNKNOWN = Record()


def _sum(one):
    return one + 1 / one


def _difference(one):
    return one - 1 / one


ONE = sympy.Integer(1)
WAVE, PAST_ONE, PAST_I = Wave(), (0, -ONE, ONE), (1, -ONE, ONE)
REALS_ABOVE_0 = (0, sympy.S.Zero, sympy.oo)
RECORDS = {
    sympy.log: Record(Strip(sympy.exp, True, -sympy.pi, sympy.pi, NEITHER, BOTH), cut=REALS_ABOVE_0),
    sympy.asin: Record(Strip(sympy.sin, False, -HALF, HALF, UP, DOWN), cut=PAST_ONE, ends=True),
    sympy.acos: Record(Strip(sympy.cos, False, sympy.S.Zero, sympy.pi, UP, DOWN), cut=PAST_ONE, ends=True),
    sympy.atan: Record(Strip(sympy.tan, False, -HALF, HALF, (-1,), (1,)), real=True, cut=PAST_I),
    sympy.asinh: Record(Strip(sympy.sinh, True, -HALF, HALF, DOWN, UP), real=True, cut=PAST_I, ends=True),
    sympy.atanh: Record(Strip(sympy.tanh, True, -HALF, HALF, (1,), (-1,)), cut=PAST_ONE),
    sympy.acosh: Record(Strip(sympy.cosh, True, -sympy.pi, sympy.pi, NEITHER, BOTH, right=True),
                        cut=(0, ONE, sympy.oo), ends=True),
    sympy.exp: Record(Exponential(), real=True, undoes=sympy.log),
    sympy.Abs: Record(Size(), real=ALWAYS, corners=(sympy.S.Zero,)),
    OddRoot: Record(real=True, corners=(sympy.S.Zero,), once=True),
    sympy.erf: Record(on_the_line=Rising(sympy.erfinv, -ONE, ONE), real=True),
    sympy.erfi: Record(real=True),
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
                      divides=sympy.sin, under=(sympy.tan, sympy.acot)),
    sympy.sec: Record(of_e=lambda one: 2 / _sum(one), turned=True, real=True, divides=sympy.cos,
                      under=(sympy.cos, sympy.asec)),
    sympy.csc: Record(of_e=lambda one: 2 * sympy.I / _difference(one), turned=True, real=True, divides=sympy.sin,
                      under=(sympy.sin, sympy.acsc)),
}


def record(kind):
    """What is known of a function: its record, or one that says nothing of it, as of the gamma function."""
    return RECORDS.get(kind, UNKNOWN)


def of_power(count, is_principal=True):
    """The record of a power, by its exponent: a whole one is real of what is real, and so is one to a fraction
    with an odd number below as the app reads it, by the real root (OddRoot). SymPy's own is the principal one,
    which, as one with an even number below and one to what is no fraction, is real of what is not below 0. Of
    one to what is not told to be a fraction or none, as uⁿ, it is told that it is real above 0 alone."""
    once = bool((1 / count).is_Integer)
    if count.is_Integer or count.is_Rational and count.q % 2 and not is_principal:
        return Record(real=True, divides=(lambda base: base) if count.is_negative else None, once=once,
                      corners=() if count.is_Integer or count.is_negative else (sympy.S.Zero,))
    return Record(real=True, cut=REALS_ABOVE_0, ends=sympy.re(count).is_positive if count.is_rational is not None else None, once=once)


def record_of(part):
    """The record of what a part is, a function or a power, or None where it has none."""
    if not part.is_Pow:
        return RECORDS.get(type(part))
    with sympy.evaluate(True):
        return of_power(part.exp if part.exp.is_Rational else part.exp.doit())


def needed(part):
    """What a function or a power asks of what is inside it to be a real number (`Needed`), or None where it has no
    record. This is the one question that says where a line is real, and where it is cut."""
    known = record_of(part)
    return known and known.needed(part.args[0], *([part.exp] if part.is_Pow else []))


def undone_on_the_line(kind, value):
    """The real numbers at which sinh, cosh or tanh is `value`, a number: its inverse, and for cosh less it too, which
    is shorter than the logarithm it is by its powers of e. None of another function, and where a side is not decided."""
    if kind not in (sympy.sinh, sympy.cosh, sympy.tanh) or (side := decide.side(value)) is None:
        return None
    if side == decide.NOT_REAL:
        return []
    side = decide.ABOVE if kind is sympy.sinh else decide.side(value - 1 if kind is sympy.cosh else 1 - value ** 2)
    if side != decide.ABOVE:
        return None if side is None else [sympy.S.Zero] if side == decide.ZERO and kind is sympy.cosh else []
    back = RECORDS[kind].undoes(value, evaluate=sympy.count_ops(value) <= limits.MOST_BUILT and not value.has(decimals.Isolated))
    return [back, -back] if kind is sympy.cosh else [back]


def by_one_over(value):
    """A value with each function that is 1 over another written so, and what SymPy undoes it by with what undoes the
    other: cot⁻¹ u is tan⁻¹(1/u). One that is 0 where the other has no value, as cot is, stays where the other is not
    there too of the same number."""
    def written(part):
        known = RECORDS.get(type(part), UNKNOWN)
        over = known.under and known.under[0](*part.args)
        return 1 / over if over and (known.under[0] is known.divides or value.has(over)) else part
    for over, back in (known.under for known in RECORDS.values() if known.under):
        value = value.replace(back, lambda inside, own=RECORDS[over].undoes: own(1 / inside))
    return value.replace(lambda part: isinstance(part, sympy.Function), written)


def is_ranged(kind):
    """Whether a function has one value at each number, in a strip, and so is no value twice."""
    return kind in RECORDS and isinstance(RECORDS[kind].row, Strip)
