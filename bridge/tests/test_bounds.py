"""The bounds points.py proves a point by: no value, slope or second
derivative inside a span ever outside its bounds, for expressions and spans
drawn at random from a fixed seed, against SymPy's own of 80 digits, and what
has no value or no bounds."""

import unittest

import sympy

from bridge import bounds, sample
from bridge.bounds import DOUBLE, Expression, Precise, Unbounded, Undefined
from bridge.coding import Name

from .test_sample import named

DIGITS = 80
X = sympy.Symbol("x", real=True)
# SymPy's function for each the bounds know but log, sqrt and abs.
KNOWN = {name: getattr(sympy, "log" if name == "ln" else name) for name in bounds.FUNCTIONS if name != "log"}
POWERS = [2, 3, 4, -1, -2, 0, ["div", 1, 3], ["div", 2, 3], ["div", -1, 3], ["div", 3, 2], ["div", -5, 2]]


class Chance:
    """Numbers drawn from a seed, the same each time."""

    def __init__(self, seed):
        self._state = seed

    def random(self):
        self._state = (self._state * 6364136223846793005 + 1442695040888963407) % 2 ** 64
        return (self._state >> 11) / 2 ** 53

    def uniform(self, low, high):
        return low + (high - low) * self.random()

    def randint(self, low, high):
        return low + int(self.random() * (high - low + 1))

    def choice(self, items):
        return items[self.randint(0, len(items) - 1)]


class NoValue(Exception):
    pass


def real(value):
    """A number of DIGITS digits, or NoValue."""
    value = sympy.N(value, DIGITS)
    if not (value.is_Float or value.is_Rational) or abs(value) > sympy.Float(10) ** 5000:
        raise NoValue
    return value


def value(part, x):
    """The value of a structure where its name is `x`, worked out by SymPy a
    part at a time, with no rule of bounds.py's or sample.py's."""
    if isinstance(part, Name):
        return x
    if isinstance(part, int):
        return sympy.Integer(part)
    head, children = part[0], part[1:]
    if head == "decimal":
        return sympy.Rational(children[0], 10 ** children[1])
    if head == "constant":
        return sympy.N({"pi": sympy.pi, "e": sympy.E}[children[0]], DIGITS)
    if head in ("pow", "root"):
        base, exponent = value(children[0], x), sympy.nsimplify(sympy.sympify(ratio(children[1])))
        exponent = exponent if head == "pow" else 1 / exponent
        if exponent == 0:
            return sympy.Integer(1)
        if not base and exponent < 0 or base < 0 and exponent.q % 2 == 0:
            raise NoValue
        size = abs(base) ** exponent if base else sympy.Integer(0)
        return real(-size if base < 0 and exponent.p % 2 else size)
    values = [value(child, x) for child in children]
    if head == "add":
        return sum(values)
    if head == "mul":
        return sympy.prod(values)
    if head == "div":
        if not values[1]:
            raise NoValue
        return real(values[0] / values[1])
    if head == "abs":
        return abs(values[0])
    if head == "sqrt":
        return real(sympy.sqrt(values[0]))
    if head == "degrees":
        return real(values[0] * sympy.pi / 180)
    if head in ("exp", "sinh", "cosh") and abs(values[0]) > 5000 or head in ("ln", "log") and values[0] <= 0:
        raise NoValue
    if head == "log":
        return real(sympy.log(values[0]) / sympy.log(10))
    return real(KNOWN[head](values[0]))


def ratio(part):
    return sympy.Rational(part[1], part[2]) if isinstance(part, list) else part


def drawn(chance, depth):
    """An expression of up to so many levels."""
    if depth == 0 or chance.random() < 0.15:
        return chance.choice(["x", "x", "x", chance.randint(-5, 5), ["decimal", chance.randint(1, 99), 1],
                              ["constant", "pi"], ["constant", "e"]])
    kind = chance.random()
    if kind < 0.45:
        return [chance.choice(["add", "mul", "div"]), drawn(chance, depth - 1), drawn(chance, depth - 1)]
    if kind < 0.6:
        return ["pow", drawn(chance, depth - 1), chance.choice(POWERS)]
    if kind < 0.65:
        return ["root", drawn(chance, depth - 1), chance.choice([2, 3, 4, 5])]
    return [chance.choice([*bounds.FUNCTIONS, "sqrt", "abs", "degrees"]), drawn(chance, depth - 1)]


