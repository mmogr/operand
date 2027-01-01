"""Bounds on an expression, its slope and its second derivative, over a whole
span of its variable at once: what points.py proves a marked point by.

A bound is a pair, the least and the greatest a number may be. Every working
is widened outwards by more than its rounding, so what is worked out for a
span holds at every number in it. The three are carried together by the chain
rule. They are wider than the truth where the variable is in an expression
more than once, and close in on it as the span narrows.

A part that may have no value, or one that is not real, somewhere in the span
raises Undefined, so an expression with bounds over a span is continuous
there: every function here is, wherever it has a value. The slope at a corner
of |u| is anything between those on its two sides, and at a cusp or a vertical
tangent it has no bound, though the corner be at an end of the span or the
whole of it. A second derivative is bounded where there is one. A part whose u
is known to be of one sign can be bounded on that side alone (`sides`).

An expression is read as sample.py reads it, and as it is typed: x²/x has no
value at 0. The same rules work in two arithmetics, doubles (`Double`), which
are quick, and SymPy's decimals of many digits (`Precise`). A function whose
slope has no bound here raises Unbounded: gamma, erf, besselj, a factorial of
the variable, one the app does not know, and what cannot be sampled.

That a library's function is out by no more than `error` is not proved here:
test_bounds.py holds the bounds to SymPy's values of more digits.
"""

import sympy

from . import rows, sample
from .coding import Name

INFINITY = float("inf")
FUNCTIONS = tuple(name for name in sample.FUNCTIONS if name not in ("gamma", "erf"))
HEADS = tuple(sample.HEADS)
# The largest whole number whose factorial is taken.
MOST_FACTORIAL = 170
# The largest exponent of e, and the largest power, that are worked out.
MOST_EXPONENT = 100_000


class Undefined(Exception):
    """A part of the expression may have no value somewhere in the span, or
    has none `everywhere` in it."""

    def __init__(self, everywhere=False):
        super().__init__()
        self.everywhere = everywhere


class Unbounded(Exception):
    """An expression with a part that has no bounds here."""


class Double:
    """Doubles, whose functions are those a curve is sampled with."""
    unbounded = INFINITY
    # Twice what one rounding is out by, and eight times what a function is
    # taken to be.
    rounding = 2.0 ** -52
    error = 2.0 ** -49
    least = 5e-324
    largest = 1.7976931348623157e308
    pi = sample.CONSTANTS["pi"]
    e = sample.CONSTANTS["e"]

    def number(self, over, under):
        try:
            return over / under
        except OverflowError:
            return INFINITY if (over > 0) == (under > 0) else -INFINITY

    def function(self, name, value):
        return sample.FUNCTIONS[name](value)

    def power(self, base, over, under):
        """`base`, above 0, to the power over/under, above 0."""
        if over > MOST_EXPONENT * under:
            raise Undefined
        try:
            return base ** (over / under)
        except OverflowError:
            return INFINITY

    def slack(self, size, under):
        """How far `size`, a power of an exponent rounded if `under` is not
        1, may be out."""
        return self.error if under == 1 or not 0 < size < INFINITY \
            else self.error * (1 + abs(sample.FUNCTIONS["ln"](size)))

    def outward(self, low, high, error):
        """The pair, each end moved out by `error` its size and by the least
        double. An end that is 0 is exact, and a number too large for a double
        is no less than the largest."""
        if low == INFINITY:
            low = self.largest
        if high == -INFINITY:
            high = -self.largest
        return low and low - abs(low) * error - self.least, high and high + abs(high) * error + self.least


