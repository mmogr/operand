"""The points marked on a curve: where it is 0, and where it turns. It answers
a request of its own (PointsRequest.swift), which names places to look, each
a span of the variable found from the curve's samples, and gives each point it
can prove is in one. One it cannot prove is left out, and nothing is said of
it: that a place has no point is never claimed.

What proves one, from bounds.py, over a span the whole of which the
expression, as typed, has a value in, so that it is continuous there:

- A root: its slope is of one sign all over the span and its value is of
  opposite signs at the two ends, so it is 0 at exactly one number between.
  A pole, a jump over a gap, a hole and an end of the domain are in no such
  span.
- A turning point: the same of the slope and the second derivative, where the
  slope has bounds, so that it goes through 0 and not from one infinity to
  the other. It changes sign there, so an inflection is none.
- A turning point at a corner or a cusp, as of |x| or x^(2/3): what is under
  the absolute value or the odd root is 0 at one number in the span, by the
  first proof, and the slope is of one sign before it and of the other after.
- Any other root, as one at which the curve touches 0 or its domain ends, only
  at a rational number at which the expression, each part a real number, is
  worked out exactly to be 0. A turning point as flat as x⁴ has is one only at
  a rational number at which the slope is exactly 0, too, and is of one sign
  before it and of the other after, or 0.
- Neither of those is in a stretch along which the curve is 0 or level,
  however narrow: beside it the expression is shown to be analytic, as it is
  where nothing under an absolute value or a root is 0, and no inverse sine,
  cosine or cosh is at its end, and is not 0 all the way.

So √x has the root 0, and (x² − 2)² has turning points at ±√2 but no root
there: its height is within 10⁻⁶⁰ of 0, which does not show that it is 0.

A coordinate is exact when the simplest rational number near the point is shown
to be the point exactly. Otherwise it is a decimal of DIGITS digits, held by
the same proof on both sides of it, RELATIVE its size away, unless the request
asks for its exact form, which solved.py looks for. A height is not
given where it cannot be told from 0 and is not shown to be 0, or is not known
to DIGITS digits.

A request is answered place by place until it has done MOST_WORK, and says how
many it `looked` in: the rest are for another request, so that a line waits
for no more than one. A place with more in it than PLACE_WORK finds, as sin(1/x)
has about 0, gives the points it has. A request for exact forms is for the
points of one kind alone (SOLVED), and looks in every place it names: it may
take as long as solve does, and is one a line stops.
"""

import json

import sympy

from . import bounds, build, coding, decimals, roots, sample, searches, sentences, state, write, zero
from .bounds import Unbounded, Undefined
from .coding import Name, Refused

PREFIX = b'{"version":%d,"points":' % coding.VERSION
KEYS = ["version", "points", "variable", "places"]
MEETING_KEYS = ["version", "points", "meets", "variable", "places"]
MOST_PLACES = 64
# What a request may ask for the exact forms of, each with the order of what
# is 0 at one: the value or the slope.
SOLVED = {"roots": 0, "turns": 1}
# The largest expression that is looked at. An expression costs 1 for each
# node, and more for a function and for a long number, by its bits.
MOST_COST = 150
NUMBER_BITS = 1_000
FUNCTION_COST = 4
RECIPROCAL_COST = 8
# The most spans one search of a place looks at. Work is counted as the cost
# of an expression for each time its bounds are worked out in doubles:
# PLACE_WORK is for the roots of a place, and again for its turning points.
MOST_SPANS = 400
# The most derivatives of a part looked at to show it is 0 at one number alone.
MOST_ORDER = 8
MOST_WORK = 16_000
PLACE_WORK = 16_000
# What working one out in many digits, or exactly, costs against doubles.
PRECISE_WORK = 40
EXACT_WORK = 120
DIGITS = 30
# The digits a decimal is worked out with, and how near it is held to the
# point, against its size.
WORKING = 50
RELATIVE = sympy.Float(10, WORKING) ** -32
# A span this narrow, against its place, is not divided further.
NARROW = 2.0 ** -44
# How much of a place is looked at whole where the work on it ran out.
CLOSE = 2.0 ** -8
# Where a span is divided: not in half, as a point is often there.
DIVIDED = 0.4871
# The largest power that is worked out exactly.
MOST_POWER = 1_000
# The largest denominator of a number tried as the exact point.
MOST_UNDER = 100_000
# The same once the point is known to DIGITS digits.
MOST_UNDER_PRECISELY = 10 ** 12
# No number larger than this is worked out exactly, and no height larger, or
# nearer to 0 than 1 over it, is given.
LARGEST = sympy.Integer(10) ** 1000
# Nor is one of more bits, in all the whole numbers it is written with: the
# first when it comes of rational numbers alone, by sums, products, quotients
# and whole powers, and the second otherwise, as SymPy looks for the factors
# of what is under a root.
MOST_BITS = 4_000
MOST_ROOT_BITS = 600