def spans(chance):
    for _ in range(3):
        middle = chance.choice([0, chance.uniform(-4, 4), chance.uniform(-40, 40)])
        width = 10 ** chance.uniform(-9, 1)
        yield middle - width * chance.random(), middle + width * chance.random()


def three(part, x):
    """The value, then the slope and the second derivative, each with how far
    it may be out, from values close by: only the first where there is a
    corner, or no value on a side."""
    here = value(part, x)
    yield here, abs(here) * sympy.Float(10, DIGITS) ** -40
    step = sympy.Float(10, DIGITS) ** -20
    try:
        before, after = value(part, x - step), value(part, x + step)
    except NoValue:
        return
    slope, bend = (after - before) / (2 * step), (after - 2 * here + before) / step ** 2
    if abs((after - here) - (here - before)) < step * (abs(slope) + 1) * sympy.Float(10, DIGITS) ** -12:
        noise = abs(here) * sympy.Float(10, DIGITS) ** -30 + sympy.Float(10, DIGITS) ** -12
        yield slope, noise + abs(slope) * sympy.Float(10, DIGITS) ** -10
        # The change in the second derivative from one side to the other is
        # taken from its size a hundred steps away.
        try:
            wider = (value(part, x + 100 * step) - 2 * here + value(part, x - 100 * step)) / (100 * step) ** 2
        except NoValue:
            return
        if abs(wider - bend) < (abs(bend) + 1) * sympy.Float(10, DIGITS) ** -6:
            yield bend, noise * 1000 + abs(bend) * sympy.Float(10, DIGITS) ** -5


