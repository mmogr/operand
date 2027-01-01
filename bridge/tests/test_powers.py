"""Solve of an equation with its variable in one power of a·x + b and another name in it,
as A = P(1 + r)ⁿ: that each of the n roots is there once whatever is under the root, with
an odd root of a number below 0 read as the real one, that the plain root is first, and
that a list that leaves some out says so."""

import json
import unittest

import sympy

from bridge import check, coding, inner, powers, stands
from bridge.roots import factors_with_powers
from bridge.tests import patch, replies
from bridge.tests.test_coding import request
from bridge.tests.test_parameters import REMARK, add, asked, less, over, power, times, typed

OTHERS = ["others-are-not-listed"]
PI = ["constant", "pi"]
UNIT = ["constant", "i"]
# What each other name is, with every other: whole and not, below 0, imaginary, complex.
VALUES = [(3, 2, 5), (-3, 2, 5), (3, -2, 5), (-8, 1, -1), (sympy.I, 2, 3), (1 - 2 * sympy.I, 2 + sympy.I, -3)]
RATE = add(1, "r")


def value(structure, at):
    """What a structure comes to at values of its names, to 60 digits, with an odd root of
    a number below 0 the real one, as the app reads it."""
    if isinstance(structure, str):
        return sympy.N(at[structure], 60)
    if isinstance(structure, int):
        return sympy.Integer(structure)
    head, *parts = structure
    if head == "constant":
        return sympy.N({"pi": sympy.pi, "i": sympy.I, "e": sympy.E}[parts[0]], 60)
    parts = [value(part, at) for part in parts]
    if head == "add":
        return sympy.N(sympy.Add(*parts), 60)
    if head == "mul":
        return sympy.N(sympy.Mul(*parts), 60)
    if head == "div":
        return sympy.N(parts[0] / parts[1], 60)
    if head in ("sqrt", "root", "pow"):
        index = 2 if head == "sqrt" else parts[1] if head == "root" else sympy.Rational(1)
        base, exponent = parts[0], parts[1] if head == "pow" else 1 / sympy.Integer(index)
        if structure[0] == "pow" and isinstance(structure[2], list):
            exponent = sympy.Rational(*structure[2][1:])
        if base.is_real and base < 0 and sympy.Rational(exponent).q % 2:
            return sympy.N((-1) ** sympy.Rational(exponent).p * (-base) ** exponent, 60)
        return sympy.N(base**exponent, 60)
    return sympy.N({"cos": sympy.cos, "sin": sympy.sin, "ln": sympy.log}[head](*parts), 60)


def roots(reply, variable):
    """The roots of a reply, each with the variable before it."""
    form = reply["forms"][0]["expression"]
    listed = form[1:] if form[0] == "list" else [form]
    assert all(one[:2] == ["eq", variable] for one in listed)
    return [one[2] for one in listed]