class Point:
    """A point found: its place on the axis, a rational number if it is
    exact, how far from it the point may be if it is not, its kinds and its
    height, a SymPy number, or None when that is not known. `zero` is the
    structure that is 0 at the point and nowhere else in a span about it, or
    None when that is the slope of the whole. `span` is one it is proved to
    be the only root in, or for an `order` of 1 the only turning point."""

    def __init__(self, across, reach, kinds, height, order, span, zero=None):
        self.across, self.reach, self.kinds, self.height, self.zero = across, reach, kinds, height, zero
        self.order, self.span = order, span

    def is_same(self, other):
        """Whether the two are shown to be one: exact and equal, or of one
        order with one of them in the span that holds no other. A decimal,
        however near, may otherwise be of a point beside the other."""
        if not self.reach and not other.reach:
            return self.across == other.across
        return self.order == other.order and (self._is_where(other) or other._is_where(self))

    def _is_where(self, other):
        return self.span[0] < other.across - other.reach and other.across + other.reach < self.span[1]

    def take(self, other):
        """Takes in what is known of the same point: its kinds, and its exact
        place if this one has none."""
        kinds = self.kinds + [kind for kind in other.kinds if kind not in self.kinds]
        if self.reach and not other.reach:
            self.across, self.reach, self.height, self.zero = other.across, other.reach, other.height, other.zero
            self.order, self.span = other.order, other.span
        self.kinds = kinds