class BoundsTests(unittest.TestCase):
    def hold(self, arithmetic, seed, count, number):
        chance, held = Chance(seed), [0, 0, 0]
        for _ in range(count):
            part = named(drawn(chance, chance.randint(1, 4)))
            made = Expression(part, Name("x"), arithmetic)
            for low, high in spans(chance):
                try:
                    pairs = [made.over(number(low), number(high)), made.close(number(low), number(high))]
                except Undefined:
                    continue
                for x in (low, high, chance.uniform(low, high), 0.0):
                    if not low <= x <= high:
                        continue
                    try:
                        found = list(three(part, sympy.Float(x, DIGITS)))
                    except NoValue:
                        # Too large for `value`, or no value: bounds that say
                        # it has one must then be past what `value` works out.
                        self.assertTrue(any(size(pair) > 1e3 for pair in pairs) or steep(part), (part, low, high, x))
                        continue
                    for order, (exact, out) in enumerate(found):
                        held[order] += 1
                        for pair in pairs:
                            self.assertLessEqual(pair[order][0], exact + out, (order, part, low, high, x))
                            self.assertGreaterEqual(pair[order][1], exact - out, (order, part, low, high, x))
        return held

    def test_nothing_in_a_span_is_outside_its_bounds(self):
        held = self.hold(DOUBLE, 208, 700, float)
        self.assertGreater(min(held), 1_500, held)

    def test_nor_outside_the_bounds_of_many_digits(self):
        held = self.hold(Precise(50), 209, 60, lambda number: sympy.Float(number, 50))
        self.assertGreater(min(held), 100, held)

    def test_every_function_is_held_each_side_of_where_it_turns_or_ends(self):
        for name in bounds.FUNCTIONS:
            made = Expression(named([name, "x"]), Name("x"))
            held = 0
            for place in range(-60, 61):
                low, high = place / 16, place / 16 + 1 / 16
                try:
                    pair = made.over(low, high)
                except Undefined:
                    continue
                for x in (low, (low + high) / 2, high):
                    for order, (exact, out) in enumerate(three(named([name, "x"]), sympy.Float(x, DIGITS))):
                        self.assertTrue(pair[order][0] <= exact + out and pair[order][1] >= exact - out, (name, x))
                    held += 1
            self.assertGreater(held, 40, name)

    def test_a_span_with_a_number_of_no_value_has_no_bounds(self):
        for part, low, high in [
            (["div", 1, "x"], -1.0, 2.0), (["tan", "x"], 1.0, 2.0), (["tan", "x"], 1.0, 5.0), (["sqrt", "x"], -1.0, 1.0),
            (["ln", "x"], 0.0, 1.0), (["div", ["pow", "x", 2], "x"], -1.0, 1.0), (["acos", "x"], 0.5, 1.5),
            (["div", ["abs", "x"], "x"], -1.0, 1.0), (["pow", "x", "x"], -1.0, 1.0), (["sec", "x"], 1.0, 2.0),
            (["cot", "x"], -0.5, 0.5), (["atanh", "x"], 0.5, 1.0), (["acosh", "x"], 0.5, 2.0),
            (["pow", "x", ["div", -1, 3]], -1.0, 1.0), (["mul", 0, ["div", 1, "x"]], -1.0, 1.0),
            (["constant", "i"], 0.0, 1.0), (["add", "x", ["div", 1, 0]], 0.0, 1.0),
        ]:
            with self.assertRaises(Undefined, msg=part):
                Expression(named(part), Name("x")).over(low, high)

    def test_a_corner_or_a_vertical_tangent_has_a_value_with_bounds_and_a_slope_with_none_or_both(self):
        corner = Expression(named(["abs", "x"]), Name("x")).over(-1.0, 2.0)
        self.assertEqual(corner[1], (-1, 1))
        cusp = Expression(named(["pow", "x", ["div", 2, 3]]), Name("x")).over(-1.0, 2.0)
        self.assertEqual(cusp[1], (-bounds.INFINITY, bounds.INFINITY))
        self.assertEqual(cusp[0][0], 0)
        cube = Expression(named(["root", "x", 3]), Name("x")).over(-1.0, 1.0)
        self.assertGreater(cube[1][0], 0.3)

    def test_the_bounds_at_one_number_and_at_an_end_hold_a_corner_and_a_vertical_tangent(self):
        cube, zero = ["root", "x", 3], (0.0, 0.0)
        for part, least, greatest in (
            (["mul", cube, cube, cube], 1, 1), (["mul", cube, ["pow", "x", ["div", 2, 3]]], 1, 1),
            (["mul", ["pow", ["abs", "x"], ["div", 1, 3]], ["pow", ["abs", "x"], ["div", 2, 3]]], -1, 1),
            (["abs", "x"], -1, 1), (["abs", ["mul", -3, "x"]], -3, 3), (["sqrt", ["pow", "x", 2]], -1, 1),
            (["pow", "x", ["div", 2, 3]], -10 ** 9, 10 ** 9), (["mul", "x", ["abs", ["add", 5, "x"]]], 5, 5),
        ):
            for number, arithmetic in ((float, DOUBLE), (lambda place: sympy.Float(place, 50), Precise(50))):
                for low, high in (zero, (0.0, 1.0), (-1.0, 0.0), (-1.0, 1.0)):
                    slope = Expression(named(part), Name("x"), arithmetic).over(number(low), number(high))[1]
                    self.assertTrue(slope[0] <= least and slope[1] >= greatest, (part, low, high, slope))
        # What is 0 everywhere stays so beside one with no end.
        self.assertEqual(Expression(named(["mul", 0, cube]), Name("x")).at(0.0)[1], (0, 0))
        # Nor is a square, which has no corner, given one.
        bend = Expression(named(["abs", ["pow", "x", 2]]), Name("x")).over(-1.0, 1.0)[2]
        self.assertGreater(bend[0], 1.9)

    def test_a_number_too_large_or_too_small_for_the_arithmetic_is_still_in_its_bounds(self):
        """Each structure is 1 at every x, by way of numbers past the least
        and the greatest of an arithmetic."""
        far = ["mul", 300, ["exp", "x"]]
        tinies = (["decimal", 1, 400], ["div", 1, 10 ** 400], ["pow", ["decimal", 1, 80], 5], ["pow", 10, -400],
                  ["mul", ["decimal", 1, 200], ["decimal", 1, 200]])
        for exponent in (far, ["mul", 40, far], ["mul", 40, far, far]):
            large, small = ["exp", exponent], ["exp", ["mul", -1, exponent]]
            for part in (["mul", large, small], ["mul", small, large], ["div", 1, ["mul", large, small]],
                         ["add", 1, small, ["mul", -1, small]], ["add", 1, large, ["mul", -1, large]],
                         ["pow", ["mul", large, small], 3], ["root", ["mul", large, small], 3],
                         ["mul", ["pow", large, 900], ["pow", small, 900]], ["mul", large, large, small, small],
                         *(part for tiny in tinies for part in (
                             ["mul", tiny, 10 ** 400], ["mul", 10 ** 200, tiny, 10 ** 200], ["div", tiny, tiny],
                             ["pow", ["mul", tiny, 10 ** 400], 5], ["add", 1, tiny, ["mul", -1, tiny]],
                             ["root", ["mul", ["pow", tiny, 3], 10 ** 1200], 3]))):
                for number, arithmetic in ((float, DOUBLE), (lambda place: sympy.Float(place, 50), Precise(50))):
                    made = Expression(named(part), Name("x"), arithmetic)
                    for low, high in ((2, 2), (1, 3), (-1, 0.5)):
                        try:
                            value, slope, _ = made.over(number(low), number(high))
                        except Undefined:
                            continue
                        self.assertTrue(value[0] <= 1 <= value[1], (part, low, high, value))
                        self.assertTrue(slope[0] <= 0 <= slope[1], (part, low, high, slope))

    def test_the_ends_of_a_number_past_the_largest_and_the_least_are_on_its_two_sides(self):
        ten = sympy.Float(10, 50)
        for part, arithmetic, low, high in (
            (["exp", 100_100], Precise(50), ten ** 43_472, ten ** 43_474),
            (["exp", -100_100], Precise(50), ten ** -43_474, ten ** -43_472),
            (["mul", ["exp", 500], ["exp", 500]], DOUBLE, ten ** 434, ten ** 435),
            (["mul", -1, ["exp", 500], ["exp", 500]], DOUBLE, -ten ** 435, -ten ** 434),
            (["exp", -800], DOUBLE, ten ** -348, ten ** -347), (["exp", 800], DOUBLE, ten ** 347, ten ** 348),
        ):
            value = Expression(named(["add", part, ["mul", 0, "x"]]), Name("x"), arithmetic).at(1)[0]
            self.assertTrue(value[0] <= low and value[1] >= high, (part, value))

    def test_a_power_too_large_to_work_out_has_no_bounds(self):
        for exponent in (10 ** 400, 200_000):
            with self.assertRaises(Undefined):
                Expression(named(["pow", "x", exponent]), Name("x")).over(0.25, 0.5)

    def test_what_has_no_bounds_here(self):
        """Each in FUNCTIONS of sample.py has bounds, but gamma and erf."""
        self.assertEqual(set(sample.FUNCTIONS) - set(bounds.FUNCTIONS), {"gamma", "erf"})
        for part in (["gamma", "x"], ["erf", "x"], ["erfi", "x"], ["besselj", 0, "x"], ["factorial", "x"], ["f", "x"],
                     ["sum", "k", "k", 1, "x"], "y", ["add", "x", ["factorial", 171]]):
            with self.assertRaises(Unbounded, msg=part):
                Expression(named(part), Name("x"))


def size(pairs):
    return max(abs(end) for pair in pairs for end in pair)


def steep(part):
    """Whether a structure has a part whose value may be past what `value`
    works out."""
    return isinstance(part, list) and (part[0] in ("exp", "sinh", "cosh") or any(map(steep, part[1:])))


if __name__ == "__main__":
    unittest.main()
