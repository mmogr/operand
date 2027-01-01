"""Solve of an equation with its variable under a square root and another name in it:
that each reply lists every root, and says exactly at which values of the names it is one."""

import unittest

import sympy
from sympy.utilities.iterables import cartes

from bridge import stands
from bridge.tests import patch
from bridge.tests.test_parameters import LN2, PI, UNIT, add, asked, less, listed, over, power, times, typed
from bridge.tests.test_polynomials import built

NEGATIVE = ["not-where-a-root-is-negative"]
# What each name is, together with every other.
VALUES = [sympy.Integer(0), sympy.Integer(1), sympy.Integer(-1), sympy.Integer(2), sympy.Integer(-2),
          sympy.Rational(-7, 3), sympy.Rational(3, 5)]
SMALL = sympy.Rational(1, 10**25)


def root(under):
    return ["sqrt", under]


SQUARES = root(add(power("a", 2), power("b", 2)))
MEETS = {"ge": lambda value: value >= 0, "gt": lambda value: value > 0, "le": lambda value: value <= 0,
            "ne": lambda value: value != 0}
# Each side, the variable, the count of its roots and what they ask of the names, each beside 0 or the number given.
FORMULAS = (
    (root("x"), "a", "x", 1, [("ge", "a")]), (root(add("x", "a")), "b", "x", 1, [("ge", "b")]),
    ("T", times(2, PI, root(over("L", "g"))), "L", 1, [("ge", "T"), ("ne", "g")]),
    ("T", times(2, PI, root(over("L", "g"))), "g", 1, [("gt", "T"), ("ne", "L")]),
    ("v", root(times(2, "g", "h")), "h", 1, [("ge", "v"), ("ne", "g")]), ("c", SQUARES, "a", 2, [("ge", "c")]),
    ("f", over(1, times(2, PI, root(times("L", "C")))), "C", 1, [("gt", "f"), ("ne", "L")]),
    ("r", root(over("A", PI)), "A", 1, [("ge", "r")]),
    ("v", root(over(times("G", "M"), "r")), "r", 1, [("gt", "v"), ("ne", "G"), ("ne", "M")]),
    (root(less(1, over(power("v", 2), power("c", 2)))), "t", "v", 2, [("ge", "t"), ("ne", "c")]),
    ("t", over(root("n"), "s"), "n", 1, [("ge", times("s", "t")), ("ne", "s")]),
    (add(times("a", root("x")), "b"), "c", "x", 1, [("ge", over(add(times(-1, "b"), "c"), "a"))]),
    (over("a", root("x")), "b", "x", 1, [("gt", over("a", "b"))]),
    (over(add(root("x"), "a"), less(root("x"), "b")), "c", "x", 1,
     [("le", over(add("a", times("b", "c")), less(1, "c"))), ("ne", "a", times(-1, "b"))]),
    (root(over(less("x", "a"), less("x", "b"))), "c", "x", 1, [("ge", "c"), ("ne", "a", "b"), ("ne", "c", 1)]),
    # What is under the root is past the second degree.
    ("q", root(add(times(power("p", 2), power("c", 2)), times(power("m", 2), power("c", 4)))), "c", 4, [("ge", "q"), ("ne", "m")]),
    # A root as the formula of the third degree writes it divides by the cube root of what is not to be 0.
    (root(add(power("x", 3), times("a", "x"))), "b", "x", 3, [("ge", "b"), ("ne", add(
        times(9, power("b", 2)), times(-1, root(3), root(add(times(4, power("a", 3)), times(27, power("b", 4)))))))]),
    (root(add(power("x", 6), times("a", power("x", 3)))), "b", "x", 6, [("ge", "b")]),
    # The square root is written twice, or as a power.
    (times("a", root("x")), add("b", root("x")), "x", 1, [("ge", over("b", add("a", -1)))]),
    (power("x", over(1, 2)), "a", "x", 1, [("ge", "a")]), (power("x", over(-1, 2)), "a", "x", 1, [("gt", "a")]),
    # It is met at every value of a.
    (root("x"), power("a", 2), "x", 1, []), (root(power("x", 2)), power("a", 2), "x", 2, []),
    # What the root is to be has no name in it.
    (root(times("a", "x")), 3, "x", 1, [("ne", "a")]), (root(times("a", "x")), UNIT, "x", 1, [("ne", "a")]),
    (root(times("a", "x")), add(1, times(root(2), UNIT)), "x", 1, [("ne", "a")]), (root(add("x", "a")), 0, "x", 1, []),
    (root(over("a", "x")), 3, "x", 1, [("ne", "a")]), (add(root("x"), "a"), add("a", 3), "x", 1, []),
    (over(root("x"), less(root("x"), "a")), 0, "x", 1, [("ne", "a")]),
    (over(1, root(add("x", "a"))), 3, "x", 1, []),
    # The variable is under two roots, or beside one, or under one of another index.
    (root("x"), root("a"), "x", 1, []), (root("x"), ["abs", "a"], "x", 1, []),
    (times("x", root(less("x", "a"))), 0, "x", 2, []), (root(add("x", 1)), root(times("a", "x")), "x", 1, [("ne", "a", 1)]),
    (root(less(power("x", 2), "a")), times(3, root(power("a", 2))), "x", 2, []),
    (["root", over(less("x", "a"), "b"), 4], ["root", "x", 4], "x", 1, [("ne", "b"), ("ne", "b", 1)]),
    (power("x", over(over("a", "a"), 2)), 3, "x", 1, [("ne", "a")]),
)