class Search:
    """The points of a structure over its variable."""

    def __init__(self, structure, variable):
        self.structure, self.variable = structure, variable
        # What has the height of a point: any of these.
        self.curves = [structure]
        self.cost = _cost(structure)
        if self.cost > MOST_COST:
            raise Unbounded("too large an expression")
        self.low = bounds.Expression(structure, variable)
        self.high = bounds.Expression(structure, variable, bounds.Precise(WORKING))
        # The work done, and what it may come to in the search under way.
        self.work = self._most = 0

    def points(self, places, orders=(0, 1), most=MOST_WORK):
        """The points proved in the places, from least to greatest, and how
        many of the places were looked in before `most` work was done. A point
        is in a place from its low end up to, and not at, its high. With an
        order of 0 alone they are the roots, and of 1 the turning points."""
        found, looked, before = [], 0, []
        for low, high in places:
            if self.work >= most:
                break
            looked += 1
            if self._is_passed(looked - 1, low, high):
                before = []
                continue
            here = []
            for order in orders:
                self._most = self.work + PLACE_WORK
                for point in self._of(order, low, high):
                    if not low <= point.across < high:
                        continue
                    # One at the end of a place may be found from both sides.
                    same = next((other for other in before + here if other.is_same(point)), None)
                    if same is None:
                        here.append(point)
                    else:
                        same.take(point)
            found += sorted(here, key=lambda point: point.across)
            before = here
        return found, looked

    def _is_passed(self, _number, _low, _high):
        """Whether no point is looked for in a place, the one of that number."""
        return False

    def _spend(self, precisely=0, quickly=0, exactly=0):
        """Counts so many workings of the whole expression."""
        self.work += (precisely * PRECISE_WORK + quickly + exactly * EXACT_WORK) * self.cost

    def _of(self, order, low, high):
        """The numbers in a place at which the value, or with an `order` of 1
        the slope, changes sign, and the roots that do not."""
        # A point is often at the end of a place: look a little past both.
        margin = (high - low) / 7
        low, high = low - margin, high + margin
        narrow = max((high - low) * NARROW, 64 * bounds.DOUBLE.rounding * max(abs(low), abs(high)))
        crossings, unsettled, wide = self._divided(order, low, high, narrow)
        for span, rises in crossings:
            found = self._settled(self.low, self.high, order, span, rises, lambda number: self._is_zero(order, number))
            if found:
                yield self._point(order, found, rises, span)
            if self.work >= self._most:
                return
        point = None
        for span in unsettled:
            point = self._unsettled(order, *span)
            if point:
                yield point
            if self.work >= self._most:
                return
        # It holds the last of those, and so the point found in that.
        if wide and point is None:
            point = self._unsettled(order, *wide)
            if point:
                yield point

    def _unsettled(self, order, low, high):
        """The point in a span in which it is not proved to cross 0, if there
        is shown to be one."""
        if order == 0:
            number = _simplest(low, high)
            is_root = number is not None and self._is_alone(low, high) and self._is_zero(0, number) and \
                self._is_isolated(number, low, high)
            # Another may be in the span.
            return self._point(0, (number, 0), None, (number, number)) if is_root else None
        found = self._bend(low, high) or self._flat(low, high)
        return self._point(1, found[0], found[1], (low, high), *found[2:]) if found else None

    def _is_isolated(self, number, low, high):
        """Whether a rational number in a span at which the value is 0, and is
        not at the ends, is shown to be in no stretch along which it is. If
        a corner near it stands in the way, it is looked at from nearer."""
        if None not in (self._beside(number, low), self._beside(number, high)):
            return True
        near = sympy.Rational(1, 10 ** DIGITS) * max(abs(number), 1)
        for end in (number - near, number + near):
            if self._beside(number, end) is None:
                return False
            try:
                self._spend(precisely=1)
                if _may_be_zero(self.high.at(sympy.Float(end, WORKING))[0]):
                    return False
            except Undefined as nowhere:
                if not nowhere.everywhere:
                    return False
        return True

    def _beside(self, number, end):
        """The bounds of the expression from a rational number to `end`, if
        it is shown to be analytic all the way between them, and so is 0, or
        level, along no stretch there unless it is all the way: () if it has
        no value between them, and None if neither is shown.

        It is analytic where no part is at an edge, so each that may be must
        be at one at the number and nowhere else (`_is_first`)."""
        middle, end = sympy.Float(number, WORKING), sympy.Float(end, WORKING)
        if sympy.Rational(middle) != number:
            # The number itself must be in the span.
            out = abs(middle) * bounds.Precise(WORKING).rounding
            middle += out if middle > end else -out
        span, sides = (min(middle, end), max(middle, end)), {}
        try:
            for part, zero, needs in self.high.edges:
                self._spend(precisely=1)
                if not all(self._is_first(factor, number, span, end, sides) for factor in _factors(zero)):
                    return None
                last = bounds.Expression(zero, self.variable, bounds.Precise(WORKING), sides).at(end)[0]
                if _may_be_zero(last):
                    return None
                sides[id(part)] = 1 if last[0] > 0 else -1
                if needs and sides[id(part)] != needs:
                    return ()
            self._spend(precisely=1)
            return bounds.Expression(self.structure, self.variable, bounds.Precise(WORKING), sides).over(*span)
        except Undefined as nowhere:
            return () if nowhere.everywhere else None

    def _is_first(self, zero, number, span, end, sides):
        """Whether a part is 0 nowhere in a span but, if there, at the number
        it starts from. It is analytic between by the proof before, and
        either is of one slope, or level, from the number to the end, where it
        is not 0, or that is so of a derivative of it, or one is not 0 in the
        span, and it and each derivative before that are 0 at the number: each
        then goes from 0 one way."""
        for _ in range(MOST_ORDER):
            # A derivative may be longer than the whole.
            self.work += PRECISE_WORK * _cost(zero)
            there = bounds.Expression(zero, self.variable, bounds.Precise(WORKING), sides)
            value, slope, _ = there.over(*span)
            if not _may_be_zero(value):
                return True
            self.work += EXACT_WORK * _cost(zero)
            if not _is_zero(zero, self.variable, number):
                return False
            if not (_may_be_zero(there.at(end)[0]) or slope[0] < 0 < slope[1]):
                return True
            zero = _derivative(zero, self.variable)
            if zero is None or _cost(zero) > MOST_COST:
                return False
        return False

    def _point(self, order, found, rises, span, zero=None):
        """The crossing in a span of the value, or of the slope: a turning
        point is alone, so it is a root too if the value there is exactly 0.
        `zero` is what is 0 at a corner or a cusp."""
        if order == 0:
            return Point(*found, ["root"], sympy.Integer(0), 0, span, self.structure)
        kind = "minimum" if rises else "maximum"
        if not found[1] and self._is_zero(0, found[0]):
            return Point(*found, ["root", kind], sympy.Integer(0), 1, span)
        return Point(*found, [kind], self._height(*found), 1, span, zero)

    def _is_alone(self, low, high):
        """Whether the value is not 0, or there is none, at both ends."""
        for end in (low, high):
            try:
                if _may_be_zero(self.low.at(end)[0]):
                    return False
            except Undefined as nowhere:
                if not nowhere.everywhere:
                    return False
        return True

    def _divided(self, order, low, high, narrow):
        """The spans in which it is proved to cross 0 once, each with whether
        it rises; those too `narrow` to divide of which nothing is proved,
        joined where they meet; and a wider one about the last of those, or
        None if all that is near it was divided."""
        extent = high - low
        spans, crossings, unsettled = 0, [], []
        pending = [(low, high, False)]
        # Half the work is kept for what is found.
        while pending and spans < MOST_SPANS and self.work < self._most - PLACE_WORK // 2:
            low, high, is_widened = pending.pop()
            spans += 1
            self._spend(quickly=1)
            try:
                crosses = self._crosses(order, low, high)
            except Undefined as nowhere:
                if nowhere.everywhere:
                    continue
                crosses = None
            if crosses is False:
                continue
            if crosses is not None:
                if crosses in ("rises", "falls"):
                    crossings.append(((low, high), crosses == "rises"))
                elif not is_widened:
                    # It is 0 near an end: look a little past both.
                    pending.append((low - (high - low) / 9, high + (high - low) / 9, True))
                continue
            if high - low > narrow:
                middle = low + (high - low) * DIVIDED
                pending += [(middle, high, False), (low, middle, False)]
            elif unsettled and unsettled[-1][1] == low:
                unsettled[-1] = (unsettled[-1][0], high)
            else:
                unsettled.append((low, high))
        if not unsettled or not pending:
            return crossings, unsettled, None
        # Doubles do not tell it from 0 some way about a flat root, as that
        # of sin x - x.
        low, high = unsettled[-1]
        while pending and pending[-1][1] - low <= extent * CLOSE:
            high = pending.pop()[1]
        return crossings, unsettled, (low - (high - low) / 8, high)

    def _crosses(self, order, low, high):
        """Whether it is 0 once in the span and `rises` or `falls` there:
        False if it is proved not to be 0, None if nothing is, and `ends` if
        it may be 0 at an end."""
        found = self.low.over(low, high)
        if not _may_be_zero(found[order]):
            return False
        if _may_be_zero(found[order + 1]) or not _has_ends(found[order]):
            self._spend(quickly=2)
            found = self.low.close(low, high)
            if not _may_be_zero(found[order]):
                return False
            if _may_be_zero(found[order + 1]) or not _has_ends(found[order]):
                return None
        self._spend(quickly=2)
        first, last = self.low.at(low)[order], self.low.at(high)[order]
        if _may_be_zero(first) or _may_be_zero(last):
            return "ends"
        if (first[0] > 0) == (last[0] > 0):
            return False
        return "rises" if last[0] > 0 else "falls"

    def _settled(self, low, high, order, span, rises, is_exact):
        """The number at which it crosses 0 in a span it is proved to cross
        it once in, and how far from it the crossing may be: exact, and 0, if
        `is_exact` says the simplest number near it is the crossing. None if
        it cannot be held so near."""
        try:
            near = _near(low, order, *span)
            self._spend(quickly=8)
            reach = 1e-12 * max(abs(near), (span[1] - span[0]) * 1e-3)
            exact = _simplest(max(near - reach, span[0]), min(near + reach, span[1]))
            if exact is not None and is_exact(exact):
                return exact, 0
            number = sympy.Float(near, WORKING)
            for turn in range(3):
                self._spend(precisely=4)
                for _ in range(2):
                    there = high.at(number)
                    slope = _middle(there[order + 1])
                    # A slope with no bound may be an infinity, or none.
                    if slope and (isinstance(slope, (int, float)) or slope.is_finite):
                        number = sympy.Float(number - _middle(there[order]) / slope, WORKING)
                if self._holds(high, order, span, rises, number):
                    return self._found(number, is_exact)
                if turn == 0 and order == 0:
                    # Newton's steps lead away from where an odd root is 0:
                    # there what is under it is 0.
                    for part, _ in low.bent(near - reach, near + reach):
                        found = self._under(part[1], span)
                        if found and self._holds(high, order, span, rises, sympy.Float(found[0][0], WORKING)):
                            return self._found(found[0][0], is_exact)
        except (Undefined, ZeroDivisionError):
            pass
        return None

    def _holds(self, high, order, span, rises, number):
        """Whether it is of opposite signs just either side of a number in
        the span, as it is on the two sides of the crossing."""
        reach = RELATIVE * abs(number)
        if not span[0] < number - reach < number + reach < span[1]:
            return False
        first, last = high.at(number - reach)[order], high.at(number + reach)[order]
        return bool(first[1] < 0 < last[0]) if rises else bool(last[1] < 0 < first[0])

    @staticmethod
    def _found(number, is_exact):
        reach = RELATIVE * abs(number)
        exact = _simplest(number - reach, number + reach, MOST_UNDER_PRECISELY)
        return (exact, 0) if exact is not None and is_exact(exact) else (number, reach)

    def _under(self, under, span):
        """The number in the span at which what is under an absolute value or
        an odd root is 0, as `_settled` gives it, and whether it rises there.
        None if it is not proved to cross 0 there once."""
        rough = bounds.Expression(under, self.variable)
        slope, first, last = rough.over(*span)[1], rough.at(span[0])[0], rough.at(span[1])[0]
        if any(map(_may_be_zero, (slope, first, last))) or (first[0] > 0) == (last[0] > 0):
            return None
        rises = slope[0] > 0
        found = self._settled(
            rough, bounds.Expression(under, self.variable, bounds.Precise(WORKING)), 0, span, rises,
            lambda number: _is_zero(under, self.variable, number))
        return found and (found, rises)

    def _bend(self, low, high):
        """The turning point at a corner or a cusp in a span, as `_settled`
        gives it, whether the curve rises after it, and what is 0 there."""
        found, shared, before, after = None, None, {}, {}
        self._spend(quickly=8)
        try:
            for part, _ in self.low.bent(low, high):
                here = self._under(part[1], (low, high))
                # Two parts must bend at one number, and not only near it.
                if here is None or found is not None and (found != here[0] or found[1]) and part[1] != shared:
                    return None
                if found is None:
                    found, shared = here[0], part[1]
                before[id(part)], after[id(part)] = (-1, 1) if here[1] else (1, -1)
        except Undefined:
            return None
        if found is None:
            return None
        try:
            first, last = (bounds.Expression(self.structure, self.variable, sides=sides).over(low, high)[1]
                           for sides in (before, after))
        except Undefined:
            return None
        if first[1] < 0 < last[0]:
            return found, True, shared
        return (found, False, shared) if last[1] < 0 < first[0] else None

    def _flat(self, low, high):
        """A turning point at a rational number at which the slope is exactly
        0, though so may the second derivative be, as x⁴ has."""
        number = _simplest(low, high)
        if number is None or not low < number < high or not self._is_zero(1, number):
            return None
        try:
            ends = self.low.at(low)[1], self.low.at(high)[1]
        except Undefined:
            return None
        if any(map(_may_be_zero, ends)):
            return None
        before, after = self._beside(number, low), self._beside(number, high)
        if not before or not after:
            return None
        if before[1][1] <= 0 <= after[1][0]:
            return (number, 0), True
        return ((number, 0), False) if after[1][1] <= 0 <= before[1][0] else None

    def _is_zero(self, order, number):
        """Whether the value, or the slope, is exactly 0 at a rational
        number."""
        try:
            self._spend(quickly=1)
            if not _may_be_zero(self.high.at(sympy.Float(number, WORKING))[order]):
                return False
        except Undefined:
            # As one at the end of the domain may be.
            pass
        self._spend(exactly=1)
        return _is_zero(self.structure, self.variable, number, order)

    def _height(self, across, reach):
        """The height at a point: a SymPy number, exact or a decimal of
        DIGITS digits, or None when it is not known so nearly."""
        heights = (self._height_of(curve, across, reach) for curve in self.curves)
        return next((height for height in heights if height is not None), None)

    def _height_of(self, structure, across, reach):
        self._spend(precisely=1, exactly=0 if reach else 1)
        if not reach:
            exact = exactly(structure, self.variable, across)
            if exact is not None and roots.exact(exact[0]):
                return exact[0]
        for digits in (WORKING, 2 * WORKING):
            middle, precise = sympy.Float(across, digits), bounds.Precise(digits)
            # As far as the point may be from its decimal.
            out = max(reach, abs(middle) * precise.rounding)
            try:
                low, high = bounds.Expression(structure, self.variable, precise).close(
                    middle - out, middle + out)[0]
            except Undefined:
                return None
            if low > 0 or high < 0:
                if not 1 / LARGEST < max(abs(low), abs(high)) < LARGEST:
                    return None
                if high - low <= abs(low) * sympy.Float(10, digits) ** -DIGITS:
                    return sympy.Float((low + high) / 2, DIGITS)
        return None


