"""Solve of an equation with its variable under a square root and another name in it:
that each reply lists every root, and says so where one is none at some values of the
names."""

import unittest

import sympy

from bridge import check, radicals, stands
from bridge.tests import patch
from bridge.tests.test_parameters import LN2, PI, REMARK, UNIT, add, asked, less, listed, over, power, times, typed
from bridge.tests.test_polynomials import built

NEGATIVE = ["not-where-a-root-is-negative"]
EITHER = REMARK + NEGATIVE
# What each name is, together with every other.
VALUES = [sympy.Integer(0), sympy.Integer(1), sympy.Integer(-1), sympy.Integer(2), sympy.Integer(-2),
          sympy.Rational(-7, 3), sympy.I, -sympy.I, 1 - 2 * sympy.I]
SMALL = sympy.Rational(1, 10**25)


def root(under):
    return ["sqrt", under]


SQUARES = root(add(power("a", 2), power("b", 2)))
# Each side, the variable, the count of its roots and what is said of the names.
FORMULAS = (
    (root("x"), "a", "x", 1, NEGATIVE), (root(add("x", "a")), "b", "x", 1, NEGATIVE),
    ("T", times(2, PI, root(over("L", "g"))), "L", 1, EITHER),
    ("T", times(2, PI, root(over("L", "g"))), "g", 1, EITHER),
    ("v", root(times(2, "g", "h")), "h", 1, NEGATIVE), ("c", SQUARES, "a", 2, NEGATIVE),
    ("f", over(1, times(2, PI, root(times("L", "C")))), "C", 1, NEGATIVE), ("r", root(over("A", PI)), "A", 1, NEGATIVE),
    ("v", root(over(times("G", "M"), "r")), "r", 1, EITHER),
    (root(less(1, over(power("v", 2), power("c", 2)))), "t", "v", 2, EITHER),
    ("t", over(root("n"), "s"), "n", 1, EITHER), (add(times("a", root("x")), "b"), "c", "x", 1, NEGATIVE),
    (over("a", root("x")), "b", "x", 1, EITHER), (over(add(root("x"), "a"), less(root("x"), "b")), "c", "x", 1, EITHER),
    (root(over(less("x", "a"), less("x", "b"))), "c", "x", 1, EITHER),
    # The square root is written twice, or as a power.
    (times("a", root("x")), add("b", root("x")), "x", 1, NEGATIVE), (power("x", over(1, 2)), "a", "x", 1, NEGATIVE),
    (power("x", over(-1, 2)), "a", "x", 1, NEGATIVE),
    # It is above 0 at every real value of a, and not where a is i.
    (root("x"), power("a", 2), "x", 1, NEGATIVE), (root(power("x", 2)), power("a", 2), "x", 2, NEGATIVE),
    # What the root is to be has no name in it: the root holds wherever it has a value.
    (root(times("a", "x")), 3, "x", 1, None), (root(times("a", "x")), UNIT, "x", 1, None),
    (root(times("a", "x")), add(1, times(root(2), UNIT)), "x", 1, None), (root(add("x", "a")), 0, "x", 1, None),
    (root(over("a", "x")), 3, "x", 1, REMARK), (add(root("x"), "a"), add("a", 3), "x", 1, None),
    (over(root("x"), less(root("x"), "a")), 0, "x", 1, REMARK), (over(1, root(add("x", "a"))), 3, "x", 1, None),
    # Not of this kind.
    (root("x"), root("a"), "x", 1, None), (root("x"), ["abs", "a"], "x", 1, None),
    (times("x", root(less("x", "a"))), 0, "x", 2, None),
    # What is under the two roots is the same, written two ways.
    (root(add("x", 1)), root(times("a", "x")), "x", 1, None),
    (root(add(times(2, "x"), "a")), times(2, root(add(times("b", "x"), "c"))), "x", 1, None),
    (root(less(power("x", 2), "a")), times(3, root(power("a", 2))), "x", 2, None),
    (["root", over(less("x", "a"), "b"), 4], ["root", "x", 4], "x", 1, REMARK),
    (power("x", over(over("a", "a"), 2)), 3, "x", 1, REMARK),
)


