"""Looks for a real root of an equation that SymPy's real solver did not
list, as the solver can leave one out, or say there is none, and not say so.

The two sides are worked out as floating point at the points of a grid: every
sixteenth from -20 to 20, then points ever further apart to a million, and
ever closer to 0 to a millionth, and points that close in on each at which
there is no value. A root is where they are equal at a point;
where their difference changes sign between two points and halving the gap
takes it to 0, and not to a pole or a jump; or where its size dips between
two points, and following the dip takes it to 0. This finds no root closer to
another than the grid is fine, nor one past a million, so it does not show
that a list is whole: it can only show that one is not.

A list may hold families of roots as well, each an offset plus a step times
any whole number (families.py), and a root found is new only when it is no
member of one. For those the points may be given: `across`, even points
across one turn of an equation that repeats, which is then scanned whole,
and `grid` with its points brought closer by a scale, for one whose roots
lie closer than the grid's sixteenths.
"""

import sympy

from . import build, sample

STEPS = 70
# How many times the gap to a point with no value is halved.
CLOSER = 40
# How small a difference becomes, against what it was at the points beside
# it, to be taken as 0, and against the two sides, for them to be equal.
FALL = 1e-9
EQUAL = 1e-14
# How near a root found is to one listed, against its size, to be that one.
NEAR = 1e-5
INFINITY = float("inf")
E = 2.718281828459045
# What a curve's functions of a double are, for those of SymPy: SymPy's own takes some 40 times as long at each point.
OF_A_DOUBLE = {kind: sample.FUNCTIONS[name] for name, kind in build.FUNCTIONS.items()
               if isinstance(kind, type) and name in sample.FUNCTIONS}
# Where, between two points, what may be flat is looked at: at no simple fraction, where a wave may be the same.
ASIDE = (0.2360679774997897, 0.6180339887498949)


def grid(scale=1.0):
    """The points of the grid, each divided by `scale`."""
    outer = [20 * 10 ** (step / 8) for step in range(1, 39)]
    inner = [10 ** (-step / 8) / 16 for step in range(1, 39)]
    right = sorted(point / scale for point in [step / 16 for step in range(1, 321)] + outer + inner)
    return [-point for point in reversed(right)] + [0.0] + right


def across(turn, count):
    """`count` even steps across one turn of an equation that repeats every
    `turn`, from a point that is no simple fraction of it, with a step past
    each end."""
    start = -turn * 0.3819660112501051
    return [start + turn * step / count for step in range(-1, count + 2)]


def missed(equation, variable, listed, families=(), points=None):
    """Whether `equation`, each part of which reals.py holds to be real, has
    a real root at `points`, or on the grid, that is neither among the
    numbers `listed` nor a member of one of `families`, each an offset and a
    step."""
    listed = [float(sympy.N(root)) for root in listed]
    families = [(float(sympy.N(offset)), float(sympy.N(step))) for offset, step in families]
    sides = [_worked(side, variable) for side in (equation.lhs, equation.rhs)]

    def new(point):
        if any(abs(point - root) <= NEAR * (1 + abs(root)) for root in listed):
            return False
        return all(abs(point - offset - step * round((point - offset) / step)) > NEAR * (1 + abs(point))
                   for offset, step in families)

    def difference(point):
        try:
            left, right = (side(point) for side in sides)
        except (ArithmeticError, ValueError, TypeError):
            # No value there, or one past what a float holds.
            return None
        found = left - right
        if not abs(found) < INFINITY:
            return None
        return 0.0 if abs(found) <= EQUAL * max(abs(left), abs(right)) else found

    before = None
    last = None
    for point, found in _valued(difference, grid() if points is None else points):
        if found is None:
            before = last = None
            continue
        if found == 0:
            if new(point):
                return True
        elif last and last[1]:
            if (last[1] < 0) != (found < 0):
                root = _crossing(difference, last, (point, found))
                if root is not None and new(root):
                    return True
            elif before and before[1] and abs(before[1]) >= abs(last[1]) <= abs(found):
                root = _dip(difference, before, last, (point, found))
                if root is not None and new(root):
                    return True
        before, last = last, (point, found)
    return False


def _valued(difference, grid):
    """Each point of `grid` with the difference at it, and beside one with
    no value, which may be a pole, points that close in on it from each side:
    1/|x + 1| = 50 has its roots within a fiftieth of -1."""
    known = [(point, difference(point)) for point in grid]
    for index, (point, found) in enumerate(known):
        if found is None and index:
            gap = point - grid[index - 1]
            yield from ((near, difference(near)) for near in (point - gap / 2**step for step in range(1, CLOSER)))
        yield point, found
        if found is None and index + 1 < len(grid):
            gap = grid[index + 1] - point
            yield from ((near, difference(near)) for near in (point + gap / 2**step for step in range(CLOSER - 1, 0, -1)))


def _crossing(difference, low, high):
    """Where the difference is 0 between two points at which its sign
    differs, or None where it has a pole or jumps."""
    (left, at_left), (right, at_right) = low, high
    least = min(abs(at_left), abs(at_right))
    for _ in range(STEPS):
        middle = (left + right) / 2
        found = difference(middle)
        if found is None:
            return None
        if found == 0:
            return middle
        if (found < 0) == (at_left < 0):
            left, at_left = middle, found
        else:
            right, at_right = middle, found
    return middle if min(abs(at_left), abs(at_right)) <= FALL * least else None


def _dip(difference, low, bottom, high):
    """Where the difference is 0 at the foot of a dip in its size, or None."""
    left, right = low[0], high[0]
    if low[1] == bottom[1] == high[1] and all(difference(left + (right - left) * part) == bottom[1] for part in ASIDE):
        # As tanh x is 1 to a float past 20: it dips nowhere.
        return None
    for _ in range(STEPS):
        third = (right - left) / 3
        first, second = difference(left + third), difference(right - third)
        if first is None or second is None:
            return None
        if abs(first) < abs(second):
            right -= third
        else:
            left += third
    foot = difference((left + right) / 2)
    return (left + right) / 2 if foot is not None and abs(foot) <= FALL * min(abs(low[1]), abs(high[1])) else None


def _worked(part, variable):
    """A function that gives the value of `part` at a point, or an error where
    it has none. A part with no variable in it is worked out once, here."""
    if part == variable:
        return lambda point: point
    if not part.has(variable):
        constant = float(sympy.N(part))
        return lambda _: constant
    # SymPy takes a power of e as an exp too, whose first part is then e.
    if isinstance(part, sympy.exp):
        exponent = _worked(part.exp, variable)
        return lambda point: _power(E, exponent(point))
    items = [_worked(item, variable) for item in part.args]
    if isinstance(part, sympy.Add):
        return lambda point: sum(item(point) for item in items)
    if isinstance(part, sympy.Mul):
        def product(point):
            found = 1.0
            for item in items:
                found *= item(point)
            return found
        return product
    if isinstance(part, sympy.Pow):
        return lambda point: _power(items[0](point), items[1](point))
    if isinstance(part, sympy.Abs):
        return lambda point: abs(items[0](point))
    if len(items) == 1 and type(part) in OF_A_DOUBLE:
        return lambda point: OF_A_DOUBLE[type(part)](items[0](point))
    # Of every argument, as the logarithm to 10 has its base as its second.
    return lambda point: float(part.func(*(sympy.Float(item(point)) for item in items)))


def _power(base, exponent):
    found = base ** exponent
    if isinstance(found, complex) or found == 0 and base != 0:
        raise ValueError("not real, or too small for a float")
    return found