def _cost(structure):
    """What working the bounds of a structure out once costs."""
    if isinstance(structure, int):
        return 1 + structure.bit_length() // NUMBER_BITS
    if not isinstance(structure, list) or structure[0] == "constant":
        return 1
    if structure[0] == "decimal":
        return 1 + _decimal_bits(*structure[1:]) // NUMBER_BITS
    head, children = structure[0], structure[1:]
    is_function = head in bounds.FUNCTIONS or head in ("pow", "root") and varies(children[1])
    return sum(map(_cost, children)) + (
        RECIPROCAL_COST if head in ("cot", "sec", "csc") else FUNCTION_COST if is_function else 1)


def _decimal_bits(digits, places):
    """The most bits a decimal has over 10 to the power of its places."""
    return digits.bit_length() + 10 * places // 3 + 1


def _bits(number):
    """The bits of all the whole numbers a SymPy number is written with, those
    under a root as many times as SymPy may raise them to a power."""
    if number.is_Rational:
        return number.p.bit_length() + number.q.bit_length()
    if number.is_Pow and number.exp.is_Rational:
        return _bits(number.base) * _times(number.exp)
    return sum(map(_bits, number.args))


def _times(power):
    """The larger of the two whole numbers a rational power is written with:
    a^(1/9) of a denominator is worked out from its power of 8."""
    return max(abs(power.p), power.q)