class PowerTests(unittest.TestCase):
    def holds(self, left, right, variable, count, remark=None):
        """Holds the reply to `count` roots, no two the same at any of VALUES and each a
        root there, and gives them."""
        reply = asked(left, right, variable)
        self.assertEqual((reply.get("remarks"), reply.get("checked")), (remark, "symbolically"), reply)
        found = roots(reply, variable)
        self.assertEqual(len(found), count)
        names = sorted(name for name in parameters_of([left, right]) if name != variable)
        for values in VALUES:
            at = dict(zip(names, map(sympy.sympify, values)))
            numbers = [value(root, at) for root in found]
            for place, number in enumerate(numbers):
                one, other = (value(side, {**at, variable: number}) for side in (left, right))
                self.assertLess(abs(one - other), (1 + abs(one)) / 10**40, (found[place], at))
                for before in numbers[:place]:
                    self.assertGreater(abs(number - before), sympy.Rational(1, 10**9), (found[place], at))
        return found

    def test_the_rate_of_compound_interest(self):
        for count in list(range(2, 13)) + [24]:
            with self.subTest(count=count):
                plain = ["sqrt", over("A", "P")] if count == 2 else ["root", over("A", "P"), count]
                found = self.holds("A", times("P", power(RATE, count)), "r", count)
                self.assertEqual(found[0], add(plain, -1))
                found = self.holds("A", times("P", power(add(1, over("r", 12)), count)), "r", count)
                self.assertEqual(found[0], add(times(12, plain), -12))
                if count % 2 == 0:
                    self.assertEqual(found[1], add(times(-12, plain), -12))

    def test_the_principal_is_found_where_what_it_is_times_is_not_0(self):
        self.assertEqual(asked("A", times("P", power(RATE, 5)), "P"),
                         {"version": 6, "forms": [{"expression": ["eq", "P", over("A", power(add("r", 1), 5))],
                                                   "approximate": False}], "checked": "symbolically", "only-where": [["ne", "r", -1]]})
        self.holds(over("A", "P"), power(RATE, 5), "r", 5)

    def test_each_root_is_there_once_where_what_is_under_the_root_is_negative(self):
        # As a cubic in (x + 1)², (x + 1)⁶ = −c had two roots twice where c is above 0.
        for left, right, count in (
                (power(add("x", 1), 6), times(-1, "c"), 6),
                (power(add("x", "b"), 7), "a", 7),
                (power(add("x", "b"), 6), -2, 6),
                (power(less(times(2, "x"), 3), 9), times(PI, "a"), 9),
                (times("a", power("x", 12)), "b", 12),
                (power(add(times("a", "x"), "b"), 5), "c", 5),
                (power(add("x", 1), 8), times(UNIT, "a"), 8)):
            with self.subTest(left):
                self.holds(left, right, "x", count)

    def test_a_power_beside_others_and_one_multiplied_out(self):
        line = add("x", 1)
        self.holds(add(times("a", power(line, 5)), "b"), "c", "x", 5)
        self.holds(times(power(line, 5), over(1, 2)), add("a", times(3, power(line, 5))), "x", 5)
        self.holds(power(power(line, 2), 3), "a", "x", 6)
        # The factors x + 1 and (x + 1)⁴ − a.
        self.assertEqual(self.holds(power(line, 5), times("a", line), "x", 5)[:2], [-1, add(["root", "a", 4], -1)])
        multiplied = add(power("x", 5), times(5, power("x", 4)), times(10, power("x", 3)), times(10, power("x", 2)),
                         times(5, "x"), 1)
        self.assertEqual(self.holds(multiplied, "a", "x", 5)[0], add(["root", "a", 5], -1))

    def test_what_is_divided_by_is_said_as_what_is_not_to_be_0_or_as_a_remark(self):
        line = add(1, over("r", "m"))
        with patch.routes_alone():
            # Of a polynomial every statement is said, and of a quotient that it may divide by 0.
            found = self.holds("A", times("P", power(line, 4)), "r", 4)
            self.assertEqual(found[0], add(times("m", ["root", over("A", "P"), 4]), times(-1, "m")))
            self.holds("A", over("P", power(RATE, 5)), "r", 5, REMARK)
        # Beside solve's own method the reply says which name is not to be 0.
        self.assertEqual(asked("A", times("P", power(line, 4)), "r")["only-where"], [["ne", "P", 0], ["ne", "m", 0]])
        self.assertEqual(asked("A", over("P", power(RATE, 5)), "r")["only-where"], [["ne", "A", 0], ["ne", "P", 0]])

    def test_the_plain_root_is_first_and_its_opposite_after_it(self):
        half = over(1, 2)
        for left, right, first in (
                (power("x", 2), "a", [["sqrt", "a"], times(-1, ["sqrt", "a"])]),
                (times(half, "m", power("x", 2)), "K",
                 [times(["sqrt", 2], ["sqrt", over("K", "m")]), times(-1, ["sqrt", 2], ["sqrt", over("K", "m")])]),
                (power(less("b", "x"), 2), "a", [add(["sqrt", "a"], "b"), add(times(-1, ["sqrt", "a"]), "b")]),
                (times("s", "A", power("x", 4)), "P",
                 [["root", over("P", times("A", "s")), 4], times(-1, ["root", over("P", times("A", "s")), 4]),
                  times(-1, UNIT, ["root", over("P", times("A", "s")), 4])]),
                (power(add("x", "b"), 4), 2,
                 [add(times(-1, "b"), ["root", 2, 4]), add(times(-1, "b"), times(-1, ["root", 2, 4]))]),
                (power("x", 4), times(16, power("a", 4)), [times(2, "a"), times(-2, "a")]),
                (power(add("x", 1), 4), power("a", 2), [add(["sqrt", "a"], -1), add(times(-1, ["sqrt", "a"]), -1)])):
            with self.subTest(left):
                self.assertEqual(roots(asked(left, right), "x")[:len(first)], first)
        # One with a term of the first degree, and one of numbers, are in the order they were.
        middle = roots(asked(add(power("x", 2), times("b", "x"), "c")), "x")
        self.assertIn(["mul", -1, ["sqrt", add(power("b", 2), times(-4, "c"))]], over_of(middle[0]))
        self.assertEqual(roots(asked(power("x", 2), 2), "x"), [times(-1, ["sqrt", 2]), ["sqrt", 2]])

    def test_what_is_a_whole_power_is_taken_out_of_the_root(self):
        square = power("a", 2)
        for right, first in (
                (times(-1, square), times(UNIT, "a")), (times(2, square), times(["sqrt", 2], "a")),
                (times(-4, square), times(2, UNIT, "a")), (times(square, "b"), times("a", ["sqrt", "b"])),
                (times(-1, square, "b"), times("a", ["sqrt", times(-1, "b")])),
                (over(times(3, square), power("b", 2)), over(times(["sqrt", 3], "a"), "b")),
                (times(-1, power(add("a", "b"), 2)), times(UNIT, add("a", "b"))),
                (power("a", 3), ["sqrt", power("a", 3)])):
            with self.subTest(right):
                self.assertEqual(self.holds(power("x", 2), right, "x", 2)[0], first)
        for exponent, right, first in (
                (3, times(-8, power("a", 3)), times(-2, "a")),
                (5, times(-2, power("a", 5)), times(-1, ["root", 2, 5], "a")),
                (4, times(4, square), times(["sqrt", 2], ["sqrt", "a"])),
                (6, times(-8, power("a", 3)), times(["sqrt", 2], ["sqrt", times(-1, "a")]))):
            with self.subTest(right):
                self.assertEqual(self.holds(power("x", exponent), right, "x", exponent)[0], first)
        # No root is a real multiple of a, and they are a times those of −2 in their order.
        found = self.holds(power("x", 4), times(-2, power("a", 4)), "x", 4)
        self.assertEqual([len(one) for one in found], [3] * 4)

    def test_a_list_that_leaves_some_out_says_so(self):
        plain = ["root", over("A", "P"), 360]
        found = asked("A", times("P", power(RATE, 360)), "r")
        self.assertEqual((roots(found, "r"), found["remarks"]), ([add(plain, -1), add(times(-1, plain), -1)], OTHERS))
        found = asked("A", times("P", power(add(1, over("r", "m")), 360)), "r")
        self.assertEqual((len(roots(found, "r")), found["remarks"], found["only-where"]), (2, OTHERS, [["ne", "P", 0], ["ne", "m", 0]]))
        found = asked(power("x", 201), "a")
        self.assertEqual((roots(found, "x"), found["remarks"]), ([["root", "a", 201]], OTHERS))
        found = asked(power(add("x", "b"), 121), -2)
        self.assertEqual((roots(found, "x")[0], found.get("remarks")),
                         (add(times(-1, "b"), times(-1, ["root", 2, 121])), None))
        # Of 60, whose roots of 1 are short enough, all are given, and of 120 two.
        self.assertEqual([len(roots(asked(power("x", count), "a"), "x")) for count in (15, 60, 120)], [15, 60, 2])

    def test_a_power_that_is_0_has_one_root_and_it_is_checked(self):
        for left, right, variable, root, remark in (
                (power(less("x", "a"), 2), 0, "x", "a", None),
                (times("a", power(less("x", "h"), 2)), 0, "x", "h", None),
                (power(add("x", "b"), 5), 0, "x", times(-1, "b"), None),
                (power(add(times("a", "x"), "b"), 2), 0, "x", over(times(-1, "b"), "a"), None),
                (times("P", power(add(1, over("r", "m")), 12)), 0, "r", times(-1, "m"), None),
                (power(add("x", "a"), 5), add(["ln", 4], times(-2, ["ln", 2])), "x", times(-1, "a"), None),
                (add(power(add("x", "a"), 3), "b"), "b", "x", times(-1, "a"), None)):
            with self.subTest(left), patch.routes_alone():
                self.assertEqual(self.holds(left, right, variable, 1, remark), [root])

    def test_a_square_has_no_more_than_its_two_roots(self):
        long = less(power(add("a", "b", "c"), 3), power(add("d", "f", "g"), 3))
        for left in (over("k", power("x", 2)), power("x", 2)):
            with self.subTest(left):
                reply = asked(left, long)
                self.assertEqual((len(roots(reply, "x")), reply["checked"]), (2, "symbolically"))
                self.assertNotIn("remarks", reply)

    def test_roots_too_long_to_list_are_left_out(self):
        # (a + b + c)³ − (d + f + g)³ is not multiplied out, so four with it are short enough to give.
        short = less(power(add("a", "b", "c"), 3), power(add("d", "f", "g"), 3))
        long = add(*(power(add(one, other, "k"), 3) for one in "abcd" for other in "fghm"))
        for wanted, count, given, remarks in ((short, 4, 4, None), (short, 360, 2, OTHERS), (long, 4, 2, OTHERS)):
            with self.subTest(count):
                reply = asked(power("x", count), wanted)
                self.assertEqual((len(roots(reply, "x")), reply.get("remarks")), (given, remarks))

    def test_a_power_that_cancels_out_is_never_what_the_rest_is(self):
        far, line = power(over("x", "a"), 40), power(over("x", "c"), 32)
        for left in (over(far, add(far, power("b", 2), 1)), over(line, add(line, -1)), over(power("x", 2), add(power("x", 2), 1))):
            self.assertEqual(asked(left, 1).get("failed"), "no-solution", left)
        # Where a name is 0, b of the first and a of the others, every x but 0 solves it.
        for left in (over(far, add(far, "b")), over(power("x", 2), add(power("x", 2), power("a", 31))),
                     over(power("x", -2), add(power("x", -2), power("a", 2)))):
            reply = asked(left, 1)
            self.assertEqual(reply["failed"], "no-solution", left)
            self.assertIn(["ne", "b" if left[2][-1] == "b" else "a", 0], reply["only-where"], left)

    def test_a_long_power_has_all_that_a_short_one_has(self):
        def not_0(value):
            return [["ne", value, 0]]
        shifted, line = add("x", "c"), over("x", "a")
        for left, right, count, only_where in (
                (power(times(5, "x"), 48), "a", 48, None), (power(times(5, "x"), 48), add(power("a", 2), power("b", 2)), 48, None),
                (power(times(2, "x"), 360), "a", 2, None), (power(line, 360), "b", 2, not_0("a")),
                (power(over(shifted, add("a", "b")), 360), "m", 2, [["ne", "a", times(-1, "b")]]), (power(shifted, 200), "b", 200, None),
                (power(line, 36), times(add("b", "c"), power(line, 12)), 25, not_0("a"))):
            reply = asked(left, right)
            self.assertEqual((len(roots(reply, "x")), reply.get("only-where")), (count, only_where), (left, right))
        # ((x + c)/b)³⁶ is read as (x + c)³⁶/b³⁶, and what it is of is what was typed.
        self.assertEqual(roots(asked(over("m", power(over(shifted, "b"), 360)), "b"), "x")[0],
                         add(times("b", ["root", over("m", "b"), 360]), times(-1, "c")))

    def test_a_divisor_is_said_where_one_of_the_roots_has_a_value_where_it_is_0(self):
        shifted = add("x", "c")
        reply = asked(power(shifted, 4), over(power(shifted, 2), "b"))
        # At b = 0 the equation has no value at −c, and the other two are not there.
        self.assertEqual(roots(reply, "x")[0], times(-1, "c"))
        self.assertEqual(reply.get("only-where"), [["ne", "b", 0]])

    def test_a_name_that_multiplies_the_whole_equation_is_not_to_be_0(self):
        # Every number solves a²(x − b)³ = a²(x − b)⁶ where a is 0.
        cube, square = power(less("x", "b"), 3), power("a", 2)
        reply = asked(times(square, cube), times(square, power(cube, 2)))
        self.assertEqual((len(roots(reply, "x")), reply.get("only-where")), (4, [["ne", "a", 0]]))

    def test_a_power_of_a_power_is_known_where_the_whole_one_is(self):
        x, a = sympy.symbols("x a")
        known = inner.Known(inner.Piece(None, x, None, 15), a)
        for part, value in (((x**3, 5), a), ((3 * x, 15), 3**15 * a), ((x, 30), a**2), ((x, 3), x**3),
                            ((a, 15), a**15), ((x - a, 15), (x - a) ** 15)):
            with self.subTest(part):
                self.assertEqual(known.put_in(sympy.Pow(*part, evaluate=False) + 3, x).doit(), value + 3)

    def test_a_power_of_a_name_is_not_0_where_the_power_of_the_variable_is(self):
        # x³ is 0 at 0, where a³ is not, nor (x³ − a³)³, which the equation divides by.
        cube, square = power("x", 3), power(times(2, "x"), 2)
        for upper, under, name in ((cube, less(cube, power("a", 3)), "a"), (cube, power(less(cube, power("a", 3)), 3), "a"),
                                   (square, less(square, power("a", 2)), "a"), (square, power(less(square, "a"), 2), "a"),
                                   (cube, add(cube, power("b", 6)), "b")):
            with self.subTest((upper, under)):
                reply = asked(over(upper, under), 0)
                self.assertEqual((roots(reply, "x"), reply.get("only-where")), ([0], [["ne", name, 0]]))
        # It is 1 nowhere but where a is 0, as every number but 0 solves it there, and 2 at two numbers.
        self.assertEqual(asked(over(square, less(square, power("a", 2))), 1),
                         {"version": 6, "failed": "no-solution", "only-where": [["ne", "a", 0]]})
        self.assertEqual(asked(over(square, less(square, add(power("a", 2), 1))), 1).get("failed"), "no-solution")
        self.assertEqual(asked(over(square, less(square, power("a", 2))), 2).get("only-where"), [["ne", "a", 0]])

    def test_a_power_of_no_line_is_solved_where_it_holds_a_root_of_what_may_be_0(self):
        self.assertEqual(len(roots(asked(power(times(2, "a", ["ln", ["root", "x", 5]]), 3), over(1, "c")), "x")), 3)

    def test_a_long_polynomial_is_factored_only_where_a_power_may_be_in_it(self):
        x, a, b, *others = sympy.symbols("x a b c d f g h")
        rest = sum(other**2 for other in others)

        def factors(whole):
            return factors_with_powers(sympy.Poly(sympy.expand(whole), x, a, b, *others, domain="QQ"))

        for whole in (x**2 - 2 * a * x - rest, x**3 + a * x - rest, a * x**5 + b * x**2 - rest,
                      (x - a) * (x - b) * (x**2 + a * x + rest), (x + a) ** 3 + (x - b) ** 3 - rest,
                      (x - a) * (x**2 + b * x - rest), a * (x**2 - 2)):
            with self.subTest(whole):
                self.assertIsNone(factors(whole))
        for whole, count in (((x + a) ** 3 - rest, 1), ((x - b) * ((x + 2 * a) ** 4 - rest), 2),
                             ((x + 1) ** 4 * (x - b) - a * (x - b), 2), (a * (x**3 + x - 1), 2),
                             (a * (x + 1) * ((x + 1) ** 7 - 2), 3), (x**4 - a**4, 3), ((x + a) ** 5, 1)):
            with self.subTest(whole):
                found = factors(whole)
                self.assertEqual(len(found), count)
                self.assertEqual(found[0].gens[0], x)
                self.assertTrue(all(sympy.rem(sympy.expand(whole), factor.as_expr(), x, a) == 0 for factor in found))

    def test_a_product_with_a_power_in_it_is_solved_for_all_of_its_roots(self):
        cube = less(power(add("x", "b", "c"), 3), times("a", "c"))
        self.holds(times(less("x", "a"), cube), 0, "x", 4)
        self.holds(times("a", power(add("x", "b"), 2), less(power(add("x", 1), 3), "a")), 0, "x", 4)

    def test_a_root_of_a_number_below_0_is_not_multiplied_by_i(self):
        # i·³⁰√(−2) is written ³⁰√2·(−1)^(8/15), which is read as ³⁰√2.
        for count, number in ((24, over(-5, 3)), (30, -2)):
            with self.subTest(count=count):
                self.holds(power(add("x", "b"), count), number, "x", count)
        # Each number whose 40th power is −1 is too long.
        found = asked(power(add("x", "b"), 40), -2)
        self.assertEqual((roots(found, "x"), found["remarks"]), (
            [add(times(-1, "b"), ["root", -2, 40]), add(times(-1, "b"), times(-1, ["root", -2, 40]))], OTHERS))

    def test_the_other_forms_of_the_roots_keep_their_order(self):
        reply = asked(power(add("x", "b"), 3), 2)
        form = json.dumps(reply["forms"][0]["expression"], separators=(",", ":"))
        others = json.loads(replies.reply(('{"version":6,"forms":%s}' % form).encode("utf-8")))["forms"]
        for other in others:
            given = roots({"forms": [other]}, "x")
            for one, two in zip(given, roots(reply, "x")):
                self.assertLess(abs(value(one, {"b": sympy.Integer(1)}) - value(two, {"b": sympy.Integer(1)})),
                                sympy.Rational(1, 10**20))

    def test_what_is_no_one_power_of_a_line_is_not_taken_for_one(self):
        x = sympy.Symbol("x")
        for left in (add(power("x", 4), times("a", power("x", 2))), times(power("x", 3), add("x", "a")),
                     power(add(power("x", 2), "a"), 3), power("x", "a"), add(["sin", "x"], "a"),
                     "x", power(add(power("x", 2), 1), -2), times(add(["ln", power("x", 2)], "a"), less(power("x", 2), "b"))):
            with self.subTest(left):
                self.assertIsNone(stands.solutions(typed(["eq", add(left, "b"), 0]), x, True))
        # Nor is one whose first coefficient is 0 though it is not written so: it is 1 = a, which every number solves
        # where a is 1, and nothing shows that there is no solution.
        hidden = add(["ln", 4], times(-2, ["ln", 2]))
        self.assertEqual(asked(power(add(times(hidden, "x"), 1), 3), "a"), {"version": 6, "failed": "cannot-solve"})
        # A power written as one of another is one.
        self.holds(power(power(add("x", 1), -2), -3), "a", "x", 6)

    def test_a_root_that_is_not_one_is_not_given(self):
        z = sympy.Symbol("z")
        checks = check.Checks(check.Points(check.SEED))
        self.assertEqual(powers.of_two_terms(checks, 2 * z, z, 5).roots, [0])
        self.assertEqual(checks.passed, ["symbolically"])
        checks = check.Checks(check.Points(check.SEED))
        found = powers.of_two_terms(checks, 2 * z - sympy.Symbol("a"), z, 5)
        self.assertTrue(found.is_whole)
        self.assertEqual((len(found.roots), checks.passed), (5, ["symbolically"] * 5))
        a = sympy.Symbol("a")
        wrong = powers.Found([sympy.root(a, 5) * (1 + sympy.Rational(1, 10**21))], True)
        with patch.attribute(powers, "of_a_power", lambda *_: wrong):
            self.assertIsNone(powers.of_two_terms(checks, z - a, z, 5))
            self.assertIsNone(stands.solutions(typed(["eq", power(add("x", 1), 5), "a"]), sympy.Symbol("x"), True))


def parameters_of(structure):
    """The names in a structure."""
    if isinstance(structure, str):
        return {structure}
    if isinstance(structure, list) and structure and structure[0] != "constant":
        parts = structure[1:] if isinstance(structure[0], str) and structure[0] in coding.HEADS else structure
        return set().union(*map(parameters_of, parts))
    return set()


def over_of(structure):
    """The terms of a quotient's upper part, or of a sum of quotients."""
    return structure[1][1:] if structure[0] == "div" else [part[1] for part in structure[1:]]


if __name__ == "__main__":
    unittest.main()