class Precise:
    """SymPy's decimals of so many digits, of which 0.0 is not equal to 0, so
    the rules ask whether a number is true and not whether it is 0. They have
    no greatest: `largest` is less than e to the power MOST_EXPONENT, past
    which none is worked out, and `least` more than e to its negative."""

    def __init__(self, digits):
        self.digits = digits
        self.rounding = self.error = sympy.Float(10, digits) ** (4 - digits)
        self.unbounded = _INFINITY
        self.largest = sympy.Float(10, digits) ** 40_000
        self.least = 1 / self.largest
        self.pi, self.e = sympy.N(sympy.pi, digits), sympy.N(sympy.E, digits)
        self._ten = sympy.N(sympy.log(10), digits)
        self._more, self._less = 1 + self.rounding, 1 - self.rounding

    def outward(self, low, high, _error):
        # Each of the three is one object. An infinity less an infinity is no
        # number, and has no bound.
        if low is _INFINITY or low is _NOTHING:
            low = self.largest if low is _INFINITY else _LEAST_INFINITY
        if high is _LEAST_INFINITY or high is _NOTHING:
            high = -self.largest if high is _LEAST_INFINITY else _INFINITY
        return low * (self._less if low > 0 else self._more), high * (self._more if high > 0 else self._less)

    def number(self, over, under):
        return sympy.Float(over, self.digits) / under

    def function(self, name, value):
        value = sympy.Float(value, self.digits)
        if name in ("exp", "sinh", "cosh") and abs(value) > MOST_EXPONENT:
            # One larger would take more memory than there is.
            if value < 0 and name == "exp":
                return sympy.Float(0, self.digits)
            raise OverflowError
        # Not worked out as it is made, which takes some three times as long.
        found = _PRECISE["ln" if name == "log" else name](value, evaluate=False).evalf(self.digits)
        if not (found.is_Float or found.is_Rational):
            raise ValueError("no value")
        return sympy.Float(found, self.digits) / (self._ten if name == "log" else 1)

    def power(self, base, over, under):
        if over > MOST_EXPONENT * under:
            raise Undefined
        return sympy.Float(sympy.Float(base, self.digits) ** sympy.Rational(over, under), self.digits)

    def slack(self, _size, _under):
        return self.error


_INFINITY, _LEAST_INFINITY, _NOTHING = sympy.S.Infinity, sympy.S.NegativeInfinity, sympy.S.NaN
_PRECISE = {
    "sin": sympy.sin, "cos": sympy.cos, "tan": sympy.tan, "asin": sympy.asin, "acos": sympy.acos, "atan": sympy.atan,
    "sinh": sympy.sinh, "cosh": sympy.cosh, "tanh": sympy.tanh, "asinh": sympy.asinh, "acosh": sympy.acosh,
    "atanh": sympy.atanh, "exp": sympy.exp, "ln": sympy.log,
}
# The two numbers each function with a value on one stretch alone has it between, and whether it has one at
# them (rows.py).
BETWEEN = {name: (*(int(end) if end.is_finite else INFINITY for end in record.cut[1:]), record.ends)
           for name, record in ((name, rows.RECORDS[kind]) for name, kind in _PRECISE.items())
           if record.cut is not None and record.cut[0] == 0}
BETWEEN["log"] = BETWEEN["ln"]
DOUBLE = Double()
# The bounds of a part that is 0, or 1, whatever the variable is, told by
# being these two objects: a bound that comes to (0, 0) in a span may be of a
# part that is 0 there alone.
ZERO, ONE = (0, 0), (1, 1)


def _less(bound):
    """The bound of −u."""
    return bound if bound is ZERO else (-bound[1], -bound[0])