def number(part, at, sign=1, variable=None):
    """The decimal `part` is, as typed, at the numbers `at`, or None where it divides by
    0, with −√ for √ over `variable` where `sign` is −1. What rounding leaves is dropped
    part by part, as √(−4 − 10⁻⁴⁰i) is −2i."""
    if part in at:
        return at[part]
    if not part.args:
        return sympy.N(part, 40)
    if part.is_Pow and not part.exp.free_symbols and part.exp.doit().is_Rational:
        base, exponent = number(part.base, at, sign, variable), part.exp.doit()
        if base is None or base == 0 and exponent < 0:
            return None
        found = sympy.N(base**exponent, 40, chop=SMALL)
        return found * sign if exponent.q == 2 and part.base.has(variable) else found
    values = [number(item, at, sign, variable) for item in part.args]
    return None if None in values else sympy.N(part.func(*values), 40, chop=SMALL)


class ReplyTests(unittest.TestCase):
    def test_every_root_is_given_and_what_is_said_of_the_names_is_so(self):
        for left, right, variable, count, remark in FORMULAS:
            with self.subTest(left=left, right=right, variable=variable):
                with patch.routes_alone():
                    reply = asked(left, right, variable)
                self.assertNotIn("failed", reply)
                self.assertEqual((len(listed(reply)), reply.get("remarks"), reply["checked"]),
                                 (count, remark, "symbolically"))
                self.holds(typed(["eq", left, right]), sympy.Symbol(variable),
                           [built(value) for value in listed(reply)], remark)

    def holds(self, equation, variable, found, remark):
        """Puts each root back at values of the other names: that it solves the equation
        or, only where that is said, divides by 0 or solves it with −√ for √ alone; and
        that each of those is seen where it is said."""
        others = sorted(equation.free_symbols - {variable}, key=str)
        difference = equation.lhs - equation.rhs
        seen, count = set(), len(VALUES)
        # One set in ten of three names has each value of each with each of another.
        for place in range(0, count ** len(others), 1 if len(others) < 3 else 10):
            at = {name: sympy.N(VALUES[place // count**index % count], 40) for index, name in enumerate(others)}
            for value in found:
                value = number(value, at, 1, variable)
                if value is None:
                    continue
                left = number(difference, {**at, variable: value}, 1, variable)
                if left is None:
                    seen.add("divides")
                elif abs(left) > SMALL:
                    seen.add("negative")
                    left = number(difference, {**at, variable: value}, -1, variable)
                    self.assertTrue(left is None or abs(left) < SMALL, (value, at))
        said = {REMARK[0]: "divides", NEGATIVE[0]: "negative"}
        self.assertEqual(seen, {said[kind] for kind in remark or []})

    def test_the_roots_are_written_as_a_book_writes_them(self):
        for left, right, variable, expected in (
                (root("x"), "a", "x", power("a", 2)),
                ("v", root(times(2, "g", "h")), "h", over(power("v", 2), times(2, "g"))),
                ("v", root(over(times("G", "M"), "r")), "r", over(times("G", "M"), power("v", 2))),
                (root("x"), add("a", "b"), "x", power(add("a", "b"), 2))):
            with self.subTest(left=left, variable=variable):
                self.assertEqual(listed(asked(left, right, variable)), [expected])

    def test_a_number_that_is_no_square_root_leaves_no_solution(self):
        for value in (-3, times(-1, UNIT), times(-1, PI), add(-1, times(root(2), UNIT)), less(root(2), 2)):
            for left in (root(times("a", "x")), root(over("x", "a"))):
                with self.subTest(left=left, value=value):
                    self.assertEqual(asked(left, value).get("failed"), "no-solution")
        # Nor is one given of √x + a = a − 3.
        self.assertEqual(asked(add(root("x"), "a"), less("a", 3)).get("failed"), "no-solution")

    def test_a_name_in_what_the_root_is_to_be_does_not_make_it_vary(self):
        # sin(π/7) is cos(5π/14), and ln 6 is ln 2 + ln 3.
        for one, other in ((["sin", over(PI, 7)], ["cos", over(times(5, PI), 14)]),
                           (["ln", 6], add(LN2, ["ln", 3])), (["ln", 4], times(2, LN2))):
            left = times(root("x"), add(times("a", one), 1))
            with self.subTest(one):
                self.assertEqual(asked(left, less(-1, times("a", other))).get("failed"), "no-solution")
                reply = asked(left, add(1, times("a", other)))
                self.assertEqual((listed(reply), reply.get("remarks")), ([1], None))
        # Not shown to be one number, nor to vary.
        with patch.attribute(radicals.surds, "is_zero", lambda _: False):
            self.assertIsNone(self.read_told(["sin", over(PI, 7)], ["cos", over(times(5, PI), 14)]))
        self.assertTrue(self.read_told(["sin", over(PI, 7)], ["cos", over(PI, 7)]).free_symbols)

    @staticmethod
    def read_told(one, other):
        a = sympy.Symbol("a")
        return radicals._told((a * built(one) + 1) / (a * built(other) + 1), [a])

    def test_a_term_that_is_0_is_left_out_of_a_root(self):
        nothing = times("a", add(["ln", 4], times(-2, LN2)))
        self.assertEqual(listed(asked(root(add("x", nothing)), 3)), [9])

    def test_the_roots_another_way_gives_say_so_too(self):
        powers = times(2, "a")
        for left, right, expected in (
                (root("x"), ["exp", "a"], ["exp", powers]), (["root", "x", 4], power("a", 2), power("a", 8)),
                (root(root("x")), power("a", 2), power("a", 8)),
                # √(a/b)·√b is not √a where a is 1 and b is −1.
                (times(root("x"), root("b")), root("a"), over("a", "b"))):
            with self.subTest(left=left), patch.routes_alone():
                reply = asked(left, right)
                self.assertEqual((listed(reply), reply.get("remarks")), ([expected], NEGATIVE))
        # Shown to hold wherever it has a value.
        self.assertNotIn("remarks", asked(["root", times("a", "x"), 4], 2))
        self.assertNotIn("remarks", asked(root("x"), power("a", over(1, 2))))

    def test_other_equations_with_a_root_are_refused_as_they_were(self):
        for left, right in (
                (add(root("x"), root(add("x", "a"))), "b"), (root("x"), less("x", "a")), (times("x", root("x")), "a"),
                (power("x", over(3, 2)), "a"), (add(root("x"), root("a")), "b"),
                # Of the fifth degree, and by 0, though it is not written as 0.
                (root(add(power("x", 5), "x", "a")), "b"),
                (root("x"), over("a", add(["ln", 4], times(-2, LN2))))):
            with self.subTest(left), patch.routes_alone():
                self.assertEqual(asked(left, right).get("failed"), "cannot-solve")

    def test_what_is_asked_of_the_names_is_said_in_place_of_a_root_that_may_be_negative(self):
        # √x is above 0 wherever it is real, so √x = a² asks nothing, and √(a/x) = 3 that a/x has a value.
        for left, right, variable, said in (
                (root("x"), "a", "x", [["ge", "a", 0]]), (root("x"), power("a", 2), "x", None),
                (root(over("a", "x")), 3, "x", [["ne", "a", 0]]), (power("x", over(-1, 2)), "a", "x", [["gt", "a", 0]]),
                ("v", root(times(2, "g", "h")), "h", [["ge", "v", 0]]),
                (root("x"), add("a", "b"), "x", [["ge", add("a", "b"), 0]]),
                (over("a", root("x")), "b", "x", [["gt", over("a", "b"), 0]]), (["root", "x", 4], power("a", 2), "x", None),
                (times(root("x"), root("b")), root("a"), "x", ["a", "b"])):
            reply = asked(left, right, variable)
            self.assertEqual((reply.get("only-where"), reply.get("remarks")), (said, None), (left, right))

    def test_solutions_that_a_route_writes_otherwise_are_told_to_be_the_same_numbers(self):
        # The route writes ±a·√(b² − y²)/b and the method ±√(a²(b² − y²)/b²): which is which turns on the names.
        square, over_square = lambda name: power(name, 2), lambda one, other: over(power(one, 2), power(other, 2))
        ellipse = add(over_square("x", "a"), over_square("y", "b"))
        for left, right, variable, said in (
                (root(square("x")), "a", "x", [["ge", "a", 0]]), (ellipse, 1, "x", [["ne", "a", 0]]),
                ("Z", root(add(square("R"), square(times("w", "L")))), "L", [["ge", "Z", 0]]),
                ("A", times(["constant", "pi"], "r", root(add(square("r"), square("h")))), "h", [["ge", over("A", "r"), 0]]),
                # Three of b·∛c, one quotient, and what a logarithm is of.
                (over("b", "c"), power(over("x", less("a", "m")), 3), "x", [["ne", less("a", "m"), 0]]),
                (power(over("a", "x"), 3), times(18, "m"), "x", [["ne", "a", 0]]),
                (add(over(1, power("x", 3)), "b"), 1, "x", None),
                (add(over(1, add("x", "m")), over("b", "m")), "b", "x", [["ne", "m", 0]]),
                (add(["ln", less(square("x"), times("c", "x"))], ["ln", less("x", "k")]), 9, "k",
                 [["gt", add(times(-1, "c", "x"), square("x")), 0]])):
            reply = asked(left, right, variable)
            self.assertEqual((reply.get("only-where"), reply.get("remarks")), (said, None), (left, right))
        # What is said is of the values at which the route's writing has one, though the method's has none there.
        for left, right, variable, said in (
                (over(1, "v"), add(over("k", times("m", "s")), over(1, "m")), "s", [["ne", "v", 0], ["ne", "k", 0], ["ne", "m", 0]]),
                ("w", root(less(over("k", "m"), power(over("b", times(2, "m")), 2))), "b", [["ge", "w", 0], ["ne", "m", 0]]),
                (over(times(add("x", 1), less(times("b", "x"), "b")), "b"), "a", "x", [["ne", "b", 0]]),
                (over(1, "x"), "a", "x", None)):
            reply = asked(left, right, variable)
            self.assertEqual((reply.get("only-where"), reply.get("remarks")), (said, None), (left, right))
        # The two of ln x = ±c·√a are those of ±√(a·c²), and with one of them alone it turns on the sign of c.
        square_of_pi = power(["constant", "pi"], 2)
        reply = asked(over(power(["ln", "x"], 2), "c"), times("a", "c"), "x")
        self.assertEqual(reply.get("only-where"), [["ge", times("a", square("c")), times(-1, square_of_pi)], ["ne", "c", 0]])
        x, a, c = sympy.symbols("x a c")
        equation = sympy.Eq(sympy.asin(x), sympy.sqrt(a * c ** 2), evaluate=False)
        self.assertIsNone(stands.asked_of(equation, x, [sympy.sin(c * sympy.sqrt(a))], False))
        self.assertIsNotNone(stands.asked_of(equation, x, [sympy.sin(sympy.sqrt(a * c ** 2))], False))
        # Those with another sum of a power are others.
        x, a = sympy.Symbol("x"), sympy.Symbol("a")
        equation = sympy.Eq(sympy.sqrt(x ** 2), a, evaluate=False)
        self.assertEqual(stands.asked_of(equation, x, [a, -a], False), stands.solutions(equation, x)[1])
        for given in ([a, a], [a + 1, 1 - a], [2 * a, -a / 2], [2 * a, -2 * a]):
            self.assertIsNone(stands.asked_of(equation, x, given, False), given)

    def test_a_root_that_no_route_here_takes_is_undone_by_solves_own_method(self):
        # stands.py: an odd root is every real number, and an even one none below 0.
        self.assertEqual(asked(["root", "x", 3], "a")["forms"][0]["expression"], ["eq", "x", power("a", 3)])
        for left in (["root", "x", 4], root(root("x"))):
            reply = asked(left, "a")
            self.assertEqual((listed(reply), reply.get("only-where")), ([power("a", 4)], [["ge", "a", 0]]))
        # √x is a or −a, and a² is found both ways, one of which holds whatever a is.
        reply = asked(times(less(root("x"), "a"), add(root("x"), "a")), 0)
        self.assertEqual((listed(reply), reply.get("only-where"), reply.get("remarks")), ([power("a", 2)], None, None))


class ReadTests(unittest.TestCase):
    def read(self, left, right):
        equation = typed(["eq", left, right])
        with sympy.evaluate(False):
            difference = sympy.Add(equation.lhs, sympy.Mul(-1, equation.rhs))
        return radicals.read(difference, sympy.Symbol("x"))

    def test_an_equation_with_no_other_name_or_no_root_is_not_read(self):
        with patch.attribute(radicals, "_with_letter", None):
            for left, right in ((root("x"), 3), (times("a", "x"), 3), (["root", "x", 3], "a"), ("x", root("a"))):
                with self.subTest(left):
                    self.assertIsNone(self.read(left, right))

    def test_a_root_shown_at_points_alone_is_not_given(self):
        def at_points(checks, difference, variable, found):
            checks.passed.append("numerically")
            return found

        checks = check.Checks(check.Points(check.SEED))
        checks.passed.append("symbolically")
        under = self.read(root("x"), "a")
        with patch.attribute(check.Checks, "root", at_points):
            self.assertIsNone(under.solutions(checks))
        self.assertEqual(checks.passed, ["symbolically"])
        self.assertEqual(list(under.solutions(checks)), [sympy.Symbol("a") ** 2])


if __name__ == "__main__":
    unittest.main()