def varies(structure):
    return isinstance(structure, Name) or isinstance(structure, list) and any(map(varies, structure[1:]))


def _factors(structure):
    """Parts of a structure, one of which is 0 wherever it is."""
    if isinstance(structure, list):
        head, children = structure[0], structure[1:]
        if head == "mul":
            return [factor for child in children for factor in _factors(child)]
        if head in ("abs", "div", "atan", "sinh", "tanh", "asinh", "sqrt"):
            return _factors(children[0])
        if head == "root" or head == "pow" and children[0] != ["constant", "e"]:
            exponent = bounds.power_of(head, children)
            if exponent is not None and exponent[0] > 0:
                return _factors(children[0])
    return [structure]


def _derivative(structure, variable):
    """The derivative of a structure of whole powers, sums, products and a few
    functions that are smooth wherever they have a value, or None."""
    if not varies(structure):
        return 0
    if isinstance(structure, Name):
        return 1
    head, children = structure[0], structure[1:]
    slopes = [_derivative(child, variable) for child in children]
    if None in slopes:
        return None
    if head == "add":
        return _sum(slopes)
    if head == "mul":
        return _sum([_product([slope, *children[:place], *children[place + 1:]])
                     for place, slope in enumerate(slopes)])
    under, slope = children[0], slopes[0]
    if head == "div":
        over = _sum([_product([slope, children[1]]), _product([-1, under, slopes[1]])])
        return over if over == 0 else ["div", over, ["pow", children[1], 2]]
    if head == "pow" and isinstance(children[1], int):
        power = children[1] - 1
        return _product([children[1], under if power == 1 else 1 if power == 0 else ["pow", under, power], slope])
    if head == "pow" and under == ["constant", "e"]:
        return _product([structure, slopes[1]])
    if head == "degrees":
        return 0 if slope == 0 else ["degrees", slope]
    outer = {
        "sin": ["cos", under], "cos": ["mul", -1, ["sin", under]], "exp": structure,
        "ln": ["div", 1, under], "log": ["div", 1, ["mul", under, ["ln", 10]]],
        "sinh": ["cosh", under], "cosh": ["sinh", under], "tan": ["add", 1, ["pow", structure, 2]],
        "tanh": ["add", 1, ["mul", -1, ["pow", structure, 2]]], "atan": ["div", 1, ["add", 1, ["pow", under, 2]]],
    }.get(head)
    return outer and _product([outer, slope])