class Rules:
    """The rules of bounds, in one arithmetic: first of one number, then of a
    value, a slope and a second derivative together, three pairs."""

    def __init__(self, arithmetic):
        self.arithmetic = arithmetic
        self.anything = (-arithmetic.unbounded, arithmetic.unbounded)

    def wide(self, low, high, error=None):
        """The pair, each end moved out past the rounding it was worked out
        with."""
        return self.arithmetic.outward(low, high, self.arithmetic.rounding if error is None else error)

    def add(self, first, second):
        if first is ZERO or second is ZERO:
            return second if first is ZERO else first
        low, high = first[0] + second[0], first[1] + second[1]
        # An infinity less an infinity is not a number, and has no bound.
        return self.wide(low if low == low else -INFINITY, high if high == high else INFINITY)

    def mul(self, first, second):
        # The two are told by what they are, as comparing decimals is slow.
        if first is ZERO or second is ZERO:
            return ZERO
        if first is ONE or second is ONE:
            return second if first is ONE else first
        if first[0] > 0 and second[0] > 0:
            low, high = first[0] * second[0], first[1] * second[1]
            return self.wide(low or -self.arithmetic.least, high or self.arithmetic.least)
        if first[1] < 0:
            return _less(self.mul(_less(first), second))
        if second[1] < 0:
            return _less(self.mul(first, _less(second)))
        if self._is_lost(first, second) or self._is_lost(second, first):
            return self.anything
        ends = []
        for one in first:
            for other in second:
                end = one * other if one and other else 0
                # A product too small to be told from 0 is not 0.
                ends += [end] if end or not one or not other else [-self.arithmetic.least, self.arithmetic.least]
        return self.wide(min(ends), max(ends))

    def _is_lost(self, bound, other):
        """Whether the first is 0 and the second has no end, as a slope at a
        vertical tangent has: what the product comes to is not known."""
        return not bound[0] and not bound[1] and (self._is_endless(other[0]) or self._is_endless(other[1]))

    def ratio(self, over, under=1):
        if not over:
            return ZERO
        if over == under:
            return ONE
        found = self.arithmetic.number(over, under)
        if not found:
            # Too small to be told from 0.
            return (0, self.arithmetic.least) if (over > 0) == (under > 0) else (-self.arithmetic.least, 0)
        return (found, found) if under == 1 and abs(over) < 2 ** 53 else self.wide(found, found)

    def scaled(self, bound, over, under=1):
        """The bound times a whole number over another."""
        return self.mul(bound, self.ratio(over, under))

    def size(self, bound):
        """The bound of |u|."""
        low, high = bound
        if low >= 0:
            return bound
        return _less(bound) if high <= 0 else (0, max(-low, high))

    def rising(self, name, bound):
        """The bound of a function that never falls."""
        return self.wide(self._end(name, bound[0], False), self._end(name, bound[1], True), self.arithmetic.error)

    def _end(self, name, value, is_high):
        largest, unbounded = self.arithmetic.largest, self.arithmetic.unbounded
        try:
            found = self.arithmetic.function(name, value)
        except OverflowError:
            found = unbounded if value > 0 else -unbounded
        except ValueError:
            raise Undefined from None
        if self._is_endless(found):
            if value > 0:
                return unbounded if is_high else largest
            return -largest if is_high else -unbounded
        if not found and value:
            # As e^(-1000) is, too small to be told from 0.
            return self.arithmetic.least if is_high else -self.arithmetic.least
        return found

    @staticmethod
    def _is_endless(value):
        """Whether it is an infinity of either arithmetic, each of which is
        told by what it is in many digits, where to compare is slow."""
        return value is _INFINITY or value is _LEAST_INFINITY or type(value) is float and abs(value) == INFINITY

    def power(self, bound, over, under=1, is_slope=False, side=0):
        """The bound of u to the power over/under, in lowest terms, real for
        an odd `under`. Where it grows without end in the span it is
        Undefined, but for one that `is_slope`, which has no bound: u is then
        of either sign, or of that of `side` alone."""
        low, high = bound
        if over == 0:
            return ONE
        if under % 2 == 0 and low < 0:
            raise Undefined(high < 0)
        size = self.size(bound)
        if over < 0 and not size[0]:
            if not is_slope:
                raise Undefined(high == low)
            least = self._inverse(self._power(size[1], -over, under)[1], False)
            if over % 2 == 0 or under % 2 == 0 or side > 0:
                return least, self.arithmetic.unbounded
            return (-self.arithmetic.unbounded, -least) if side < 0 else self.anything
        if over > 0 and over % 2 == 1 and low < 0 < high:
            return -self._power(-low, over, under)[1], self._power(high, over, under)[1]
        least, most = self._power(size[0], abs(over), under)[0], self._power(size[1], abs(over), under)[1]
        if over < 0:
            least, most = self._inverse(most, False), self._inverse(least, True)
        return (least, most) if over % 2 == 0 or low >= 0 else (-most, -least)

    def _power(self, base, over, under):
        """The least and the greatest that `base`, at least 0, to a power
        above 0 may be."""
        if not base or over == under:
            return base, base
        if self._is_endless(base):
            return self.arithmetic.largest, self.arithmetic.unbounded
        found = self.arithmetic.power(base, over, under)
        if self._is_endless(found):
            return self.arithmetic.largest, self.arithmetic.unbounded
        slack = self.arithmetic.slack(found, under)
        return max(found * (1 - slack) - self.arithmetic.least, 0), found * (1 + slack) + self.arithmetic.least

    def _inverse(self, value, is_high):
        """1 over `value`, at least 0, no more than it or no less."""
        if not value:
            return self.arithmetic.unbounded if is_high else self.arithmetic.largest
        if self._is_endless(value):
            return self.arithmetic.least if is_high else 0
        found = 1 / value
        return found * (1 + self.arithmetic.error) if is_high else \
            min(found * (1 - self.arithmetic.error), self.arithmetic.largest)

    def wave(self, bound, name):
        """The bound of sin u or cos u."""
        # Past this a double says too little of where in its turn it is.
        if not -1e9 < bound[0] <= bound[1] < 1e9:
            return -1, 1
        ends = [self.arithmetic.function(name, end) for end in dict.fromkeys(bound)]
        least, most = self.wide(min(ends), max(ends), self.arithmetic.error)
        top = 0 if name == "cos" else self.arithmetic.pi / 2
        return (-1 if self._holds(bound, top + self.arithmetic.pi) else max(least, -1),
                1 if self._holds(bound, top) else min(most, 1))

    def _holds(self, bound, offset):
        """Whether the span may hold the offset and a whole number of turns."""
        turn = 2 * self.arithmetic.pi
        slack = (abs(bound[0]) + abs(bound[1]) + 10) * self.arithmetic.error
        first = offset - turn * ((offset - bound[0] + slack) // turn)
        return first <= bound[1] + slack

    # A value, a slope and a second derivative.

    def total(self, parts):
        found = parts[0]
        for part in parts[1:]:
            found = tuple(self.add(one, other) for one, other in zip(found, part))
        return found

    def product(self, parts):
        found = parts[0]
        for part in parts[1:]:
            (u, u1, u2), (v, v1, v2) = found, part
            found = (self.mul(u, v), self.add(self.mul(u1, v), self.mul(u, v1)),
                     self.add(self.add(self.mul(u2, v), self.mul(u, v2)), self.scaled(self.mul(u1, v1), 2)))
        return found

    def chain(self, inner, value, slope, bend):
        """The bounds of g(u), from those of u and those of g, g′ and g″."""
        _, u1, u2 = inner
        size = self.size(u1)
        return value, self.mul(slope, u1), self.add(self.mul(bend, self.mul(size, size)), self.mul(slope, u2))

    def to_power(self, inner, over, under=1, side=0):
        if over == under:
            return inner
        bound, second = inner[0], over * (over - under)
        value = self.power(bound, over, under)
        slope = self.scaled(self.power(bound, *_lowest(over - under, under), True, side), over, under)
        bend = self.scaled(
            self.power(bound, *_lowest(over - 2 * under, under), True, side), second, under * under)
        value, turned, bend = self.chain(inner, value, slope, bend)
        if under % 2 == 0 and over < under and not bound[0] and inner[1][0] <= 0 <= inner[1][1]:
            # As √(x²) has at 0, whose slope is of either sign.
            turned = self.anything
        return value, turned, bend

    def absolute(self, inner, side=0):
        (low, high), slope, bend = inner
        if low > 0 or side > 0:
            return inner
        if high < 0 or side < 0:
            return tuple(map(_less, inner))
        value, turned, _ = self.chain(inner, self.size(inner[0]), (-1, 1), self.anything)
        if low < 0 < high or slope[0] > 0 or slope[1] < 0:
            return value, turned, self.anything
        # Of one sign all over the span, and it may be 0 and level, as |x²| is.
        return value, turned, bend if low == 0 else _less(bend)

    def of(self, name, inner):
        """The bounds of the function `name` of what has the bounds `inner`."""
        bound = inner[0]
        if name in BETWEEN:
            low, high, has_ends = BETWEEN[name]
            def is_off(least, most):
                return least < most or not has_ends and least <= most
            if is_off(bound[0], low) or high < INFINITY and is_off(high, bound[1]):
                raise Undefined(is_off(bound[1], low) or high < INFINITY and is_off(high, bound[0]))
        if name == "sin":
            value, slope = self.wave(bound, "sin"), self.wave(bound, "cos")
            return self.chain(inner, value, slope, _less(value))
        if name == "cos":
            value, slope = self.wave(bound, "cos"), _less(self.wave(bound, "sin"))
            return self.chain(inner, value, slope, _less(value))
        if name in ("sec", "csc"):
            return self.to_power(self.of("cos" if name == "sec" else "sin", inner), -1)
        if name == "cot":
            return self.product([self.of("cos", inner), self.to_power(self.of("sin", inner), -1)])
        if name == "tan":
            under = self.wave(bound, "cos")
            if under[0] <= 0 <= under[1] or bound[1] - bound[0] >= 3:
                raise Undefined
            value = self.rising("tan", bound)
            slope = self.add(ONE, self.power(value, 2))
            return self.chain(inner, value, slope, self.scaled(self.mul(value, slope), 2))
        if name == "exp":
            value = self._positive(self.rising("exp", bound))
            return self.chain(inner, value, value, value)
        if name in ("sinh", "cosh"):
            cosh, sinh = self.rising("cosh", self.size(bound)), self.rising("sinh", bound)
            cosh = (max(cosh[0], 1), cosh[1])
            return self.chain(inner, *((sinh, cosh, sinh) if name == "sinh" else (cosh, sinh, cosh)))
        if name in ("ln", "log"):
            return self._logarithm(name, inner)
        return self._undoing(name, inner)

    @staticmethod
    def _positive(bound):
        return max(bound[0], 0), bound[1]

    def _logarithm(self, name, inner):
        bound = inner[0]
        slope, bend = self.power(bound, -1), _less(self.power(bound, -2))
        if name == "log":
            scale = self.power(self.rising("ln", (10, 10)), -1)
            slope, bend = self.mul(slope, scale), self.mul(bend, scale)
        return self.chain(inner, self.rising(name, bound), slope, bend)

    def _undoing(self, name, inner):
        """tanh and the inverse functions, whose slopes are powers of one
        square and 1, added or taken away."""
        bound = inner[0]
        square = self.power(bound, 2)
        if name in ("asin", "acos", "atanh"):
            under = self._positive(self.add(ONE, _less(square)))
        elif name == "acosh":
            under = self._positive(self.add(square, (-1, -1)))
        else:
            under = self.add(ONE, square)
        if name == "acos":
            value = self.wide(self.arithmetic.function("acos", bound[1]), self.arithmetic.function("acos", bound[0]),
                              self.arithmetic.error)
        else:
            value = self.rising(name, bound)
        if name == "tanh":
            slope = self._positive(self.add(ONE, _less(self.power(value, 2))))
            return self.chain(inner, value, slope, self.scaled(self.mul(value, slope), -2))
        if name in ("atan", "atanh"):
            slope = self.power(under, -1, 1, True, 1)
            bend = self.mul(self.scaled(bound, 2 if name == "atanh" else -2), self.power(under, -2, 1, True, 1))
            return self.chain(inner, value, slope, bend)
        slope, cube = self.power(under, -1, 2, True), self.power(under, -3, 2, True)
        bend = self.mul(bound if name == "asin" else _less(bound), cube)
        if name == "acos":
            slope = _less(slope)
        return self.chain(inner, value, slope, bend)


def _lowest(over, under):
    """Two whole numbers, the second above 0, with no factor in common."""
    found = sympy.Rational(over, under)
    return int(found.p), int(found.q)


class Expression:
    """The bounds of a structure over a span of its variable. `sides` gives
    parts, each one of `edges` by the id of its list, the sign, 1 or -1, that
    what is under it has all over the span but at an end."""

    def __init__(self, structure, variable, arithmetic=DOUBLE, sides=None):
        self.rules = Rules(arithmetic)
        self._arithmetic, self._variable, self._sides = arithmetic, variable, sides or {}
        # The parts that may have a corner or a cusp, each its list and the
        # bounds of what is under it.
        self.bends = []
        # The parts that may not be smooth where something is 0, though all
        # in them is smooth: each its list, what is 0 there, and the sign that
        # must have for it to have a value, or 0. A part comes after those in
        # it. Where none of these is 0, and there is a value, the whole is
        # analytic.
        self.edges = []
        self._made = self._make(structure)[0]

    def over(self, low, high):
        """The bounds of the value, the slope and the second derivative from
        `low` to `high`, or Undefined."""
        found = self._made(((low, high), ONE, ZERO))
        if any(low != low or high != high for low, high in found):
            raise Undefined
        return found

    def at(self, number):
        """The same at one number."""
        return self.over(number, number)

    def close(self, low, high):
        """As `over`, narrower: from the value and the slope at the middle
        and how much each may change from there."""
        value, slope, bend = self.over(low, high)
        middle = low + (high - low) / 2
        if not low < middle < high:
            return value, slope, bend
        there, rules = self.at(middle), self.rules
        reach = rules.wide(low - middle, high - middle)
        return (_both(value, rules.add(there[0], rules.mul(slope, reach))),
                _both(slope, rules.add(there[1], rules.mul(bend, reach))), bend)

    def bent(self, low, high):
        """The parts with a corner or a cusp that may be in the span, each
        its list and what gives the bounds of what is under it."""
        found = []
        for part, under in self.bends:
            least, most = under(((low, high), ONE, ZERO))[0]
            if least <= 0 <= most:
                found.append((part, under))
        return found

    def _make(self, structure):
        """The function from the variable's bounds to a structure's, and
        whether it depends on them. One that does not is worked out once."""
        made, varies = self._node(structure)
        if varies:
            return made, True
        try:
            found = made(None)
        except Undefined:
            # A part that never changes, and has no value or none known.
            return _nowhere, False
        return lambda _: found, False

    def _node(self, structure):
        if isinstance(structure, Name):
            if structure != self._variable:
                raise Unbounded("a name with no value")
            return (lambda x: x), True
        rules = self.rules
        if isinstance(structure, int):
            return self._number(rules.ratio(structure))
        head, children = structure[0], structure[1:]
        if head == "decimal":
            return self._number(rules.ratio(children[0], 10 ** children[1]))
        if head == "constant":
            if children[0] == "i":
                return _nowhere, False
            if children[0] not in sample.CONSTANTS:
                raise Unbounded("a constant that is not a number")
            value = self._arithmetic.pi if children[0] == "pi" else self._arithmetic.e
            return self._number(rules.wide(value, value))
        if head == "factorial":
            whole = sample.exact(children[0], {})
            if whole is None or whole[1] != 1 or not 0 <= whole[0] <= MOST_FACTORIAL:
                raise Unbounded("a factorial of what is not a whole number")
            return self._number(rules.ratio(int(sympy.factorial(whole[0]))))
        if head not in HEADS and (head not in FUNCTIONS or len(children) != 1):
            raise Unbounded("a head with no bounds")
        made, count = [self._make(child) for child in children], len(self.edges)
        joined, varies = self._joined(structure, [part for part, _ in made]), any(varies for _, varies in made)
        if not varies:
            # It is at no edge, as |0| is not, being the same all along.
            del self.edges[count:]
        return joined, varies

    def _number(self, bound):
        return (lambda _: (bound, ZERO, ZERO)), False

    def _joined(self, structure, parts):
        rules, first, head, children = self.rules, parts[0], structure[0], structure[1:]
        if head == "add":
            return lambda x: rules.total([part(x) for part in parts])
        if head == "mul":
            return lambda x: rules.product([part(x) for part in parts])
        if head == "div":
            return lambda x: rules.product([first(x), rules.to_power(parts[1](x), -1)])
        if head == "abs":
            return self._bent(structure, first, rules.absolute)
        if head == "degrees":
            turn = rules.mul(rules.wide(self._arithmetic.pi, self._arithmetic.pi), rules.ratio(1, 180))
            return lambda x: rules.product([first(x), (turn, ZERO, ZERO)])
        if head in BETWEEN and BETWEEN[head][2]:
            # At each end the slope has none, and 1 less the square of what is under it is 0.
            *ends, _ = BETWEEN[head]
            square = ["add", 1, ["mul", -1, ["pow", children[0], 2]]]
            return self._edged(structure, square, first, lambda inner: rules.of(head, inner), 1 if ends[1] < INFINITY else -1, ends)
        if head in FUNCTIONS:
            return lambda x: rules.of(head, first(x))
        exponent = power_of(head, children)
        if exponent is not None and exponent[1] > 1 and exponent[1] % 2:
            return self._bent(structure, first, lambda inner, side: rules.to_power(inner, *exponent, side))
        if exponent is not None and exponent[1] > 1:
            return self._edged(structure, children[0], first, lambda inner: rules.to_power(inner, *exponent),
                               1, (0, INFINITY))
        if exponent is not None:
            return lambda x: rules.to_power(first(x), *exponent)
        if head == "pow" and children[0] == ["constant", "e"]:
            return lambda x: rules.of("exp", parts[1](x))

        # Of an exponent that is not a known fraction: the power of e it is.
        def raised(x):
            power = parts[1](x) if head == "pow" else rules.to_power(parts[1](x), -1)
            return rules.of("exp", rules.product([power, rules.of("ln", first(x))]))
        return raised

    def _bent(self, structure, under, made):
        """The function of a part with a corner or a cusp where what is under
        it is 0, taken on one side of there if `sides` has it."""
        self.bends.append((structure, under))
        self.edges.append((structure, structure[1], 0))
        side = self._sides.get(id(structure))
        if side is None:
            return lambda x: made(under(x), 0)

        def sided(x):
            (low, high), slope, bend = under(x)
            bound = (max(low, 0), max(high, 0)) if side > 0 else (min(low, 0), min(high, 0))
            return made((bound, slope, bend), side)
        return sided

    def _edged(self, structure, zero, under, made, needs, ends):
        """The function of a part that has a value only where `zero` has the
        sign it `needs`, or is 0. If `sides` has it, what is under it is
        between the `ends`, though its bounds be a little past them."""
        self.edges.append((structure, zero, needs))
        if id(structure) not in self._sides:
            return lambda x: made(under(x))

        def within(x):
            bound, slope, bend = under(x)
            return made((tuple(min(max(end, ends[0]), ends[1]) for end in bound), slope, bend))
        return within


def power_of(head, children):
    """The numerator and the denominator of the power a power or a root is,
    or None when it is not a known fraction."""
    if head == "sqrt":
        return 1, 2
    return sample.exact(children[1] if head == "pow" else ["div", 1, children[1]], {})


def _nowhere(_):
    raise Undefined(everywhere=True)


def _both(first, second):
    """What two bounds of one number both allow."""
    low, high = max(first[0], second[0]), min(first[1], second[1])
    return (low, high) if low <= high else first