def number(part, at):
    """The decimal `part` is, as typed, at the numbers `at`, or None where it divides by 0. What rounding
    leaves is dropped part by part, as √(−4 − 10⁻⁴⁰i) is −2i."""
    if part in at:
        return at[part]
    if not part.args:
        return sympy.N(part, 40)
    if part.is_Pow and not part.exp.free_symbols and part.exp.doit().is_Rational:
        base, exponent = number(part.base, at), part.exp.doit()
        if base is None or base == 0 and exponent < 0:
            return None
        return sympy.N(base**exponent, 40, chop=SMALL)
    values = [number(item, at) for item in part.args]
    return None if None in values else sympy.N(part.func(*values), 40, chop=SMALL)


class ReplyTests(unittest.TestCase):
    def test_every_root_is_given_and_is_one_exactly_where_that_is_said(self):
        for left, right, variable, count, said in FORMULAS:
            with self.subTest(left=left, right=right, variable=variable):
                reply = asked(left, right, variable)
                self.assertNotIn("failed", reply)
                self.assertEqual((len(listed(reply)), reply.get("only-where", []), reply.get("remarks"), reply["checked"]),
                                 (count, [[relation, part, *(bound or (0,))] for relation, part, *bound in said], None, "symbolically"))
                self.holds(typed(["eq", left, right]), sympy.Symbol(variable),
                           [built(value) for value in listed(reply)], [(one[0], less(one[1], one[2]) if one[2:] else one[1]) for one in said])
        # Where the method declines the names are given: b is not to be 1/2.
        reply = asked(root(add(times(2, "x"), "a")), times(2, root(add(times("b", "x"), "c"))))
        self.assertEqual((len(listed(reply)), reply["only-where"]), (1, ["a", "b", "c"]))

    def holds(self, equation, variable, found, said):
        """Puts each root back at values of the other names: that it solves the equation where what is said
        is met, and where it is not has no value or does not. There are values of both kinds, but of what
        only values that leave a root with none do not meet."""
        others = sorted(equation.free_symbols - {variable}, key=str)
        difference = equation.lhs - equation.rhs
        said = [(MEETS[relation], built(part)) for relation, part in said]
        is_met_somewhere = False
        for values in cartes(VALUES, repeat=len(others)):
            at = {name: sympy.N(value, 40) for name, value in zip(others, values)}
            sides = [(meets, number(part, at)) for meets, part in said]
            is_met = all(side is not None and meets(side) for meets, side in sides)
            for value in found:
                value = number(value, at)
                if value is None:
                    continue
                left = number(difference, {**at, variable: value})
                solves = left is not None and abs(left) < SMALL
                # At values that are not said to be left out the equation may divide by 0 in the names alone.
                self.assertTrue(solves == is_met or left is None and not said, (value, at))
                is_met_somewhere = is_met_somewhere or solves
        self.assertTrue(is_met_somewhere)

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
        # At a = 0 the first has a side of 0 alone and the second no value, and neither is −3. Nor is one given of √x + a = a − 3.
        self.assertEqual(asked(add(root("x"), "a"), less("a", 3)).get("failed"), "no-solution")

    def test_a_name_in_what_the_root_is_to_be_does_not_make_it_vary(self):
        # sin(π/7) is cos(5π/14), and ln 6 is ln 2 + ln 3.
        for one, other in ((["sin", over(PI, 7)], ["cos", over(times(5, PI), 14)]),
                           (["ln", 6], add(LN2, ["ln", 3])), (["ln", 4], times(2, LN2))):
            left = times(root("x"), add(times("a", one), 1))
            with self.subTest(one):
                # It is to be −1, but where both sides are 0, and every number is a root there.
                reply = asked(left, less(-1, times("a", other)))
                self.assertEqual((reply["failed"], [part[0] for part in reply["only-where"]]), ("no-solution", ["ne"]))
                reply = asked(left, add(1, times("a", other)))
                self.assertEqual((listed(reply), [part[0] for part in reply["only-where"]]), ([1], ["ne"]))
        # With cos π/7 it varies, and at a where both sides are 0 every number from 0 up is a root.
        reply = asked(times(root("x"), add(times("a", ["sin", over(PI, 7)]), 1)), add(1, times("a", ["cos", over(PI, 7)])))
        self.assertEqual([one[0] for one in reply["only-where"]], ["ge"])

    def test_a_root_that_is_to_be_below_0_is_one_nowhere_and_is_not_given(self):
        self.assertEqual(asked(root("x"), less(-1, power("a", 2))).get("failed"), "no-solution")
        # √x is −a² where a is 0 alone, and −a²/√x is b² nowhere: that is shown of neither, and no root is given.
        less_square = times(-1, power(less("a", 1), 2))
        for left, right in ((root("x"), times(-1, power("a", 2))), (root("x"), less_square),
                            (root("x"), times(-1, power("a", 2), power("b", 2))),
                            (over(times(-1, power("a", 2)), root("x")), power("b", 2)), (over(less_square, root("x")), 1)):
            self.assertEqual(asked(left, right).get("failed"), "cannot-solve", (left, right))

        # Nor is a route asked for it, which ran to the limit of time over this one.
        long = power(add(times(less("b", "m"), "x"), 5), 12)
        self.assertEqual(asked(root(long), times(-1, power(add("a", 4), 2))).get("failed"), "cannot-solve")
        # The equation has no value where b is 0, and has no solution where b is not.
        self.assertEqual(asked(over(times(-1, "b"), root(power(over(add("x", "c"), "b"), 3))), "b").get("failed"), "no-solution")

    def test_solutions_whose_condition_is_not_seen_to_fail_are_left_to_a_route(self):
        self.assertEqual(len(listed(asked(power(root(add(1, over("x", "a"))), 4), add("c", 1)))), 2)

    def test_what_a_root_is_of_is_what_its_square_is(self):
        cube, five = power("x", 3), power("x", 5)
        for left, right, count in ((over(1, root(add(cube, "a"))), 2, 3), (over(1, root(add(five, "a"))), 2, 5),
                                   (over(1, root(add(cube, times("b", "x")))), 3, 3), (root(add(cube, times("b", "x"))), 3, 3)):
            reply = asked(left, right)
            # x³ + a is 1/4 there, and that it is not 0 is said of no name.
            self.assertEqual((len(listed(reply)), reply.get("only-where")), (count, None), left)
        # e^((a − 10¹²)²) is a power of eᵃ past any that is factored.
        self.assertEqual(asked(root(["ln", "x"]), add("a", -10**12)).get("failed"), "cannot-solve")

    def test_what_nothing_writes_is_said_as_a_remark_of_quotients_and_refused_of_others(self):
        beside = times("a", UNIT)
        for value in (add(1, beside), add(power("a", 2), power("b", 2), beside)):
            reply = asked(root("x"), value)
            self.assertEqual((len(listed(reply)), reply.get("only-where"), reply.get("remarks")), (1, None, NEGATIVE), value)
        # √x is −1 + ai nowhere, and sin a − 1 is not above 0, and is seen to be 0 nowhere.
        self.assertEqual(asked(root("x"), add(-1, beside)).get("failed"), "cannot-solve")
        self.assertEqual(asked(over(2, root(add("x", UNIT))), add(["sin", "a"], -1)).get("failed"), "cannot-solve")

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
                ("v", root(times(2, "g", "h")), "h", [["ge", "v", 0], ["ne", "g", 0]]),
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
                (root(square("x")), "a", "x", [["ge", "a", 0]]), (ellipse, 1, "x", [["ne", "a", 0], ["ne", "b", 0]]),
                ("Z", root(add(square("R"), square(times("w", "L")))), "L", [["ge", "Z", 0], ["ne", "w", 0]]),
                ("A", times(["constant", "pi"], "r", root(add(square("r"), square("h")))), "h", [["ge", over("A", "r"), 0]]),
                # Three of b·∛c, one quotient, and what a logarithm is of.
                (over("b", "c"), power(over("x", less("a", "m")), 3), "x", [["ne", "a", "m"], ["ne", "c", 0]]),
                (power(over("a", "x"), 3), times(18, "m"), "x", [["ne", "a", 0], ["ne", "m", 0]]),
                (add(over(1, power("x", 3)), "b"), 1, "x", [["ne", "b", 1]]),
                (add(over(1, add("x", "m")), over("b", "m")), "b", "x", [["ne", "b", 0], ["ne", "m", 0], ["ne", "m", 1]]),
                (add(["ln", less(square("x"), times("c", "x"))], ["ln", less("x", "k")]), 9, "k",
                 [["gt", add(times(-1, "c", "x"), square("x")), 0]])):
            reply = asked(left, right, variable)
            self.assertEqual((reply.get("only-where"), reply.get("remarks")), (said, None), (left, right))
        # What is said is of the values at which the route's writing has one, though the method's has none there.
        for left, right, variable, said in (
                (over(1, "v"), add(over("k", times("m", "s")), over(1, "m")), "s", [["ne", "k", 0], ["ne", "m", 0], ["ne", "m", "v"], ["ne", "v", 0]]),
                ("w", root(less(over("k", "m"), power(over("b", times(2, "m")), 2))), "b", [["ge", "w", 0], ["ne", "m", 0]]),
                (over(times(add("x", 1), less(times("b", "x"), "b")), "b"), "a", "x", [["ne", "b", 0]]),
                (over(1, "x"), "a", "x", [["ne", "a", 0]])):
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
        (said, needs), (_, theirs, _, _, alone) = stands.asked_of(equation, x, [a, -a], False), stands.solutions(equation, x)
        self.assertEqual((said, vars(needs)), (theirs, vars(alone)))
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


if __name__ == "__main__":
    unittest.main()