def _sum(parts):
    parts = [part for part in parts if part != 0]
    return ["add", *parts] if len(parts) > 1 else parts[0] if parts else 0


def _product(parts):
    if 0 in parts:
        return 0
    parts = [part for part in parts if part != 1]
    return ["mul", *parts] if len(parts) > 1 else parts[0] if parts else 1


def _may_be_zero(bound):
    return bound[0] <= 0 <= bound[1]


def _has_ends(bound):
    return -bounds.INFINITY < bound[0] and bound[1] < bounds.INFINITY


def _middle(bound):
    return bound[0] + (bound[1] - bound[0]) / 2


def _near(low, order, first, last):
    """A double near the number in a span at which it crosses 0 once."""
    rises = low.at(last)[order][0] > 0
    number = first + (last - first) / 2
    for _ in range(80):
        found = low.at(number)
        value = _middle(found[order])
        if (value > 0) == rises:
            last = number
        else:
            first = number
        slope = _middle(found[order + 1])
        following = number - value / slope if slope else first
        if not first < following < last:
            following = first + (last - first) / 2
        if value == 0 or abs(following - number) <= 4 * bounds.DOUBLE.rounding * abs(number):
            break
        number = following
    return number


def _simplest(low, high, most=MOST_UNDER):
    """The rational number of the smallest denominator from `low` to `high`,
    or None if that is more than `most`."""
    low, high = sympy.Rational(low), sympy.Rational(high)
    if low <= 0 <= high:
        return sympy.Integer(0)
    if high < 0:
        found = _simplest(-high, -low, most)
        return None if found is None else -found
    # Down the continued fraction the two have in common.
    wholes = []
    while True:
        whole = sympy.ceiling(low)
        if whole <= high:
            break
        wholes.append(whole - 1)
        low, high = 1 / (high - whole + 1), 1 / (low - whole + 1)
        if len(wholes) > 64:
            return None
    found = whole
    for part in reversed(wholes):
        found = part + 1 / found
    return found if found.q <= most else None


