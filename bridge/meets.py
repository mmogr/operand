"""Where two curves meet. A point both are on is where their difference is 0,
which points.py proves and solved.py may name, and its height is that of either
curve there. Two that touch and do not cross are marked only at a rational
number.

Two curves may also be the same all along a place, wherever both have a value,
as x and |x| are where x is not negative. No point is marked in such a place,
and it is said to be `same`:

- at once, if the two are written alike once each absolute value is what is
  under it, or its negative, as it is of all over the place, and
- when exact forms are asked for, if SymPy simplifies the difference of those
  to 0 and the two are the same to TOLERANCE at each of TRIED numbers across
  the place, at which both must have a value.

SymPy is right of that difference as it reads it, over the complex numbers.
The app reads it over the real ones, and has no value where a part is not real.
So the two agree wherever the app has a value, but for a power: SymPy's ∛(−8)
is not −2, and it takes (x^(2/3))^(3/2) for x, which it is not where x is
negative. A power is therefore given to SymPy only where what is under it is
shown by its bounds to be of one sign all over the place: not negative, or, for
an odd root, not positive, when it is written as one of its negative
(`_as_real`). Where neither is shown the two are not said to be the same.

One that is not said to be the same may still be. One of them may have no value
at numbers in the place that are not tried, and nothing says so.
"""

import sympy

from . import bounds, build, check, coding, points, solved, state

TRIED = 8
TOLERANCE = sympy.Rational(1, 10 ** 40)


class Meeting(points.Search):
    """The points two structures have in common, over their variable."""

    def __init__(self, first, second, variable):
        super().__init__(["add", first, ["mul", -1, second]], variable)
        # A level line first: its height is exact wherever they meet.
        self.curves = sorted([first, second], key=points.varies)
        self._levels = {}
        # The places passed as the same, by number, whether exact forms are
        # asked for, and what simplify made of each difference it was given.
        self._same, self._solves, self._simplified = [], False, {}

    def _of(self, order, low, high):
        return (point for point in super()._of(order, low, high) if point is not None)

    def _point(self, order, found, rises, span, zero=None):
        """A place at which the difference is 0. It may only touch 0, where
        it turns: one that turns and is not shown to be 0 is no point."""
        if order == 1 and (found[1] or not self._is_zero(0, found[0])):
            return None
        return points.Point(*found, ["intersection"], self._height(*found), order, span, self.structure)

    def _height_of(self, structure, across, reach):
        if points.varies(structure):
            return super()._height_of(structure, across, reach)
        if id(structure) not in self._levels:
            self._levels[id(structure)] = super()._height_of(structure, sympy.Integer(0), 0)
        return self._levels[id(structure)]

    def found(self, places, solve=None):
        """The points in the places, how many were looked in, and which of
        those, by number, the curves are the same all along. `solve` gives
        the points their exact forms, and takes as long as it takes."""
        self._same, self._solves = [], solve is not None
        found, looked = self.points(places, (0, 1), bounds.INFINITY if solve else points.MOST_WORK)
        if solve:
            solve(self, found)
        return found, looked, self._same

    def _is_passed(self, number, low, high):
        is_same = self._is_alike(low, high) or self._solves and self._is_shown_same(low, high)
        if is_same:
            self._same.append(number)
        return is_same

    def _is_alike(self, low, high):
        """Whether the curves are written alike over a place."""
        if self.curves[0] == self.curves[1]:
            return True
        if not any(map(_has_absolute, self.curves)):
            return False
        self._spend(quickly=2)
        try:
            first, second = (solved.signed(curve, self.variable, (low, high), bounds.DOUBLE) for curve in self.curves)
        except bounds.Undefined:
            return False
        return first == second

    def _is_shown_same(self, low, high):
        """Whether the difference is 0 at numbers across a place, and
        simplifies to 0 over it."""
        low, high = sympy.Float(low, points.WORKING), sympy.Float(high, points.WORKING)
        try:
            each = [bounds.Expression(curve, self.variable, bounds.Precise(points.WORKING)) for curve in self.curves]
            for number in range(TRIED):
                across = low + (high - low) * (2 * number + 1) / (2 * TRIED)
                ends = [end for curve in each for end in curve.at(across)[0]]
                if max(ends) - min(ends) > TOLERANCE * max(map(abs, ends)):
                    return False
            first, second = (self._as_real(solved.signed(curve, self.variable, (low, high)), (low, high))
                             for curve in self.curves)
            sign = 1 if low >= 0 else -1 if high <= 0 else 0
            return self._is_simplified_to_zero(["add", first, ["mul", -1, second]], sign)
        except bounds.Undefined:
            return False
        except Exception:  # noqa: BLE001 - one difference SymPy fails at leaves the others
            state.restore()
            return False

    def _is_simplified_to_zero(self, difference, sign):
        """Whether SymPy simplifies a difference to 0, for a variable of that
        sign, or of either for 0. It is asked once for each."""
        key = coding.encoded_structure(difference), sign
        if key not in self._simplified:
            # As it is if SymPy raises.
            self._simplified[key] = False
            value = build.build(difference, root=None)
            if sign:
                # √(x²) is x or −x once SymPy knows the sign of x.
                value = value.subs(build.build(self.variable), sign * sympy.Dummy(positive=True))
            self._simplified[key] = bool(check.simplified_to_zero(value))
        return self._simplified[key]

    def _as_real(self, structure, span):
        """The structure with each power written so that SymPy, which takes
        the principal one, has the app's value of it wherever the app has one
        in the span. Undefined where the sign of what is under it, which that
        turns on, is not shown."""
        if not isinstance(structure, list) or structure[0] in ("constant", "decimal"):
            return structure
        head, children = structure[0], [self._as_real(child, span) for child in structure[1:]]
        if head not in ("pow", "root", "sqrt"):
            return [head] + children
        power = bounds.power_of(head, structure[1:])
        if power is not None and (power[1] == 1 or power[1] % 2 == 0):
            # The app has no even root of a negative number.
            return [head] + children
        low, high = bounds.Expression(children[0], self.variable, bounds.Precise(points.WORKING)).close(*span)[0]
        if low >= 0:
            return [head] + children
        if power is None or high > 0:
            raise bounds.Undefined()
        size = ["pow", ["mul", -1, children[0]], ["div", *power]]
        return size if power[0] % 2 == 0 else ["mul", -1, size]


def _has_absolute(structure):
    return isinstance(structure, list) and (structure[0] == "abs" or any(map(_has_absolute, structure[1:])))