def exactly(structure, variable, number):
    """The exact value and slope of a structure at a rational number, the
    slope None where none is known. None if any part has no value, is not
    shown to be real or on one side of 0 or at it, or may be of more than
    MOST_BITS, which is asked before it is worked out.

    So no part that is 0 is left as a sum of roots for what holds it. A part of
    a sum may be: 1 + √2 − √2, with the last two written another way, is not 0
    and stands as it is."""
    if isinstance(structure, Name):
        return (number, sympy.Integer(1)) if structure == variable else None
    if isinstance(structure, int):
        return None if structure.bit_length() > MOST_BITS else (sympy.Integer(structure), sympy.Integer(0))
    head, children = structure[0], structure[1:]
    if head == "decimal" and _decimal_bits(*children) > MOST_BITS:
        return None
    if head in ("constant", "decimal"):
        value = _settled(build.build(structure))
        return None if value is None else (value, sympy.Integer(0))
    if head not in build.HEADS and head not in build.FUNCTIONS:
        return None
    parts = [exactly(child, variable, number) for child in children]
    if any(part is None for part in parts):
        return None
    values, slopes = [part[0] for part in parts], [part[1] for part in parts]
    if not _is_small(head, values, slopes):
        return None
    made = build.HEADS[head] if head in build.HEADS else build.FUNCTIONS[head]
    if head in build.FUNCTIONS and len(values) == 1 and _settled(1 - abs(values[0])) == 0:
        # Where an inverse function ends, and ln is 0.
        values[0] = sympy.sign(values[0])
    try:
        value = _settled(made(*values))
    except Refused:
        return None
    if value is None:
        return None
    slope = _slope(head, made, values, slopes)
    return value, None if slope is None else _settled(slope)


def _is_small(head, values, slopes):
    """Whether the value and the slope of a head, worked out from those of
    what is in it, are sure to be of few enough bits."""
    numbers = values + [slope for slope in slopes if slope is not None]
    size, power = sum(map(_bits, numbers)), sympy.Integer(1)
    if head in ("pow", "root"):
        if head == "root" and values[1] == 0:
            return False
        power = values[1] if head == "pow" else 1 / values[1]
        if not abs(sympy.N(power, 15)) < MOST_POWER:
            return False
        if power.is_Rational:
            size *= _times(power)
    is_rational = head in ("add", "mul", "div", "abs", "pow", "root") and power.is_Integer \
        and all(number.is_Rational for number in numbers)
    return size <= (MOST_BITS if is_rational else MOST_ROOT_BITS)


def _slope(head, made, values, slopes):
    """The slope of a head from the values and the slopes of what is in it,
    or None."""
    if None in slopes:
        return None
    if all(slope == 0 for slope in slopes):
        return sympy.Integer(0)
    if head == "add":
        return sympy.Add(*slopes)
    if head == "mul":
        return sympy.Add(*(
            sympy.Mul(slope, *values[:place], *values[place + 1:]) for place, slope in enumerate(slopes)))
    if head == "div":
        return slopes[0] / values[1] - values[0] * slopes[1] / values[1] ** 2
    if head == "abs":
        return None if values[0] == 0 else sympy.sign(values[0]) * slopes[0]
    if head == "pow" and slopes[1] != 0:
        return made(*values) * (slopes[1] * sympy.log(values[0]) + values[1] * slopes[0] / values[0]) \
            if values[0].is_positive else None
    if head == "pow" and values[1] == 0:
        return sympy.Integer(0)
    if head in ("pow", "root", "sqrt"):
        power = values[1] if head == "pow" else sympy.Rational(1, 2) if head == "sqrt" else 1 / values[1]
        if head == "root" and slopes[1] != 0 or values[0] == 0 and not power > 1:
            return None
        return power * slopes[0] * made(*values) / values[0] if values[0] != 0 else sympy.Integer(0)
    if len(values) != 1:
        return None
    inner = sympy.Dummy(real=True)
    return sympy.diff(made(inner), inner).subs(inner, values[0]) * slopes[0]


def _settled(number):
    """A number, or 0 if it is shown to be that. None if it may be and is not
    shown to be, or if it is not shown to be a real number of no great size
    with no decimal in it."""
    if not isinstance(number, sympy.Expr) or number.has(sympy.Float, sympy.nan, sympy.zoo, sympy.oo, -sympy.oo):
        return None
    if number.is_Rational:
        return number if _bits(number) <= MOST_BITS and abs(number) < LARGEST else None
    if _bits(number) > MOST_ROOT_BITS:
        # Of a longer one that is 0 SymPy may give digits that are not 0, as
        # ones it knows.
        return None
    # Of 1 bit where it cannot be told from 0.
    near = sympy.N(number, 15)
    if near == 0 or near.is_Float and near._prec == 1:
        return sympy.Integer(0) if zero.is_shown(number) else None
    # One of roots alone is finite, and real if its decimal is: what is under
    # each root was told from 0 before it was put there.
    is_real = near.is_Float if zero.is_of_roots(number) else number.is_real and number.is_finite
    return number if is_real and abs(near) < LARGEST else None


def _is_zero(structure, variable, number, order=0):
    found = exactly(structure, variable, number)
    return found is not None and found[order] == 0


def request(data):
    """The expression, the one whose curve it meets or None, the variable, the
    places and the kind whose exact forms are asked for or None, that `data`
    encodes."""
    if len(data) > coding.MAXIMUM_BYTES:
        raise Refused("too many bytes")
    try:
        found = json.loads(data.decode("utf-8"), parse_int=coding.whole, parse_constant=_refused)
    except (ValueError, RecursionError) as error:
        raise Refused(str(error)) from None
    if not isinstance(found, dict) or [key for key in found if key != "solved"] not in (KEYS, MEETING_KEYS) \
            or list(found)[-1] not in ("places", "solved") or "meets" in found and found.get("solved") == "turns" \
            or found.get("solved", "roots") not in tuple(SOLVED):
        raise Refused("not a request for points")
    variable, places = found["variable"], found["places"]
    if not isinstance(variable, str) or not coding.is_name(variable) or not isinstance(places, list) \
            or len(places) > MOST_PLACES:
        raise Refused("not a request for points")
    for place in places:
        if not isinstance(place, list) or len(place) != 2 or not all(map(sample.finite, place)) \
                or not place[0] < place[1]:
            raise Refused("not a place")
    if any(place[1] > following[0] for place, following in zip(places, places[1:])):
        raise Refused("places that are not in order")
    structure = coding.structure(found["points"])
    spelling = coding.encoded_structure(structure)
    other = coding.structure(found["meets"]) if "meets" in found else None
    if other is not None:
        spelling += ',"meets":' + coding.encoded_structure(other)
    if not data.startswith(PREFIX + spelling.encode("utf-8") + b',"variable":"'):
        raise Refused("not the one spelling")
    return structure, other, Name(variable), places, found.get("solved")


def _refused(text):
    raise Refused("not a number: " + text)


def _coordinate(value):
    """A coordinate's result: its forms and how it was checked."""
    approximate = value.has(sympy.Float)
    forms = [(value, approximate)]
    if not approximate and not value.is_Rational:
        # Its decimal, where one is shown: SymPy's own digits of
        # cosh 400.5 − sinh 400.5 are what rounding left.
        try:
            decimal = decimals.decimal(value, DIGITS)
        except sentences.Failed:
            decimal = None
        if decimal is not None:
            forms.append((decimal, decimal != 0))
    return '{"forms":[%s],"checked":"%s"}' % (",".join(
        '{"expression":%s,"approximate":%s}' % (
            coding.encoded_structure(write.write(form)), "true" if approximate else "false")
        for form, approximate in forms), "numerically" if approximate else "symbolically")


def _height(value):
    """A height's result, or null if it is not known or cannot be written."""
    try:
        return "null" if value is None else _coordinate(value)
    except sentences.Failed:
        return "null"


def reply(data, solve, meeting):
    """The encoded reply to the encoded request `data`, one that starts with
    PREFIX. `solve` gives the points of a search their exact forms, and
    `meeting` makes the search for where two curves meet (meets.py)."""
    try:
        structure, other, variable, places, kind = request(data)
        if kind is None:
            # A line waits for this one, and it has no limit of time.
            searches.refuse()
        written, same = [], None
        if other is not None:
            found, looked, same = meeting(structure, other, variable).found(places, solve if kind else None)
        elif kind is None:
            search = Search(structure, variable)
            found, looked = search.points(places)
        else:
            search = Search(structure, variable)
            found, looked = search.points(places, (SOLVED[kind],), bounds.INFINITY)
            solve(search, found)
        for point in found:
            across = sympy.Float(point.across, DIGITS) if point.reach else point.across
            written.append('{"kinds":[%s],"across":%s,"height":%s}' % (
                ",".join('"%s"' % kind for kind in point.kinds), _coordinate(across),
                _height(point.height)))
        answer = '{"version":%d,"looked":%d,%s"points":[%s]}' % (
            coding.VERSION, looked, "" if same is None else '"same":%s,' % json.dumps(same, separators=(",", ":")),
            ",".join(written))
        if len(answer) > coding.MAXIMUM_BYTES:
            raise sentences.Failed("too-large")
        state.keep()
        return answer.encode("utf-8")
    except Refused as refused:
        return coding.failure(refused.key)
    except Unbounded:
        return coding.failure("cannot-be-marked")
    except sentences.Failed as failed:
        state.keep()
        return coding.failure(failed.key)
    except Exception as error:  # noqa: BLE001 - every failure leaves as a key
        # SymPy raised partway, and may have left its state half done.
        state.restore()
        return coding.failure(sentences.key(error, None))
