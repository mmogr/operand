"""An integral from one number to another is held to that integral worked out
in numbers, on both sides of 0 for each other name in it: the
rule the numbers are worked out by, what it tells nothing of, and what a
request then gives."""

import json
import unittest

import sympy

from bridge import areas, build, coding, sample, templates
from bridge.tests import patch, replies
from bridge.tests.test_coding import request
from bridge.tests.test_operations import Draws, value

A, B, X, Y = sympy.symbols("a b x y")
UNTOLD = ["div", ["mul", "a", ["sin", "x"]], "x"]
SQUARES = ["add", ["pow", "x", 2], ["pow", "a", 2]]


def reply(structure, operation="simplify", arguments=""):
    line = json.dumps(structure, separators=(",", ":"), ensure_ascii=False)
    return json.loads(replies.reply(request(line, operation, arguments)))


def summed(line, low, high, at):
    """The integral of a structure in x from one number to another, by Gauss's rule of three points on 40 parts, by
    Python's own numbers and none of the bridge; None where the line is not real all the way."""
    step, total = (high - low) / 40, 0.0
    for place in range(40):
        for where, weight in ((-0.6 ** 0.5, 5), (0, 8), (0.6 ** 0.5, 5)):
            found = value(line, {**at, "x": low + (place + (1 + where) / 2) * step})
            if abs(found.imag) > 1e-9 * abs(found):
                return None
            total += weight * found.real * step / 18
    return total


def drawn(line):
    """The function of a double a structure in x is."""
    return sample.function(coding.structure(line), "x", {})


def narrow_line():
    """The integral from 0 to 10 of a normal curve about a, a thousandth wide, whose area is 2."""
    return sympy.Integral(2000 * sympy.exp(-(1000 * (X - A)) ** 2) / sympy.sqrt(sympy.pi), (X, 0, 10))


class AreaTests(unittest.TestCase):
    def test_the_rule_gives_each_integral_and_that_of_the_lines_size(self):
        infinite, pi, e = float("inf"), float(sympy.pi), float(sympy.E)
        for line, ends, gives in ((["pow", "x", 9], (-1.0, 1.0), (0, 0.2)), (["abs", "x"], (-1.0, 2.0), (2.5, 2.5)),
                                  (["sin", "x"], (0.0, 2 * pi), (0, 4)), (["exp", "x"], (1.0, 0.0), (1 - e, e - 1)),
                                  (["div", 1, ["sqrt", "x"]], (0.0, 1.0), (2, 2)), (["ln", "x"], (0.0, 1.0), (-1, 1)),
                                  (["exp", ["mul", -1, "x"]], (0.0, infinite), (1, 1)), (["exp", "x"], (-infinite, 0.0), (1, 1)),
                                  (["div", 1, ["add", 1, ["pow", "x", 2]]], (-infinite, infinite), (pi, pi)),
                                  (["pow", "x", -2], (-infinite, -2.0), (0.5, 0.5))):
            for found, wanted in zip(areas.area(drawn(line), *ends), gives):
                with self.subTest(line, wanted=wanted):
                    self.assertAlmostEqual(found, wanted, 5)

    def test_a_kink_is_seen_wherever_it_is_said_it_may_be(self):
        # Between the end and the first point any part is worked out at.
        for kink in (0.0002, 0.02, 0.9999):
            with self.subTest(kink):
                self.assertAlmostEqual(areas.area(lambda x, at=kink: abs(x - at), 0.0, 1.0, [kink, 7.0])[0],
                                       (kink ** 2 + (1 - kink) ** 2) / 2, 12)

    def test_a_pole_a_line_that_swings_and_one_too_large_are_not_told(self):
        beside, infinite = ["add", "x", ["decimal", -3, 1]], float("inf")
        for line, ends in ((["pow", beside, -1], (0.0, 1.0)), (["pow", beside, -2], (0.0, 1.0)),
                           (["pow", "x", -1], (1.0, infinite)), (["sin", "x"], (0.0, infinite)), (["exp", "x"], (0.0, infinite))):
            with self.subTest(line):
                self.assertRaises((areas.Untold, areas.Beyond), areas.area, drawn(line), *ends)
        self.assertRaises(ValueError, areas.area, drawn(["sqrt", "x"]), -1.0, 1.0)
        # Where x is as near a pole as a double can be, a line is as flat as any other.
        for pole, low in ((1 / 13.8973, 0.0), (1000.3, 1000.0), (0.0, -1.0)):
            for fine in (False, True):
                with self.subTest(pole, fine=fine):
                    self.assertRaises(areas.Untold, areas.area, lambda x, at=pole: (x / at - 1 if at else x) ** -2.0,
                                      low, low + 2, [pole], fine)

    def test_an_answer_that_is_another_on_one_side_of_0_or_nearer_it_alone_is_not_borne_out(self):
        def held(found, line, low=0, high=1, ranges=None):
            return areas.bears_out(found, sympy.Integral(line, (X, low, high)), ranges or {})
        root = sympy.sqrt(X ** 2 + A ** 2)
        self.assertEqual(held(sympy.asinh(1 / A), 1 / root), areas.WRONG)
        self.assertEqual(held(sympy.asinh(1 / abs(A)), 1 / root), areas.HELD)
        self.assertEqual(held(sympy.asinh(1 / A), 1 / root, ranges={A: (sympy.S.Zero, sympy.S.One)}), areas.HELD)
        # x − a in size, which is a − ½ where a is above 1 and ½ − a where it is below 0.
        self.assertEqual(held(A - sympy.S.Half, abs(X - A)), areas.WRONG)
        self.assertEqual(held(sympy.S.Half - A, abs(X - A)), areas.WRONG)
        self.assertEqual(held((A * abs(A) + (1 - A) * abs(1 - A)) / 2, abs(X - A)), areas.HELD)
        # √(x + a) from 1 to 4 is real for a down to −1 alone, which is near 0 beside the ends.
        whole = 2 * ((4 + A) ** sympy.Rational(3, 2) - (1 + A) ** sympy.Rational(3, 2)) / 3
        self.assertEqual(held(whole, sympy.sqrt(X + A), 1, 4), areas.HELD)
        self.assertEqual(held(whole * sympy.sqrt(A ** 2) / A, sympy.sqrt(X + A), 1, 4), areas.WRONG)

    def test_one_of_a_line_that_is_real_nowhere_is_told_too(self):
        integral = sympy.Integral(A * sympy.sqrt(X), (X, -1, 0))
        self.assertEqual(areas.bears_out(A, integral, {}), areas.WRONG)
        self.assertEqual(areas.bears_out(2 * sympy.I * A / 3, integral, {}), areas.HELD)

    def test_what_cannot_be_told_is_not_taken_for_right_or_for_wrong(self):
        for found, line, low, high in (
                (sympy.S.One, sympy.besselj(0, A * X), 0, 1),
                (sum(abs(A) ** power for power in range(2000)), abs(A) * X, 0, 1),
                (A, sympy.exp(-X), 0, abs(A) * sympy.oo), (sympy.Function("f")(A), X * A, 0, 1),
                (sympy.Piecewise((A, A > 0), (1, True)), X * A, 0, 1)):
            with self.subTest(line=line):
                self.assertEqual(areas.bears_out(found, sympy.Integral(line, (X, low, high)), {}), areas.UNTOLD)

    def test_a_place_that_is_read_off_the_line_is_put_between_the_ends(self):
        # Each has a pole there for some a, and is given a finite number by what is right for every other.
        for found, line, low, high in (
                (sympy.log(1 + A) - sympy.log(A), 1 / (X + A), 0, 1), (1 / (1 - A), (1 - A * X) ** -2, 0, 1),
                (1 / (100 - A) - 1 / (103 - A), (X - A) ** -2, 100, 103), (1 / A, sympy.exp(-A * X), 0, sympy.oo),
                (A / (1 - A), A / (1 - A * X) ** 2, 0, 1), (B / (1 - A * B), (1 - A * X) ** -2, 0, B),
                (B / A, B / X ** 2, A, sympy.oo)):
            with self.subTest(line=line):
                self.assertEqual(areas.bears_out(found, sympy.Integral(line, (X, low, high)), {}), areas.PARTLY)
        # An answer that has πi/a over where a is above 1 is not the integral there.
        found = sympy.log((A - 1) ** 2) - 2 - 2 * sympy.log(A - 1) / A + 2 * sympy.I * sympy.pi / A
        self.assertEqual(areas.bears_out(found, sympy.Integral(sympy.log((1 - A * X) ** 2), (X, 0, 1)), {}), areas.WRONG)

    def test_a_difference_is_said_only_where_both_numbers_are_known(self):
        # At −19.5 for a the integral is 5·10⁻¹⁶⁷, and the two values of erf are 1 to 166 digits.
        found = sympy.sqrt(sympy.pi) * (sympy.erf(A) - sympy.erf(A - 5)) / 2
        line = sympy.exp(-(X - A) ** 2)
        asked = areas._Asked(found, sympy.Integral(line, (X, 0, 5)), {})
        self.assertEqual(asked.at({A: -19.5}), areas.HELD)
        self.assertEqual(asked.at({A: -60.0}), "")
        # A peak a thousandth of the range wide, between the points the parts are begun with.
        narrow = areas._Asked(sympy.erf(A) + sympy.erf(10 - A), sympy.Integral(2000 * line.subs(X, 1000 * X) / sympy.sqrt(sympy.pi),
                                                                         (X, 0, 10)), {})
        self.assertEqual(narrow.at({A: 3777.0}), areas.WRONG)
        self.assertEqual(areas._Asked(2 * sympy.S.One, narrow_line(), {}).at({A: 3.777}), areas.HELD)
        # A line whose doubles are not its values: (1 + x) less 1 is 0 where x is under 10⁻¹⁶.
        lost = sympy.Integral(sympy.exp(X + A) * sympy.exp(-A), (X, 0, 1))
        self.assertEqual(areas._Asked(sympy.S.One, lost, {}).at({A: 1.0}), areas.WRONG)

    def test_a_line_and_an_answer_with_no_edge_are_asked_nothing(self):
        for found, line, high, is_so in (
                (A / 3 + B, A * X ** 2 + B, 1, True), ((1 - sympy.exp(-A)) / A, sympy.exp(-A * X), 1, True),
                (abs(A) / 2, A * X, 1, False), (A ** 2 / 2, X, abs(A), False), (sympy.pi / (2 * A), 1 / (X ** 2 + A ** 2), sympy.oo, False),
                (1 / (1 - A), (1 - A * X) ** -2, 1, False)):
            with self.subTest(line=line):
                self.assertIs(areas.is_so_for_all(found, sympy.Integral(line, (X, 0, high))), is_so)
        with patch.attribute(areas, "bears_out", None):
            self.assertEqual(reply(["integral", ["mul", "a", ["pow", "x", 2]], "x", 0, 1])["checked"], "no")

    def test_a_line_that_divides_or_runs_to_infinity_is_asked_though_its_answer_has_no_edge(self):
        # Each is so for a above 0 alone.
        for found, line in ((sympy.pi / (2 * A), 1 / (X ** 2 + A ** 2)),
                            (sympy.pi / (4 * A ** 3), 1 / (X ** 2 + A ** 2) ** 2)):
            with self.subTest(line=line):
                self.assertEqual(areas.bears_out(found, sympy.Integral(line, (X, 0, sympy.oo)), {}), areas.WRONG)
                self.assertEqual(areas.bears_out(found.subs(A, abs(A)), sympy.Integral(line, (X, 0, sympy.oo)), {}), areas.HELD)

    def test_a_name_an_outer_template_runs_over_is_between_its_ends(self):
        inner = sympy.Integral(X * Y * A, (X, 0, 1))
        for whole, gives in (
                (sympy.Integral(inner, (Y, 2, -1)), {X: (0, 1), Y: (-1, 2)}), (sympy.Integral(inner, (Y, 0, B)), {X: (0, 1), Y: None}),
                (sympy.Integral(inner, (Y, -sympy.oo, sympy.oo)), {X: (0, 1), Y: None}), (sympy.Integral(inner, Y), {X: (0, 1)}),
                (sympy.Sum(inner, (Y, 1, sympy.oo)), {X: (0, 1), Y: (1, sympy.oo)}), (sympy.Sum(inner, (Y, 1, 3)) + Y, {X: (0, 1)}),
                (sympy.Limit(inner, Y, sympy.oo), {X: (0, 1), Y: (0, sympy.oo)}), (sympy.Limit(inner, Y, 0), {X: (0, 1), Y: None}),
                (inner + sympy.Integral(X, (X, 0, 2)), {X: None})):
            with self.subTest(whole):
                self.assertEqual(areas.ranges_in(whole), gives)


class DefiniteTests(unittest.TestCase):
    def test_an_integral_with_a_name_is_right_on_both_sides_of_0(self):
        root = ["sqrt", SQUARES]
        for line, gives in (
                (root, ["add", ["div", ["mul", ["pow", "a", 2], ["asinh", ["div", 1, ["abs", "a"]]]], 2],
                        ["div", ["sqrt", ["add", ["pow", "a", 2], 1]], 2]]),
                (["div", 1, root], ["asinh", ["div", 1, ["abs", "a"]]]),
                (["mul", "x", ["sqrt", ["add", "x", ["pow", "a", 2]]]], None),
                (["add", ["mul", "x", root], ["mul", -1, "a", "x"]], None), (["add", root, ["mul", -1, "a", "x"]], None),
                (["mul", ["pow", "x", 2], ["sqrt", ["add", "x", "a"]]], None)):
            answer = reply(["integral", line, "x", 0, 1])
            with self.subTest(line):
                self.assertEqual(answer["checked"], "numerically")
                if gives:
                    self.assertEqual(answer["forms"][0]["expression"], gives)
            for a in (2, -2, 0.3, -0.3):
                truth = summed(line, 0, 1, {"a": a})
                with self.subTest(line, a=a):
                    if truth is not None:
                        self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {"a": a}) - truth), 0, 5)

    def test_one_right_on_one_side_alone_and_mended_by_neither_way_is_not_given(self):
        with patch.attribute(templates, "_others", lambda *_: iter(())):
            self.assertEqual(reply(["integral", ["sqrt", SQUARES], "x", 0, 1]), {"version": 6, "failed": "check-failed"})
        # Its sinh⁻¹(3/√a) has no value like it where a is below 0, and the line is real there down to −1. So it is
        # the logarithm that an antiderivative of real names has.
        line = ["sqrt", ["add", ["pow", "x", 2], "a"]]
        found = reply(["integral", line, "x", 1, 3])
        self.assertEqual(found["checked"], "numerically")
        for a in (2, 0.3, -0.3, -0.9):
            with self.subTest(a=a):
                self.assertAlmostEqual(value(found["forms"][0]["expression"], {"a": a}), summed(line, 1, 3, {"a": a}), 5)
        line = ["div", ["pow", "x", 3], ["add", ["mul", "a", ["pow", "x", 2]], "b"]]
        found = reply(["integral", line, "x", 0, "a"])
        self.assertEqual(found["only-where"], [["gt", ["mul", "b", ["add", ["pow", "a", 3], "b"]], 0]])
        for names in ({"a": 2, "b": 3}, {"a": -1, "b": 4}, {"a": -2, "b": -1}):
            with self.subTest(names):
                self.assertAlmostEqual(value(found["forms"][0]["expression"], names), summed(line, 0, names["a"], names), 5)

    def test_one_mended_has_no_integral_left_undone_in_it(self):
        # SymPy does not do it with x − a multiplied out.
        apart = ["add", "x", ["mul", -1, "a"]]
        answer = reply(["integral", ["div", "a", ["mul", apart, ["sqrt", ["add", ["pow", apart, 2], 1]]]], "x", 0, 1])
        self.assertNotIn("integral", json.dumps(answer))
        undone = sympy.Integral(1 / sympy.sqrt(X ** 2 + A ** 2), (X, 0, 1))
        with patch.attribute(templates, "_others", lambda *_: iter((undone, sympy.nan))):
            self.assertEqual(reply(["integral", ["div", 1, ["sqrt", SQUARES]], "x", 0, 1]), {"version": 6, "failed": "check-failed"})

    def test_a_logarithm_in_the_answer_is_of_a_size_where_the_line_is_real_and_it_would_not_be(self):
        # x² + 2ax + a² is 0 between the ends where a is from −3 to 0.
        line = ["mul", "x", ["ln", ["add", ["pow", "x", 2], ["mul", 2, "a", "x"], ["pow", "a", 2]]]]
        found = reply(["integral", line, "x", 0, 3])["forms"][0]["expression"]
        # Of x·ln((x − 1)²), (x² − 1)·ln|x − 1| − x²/2 − x is an antiderivative.
        for a, wanted in ((2, summed(line, 0, 3, {"a": 2})), (-5, summed(line, 0, 3, {"a": -5})),
                          (-1, 8 * float(sympy.log(2)) - 7.5)):
            with self.subTest(a=a):
                self.assertAlmostEqual(abs(value(found, {"a": a}) - wanted), 0, 5)

    def test_what_is_left_of_i_in_an_answer_is_not_in_the_integral_of_a_line_that_is_real(self):
        # SymPy's has −iπa in it.
        line = ["ln", ["add", "a", ["mul", -1, "x"]]]
        found = reply(["integral", line, "x", "a", "b"])
        self.assertEqual(found["checked"], "numerically")
        for a, b in ((2, 1), (2, -3), (-1, -2)):
            with self.subTest(a=a, b=b):
                # With t for a − x it is minus that of ln t from 0 to a − b.
                self.assertAlmostEqual(value(found["forms"][0]["expression"], {"a": a, "b": b}),
                                       (a - b) * (1 - float(sympy.log(a - b))), 9)

    def test_an_antiderivative_held_to_its_line_is_worked_out_between_the_ends(self):
        cubed = ["mul", ["pow", "x", 3], ["sqrt", ["add", "x", "a"]]]
        found = reply(["integral", cubed, "x", 1, 4])["forms"][0]["expression"]
        for a in (2, -0.4, -0.9):
            with self.subTest(a=a):
                self.assertAlmostEqual(abs(value(found, {"a": a}) / summed(cubed, 1, 4, {"a": a}) - 1), 0, 5)

    def test_a_density_away_from_0_is_given(self):
        def curve(mean, width):
            over = ["pow", ["add", "x", ["mul", -1, mean]], 2]
            return ["exp", ["mul", -1, ["div", over, ["mul", 2, ["pow", width, 2]]]]]
        for line, low, high, at in (
                (["div", curve("a", 1), ["sqrt", ["mul", 2, ["constant", "pi"]]]], 0, 10, {"a": 4.0}),
                (["div", curve("a", 15), ["mul", 15, ["sqrt", ["mul", 2, ["constant", "pi"]]]]], 85, 115, {"a": 100.0}),
                (["exp", ["mul", -1, ["div", ["pow", "x", 2], ["pow", "a", 2]]]], 1, 2, {"a": 1.5}),
                (["mul", ["sqrt", "x"], ["exp", ["mul", -1, "a", "x"]]], 50, 100, {"a": 0.03}),
                (curve("a", "b"), 100, 120, {"a": 105.0, "b": 9.0})):
            answer = reply(["integral", line, "x", low, high])
            with self.subTest(line):
                self.assertEqual(answer["checked"], "numerically")
                found = sympy.N(build.build(coding.structure(answer["forms"][0]["expression"])), 20, subs=at)
                self.assertAlmostEqual(float(found) / summed(line, low, high, at), 1, 6)

    def test_a_line_is_checked_no_further_than_each_integral_in_it(self):
        told, untold = ["integral", ["mul", ["sqrt", "a"], "x"], "x", 0, 1], ["integral", UNTOLD, "x", 0, ["constant", "infinity"]]
        plain = ["integral", "x", "x"]
        for line, checked in ((told, "numerically"), (untold, "no"), (["add", told, untold], "no"), (["add", plain, untold], "no"),
                              (["add", plain, told], "numerically"), (["add", plain, ["integral", ["mul", "a", "x"], "x", 0, 1]], "symbolically")):
            with self.subTest(line):
                self.assertEqual(reply(line)["checked"], checked)
        # An antiderivative worked out by Integrate, and a solution put back into its equation, have checks of their own.
        inner = ["integral", ["div", 1, ["add", "x", "y"]], "x", 0, 1]
        for line in (inner, ["integral", inner, "y"]):
            self.assertEqual(reply(line, "integrate", '"y"')["checked"], "numerically")
        self.assertEqual(reply(["integral", ["mul", "y", untold], "y"], "integrate", '"y"')["checked"], "symbolically")
        self.assertEqual(reply(["integral", ["mul", "y", untold], "y"])["checked"], "no")
        self.assertEqual(reply(["eq", untold, 1], "solve", '"a"')["checked"], "symbolically")

    def test_what_is_not_told_says_it_was_not_checked(self):
        # The numbers of one that swings all the way to ∞ do not settle.
        self.assertEqual(reply(["integral", UNTOLD, "x", 0, ["constant", "infinity"]])["checked"], "no")
        self.assertEqual(reply(["integral", ["pow", "x", "a"], "x", 0, 1]), {"version": 6, "failed": "could-not-do-this"})

    def test_one_with_no_name_is_the_lines_or_is_not_given(self):
        over = ["div", ["ln", "x"], ["add", "x", 5]]
        # By Gauss's rule on parts that halve towards 0.
        for line, wanted in ((over, 0.2931103179), (["add", over, ["exp", ["mul", -1, "x"]]], 1.286372371)):
            answer = reply(["integral", line, "x", 0, 5])
            with self.subTest(line):
                self.assertEqual(answer["checked"], "no")
                self.assertAlmostEqual(complex(build.build(answer["forms"][0]["expression"])), wanted, 8)
        with patch.attribute(templates, "_others", lambda *_: iter(())):
            answer = reply(["integral", over, "x", 0, 5])
            # What is not the line's is not given, and the decimal of the integral is.
            self.assertEqual((answer["forms"][0]["approximate"], answer["checked"]), (True, "numerically"))
            self.assertAlmostEqual(complex(build.build(answer["forms"][0]["expression"])), 0.2931103179, 9)

    def test_one_with_no_name_that_is_right_or_not_told_is_given_as_it_was(self):
        infinity = ["constant", "infinity"]
        for line, low, high, wanted in (
                (["sqrt", "x"], 0, 1, ["div", 2, 3]), (["ln", "x"], 0, 1, -1), (["root", "x", 3], -8, 0, -12),
                (["div", 1, ["sqrt", "x"]], 0, 1, 2), (["div", ["sin", "x"], "x"], 0, infinity, ["div", ["constant", "pi"], 2]),
                (["sqrt", "x"], -1, 0, ["div", ["mul", 2, ["constant", "i"]], 3])):
            with self.subTest(line):
                self.assertEqual(reply(["integral", line, "x", low, high]), {
                    "version": 6, "checked": "no", "forms": [{"expression": wanted, "approximate": False}]})
        # What it is beside says how the whole was checked, as it did.
        both = ["add", ["integral", ["sqrt", "x"], "x", 0, 1], ["integral", "x", "x"]]
        self.assertEqual(reply(both)["checked"], "symbolically")

    def test_an_integral_inside_another_is_held_where_the_outer_one_runs(self):
        # Right for y from 0 to 1 as SymPy has it, and not from −1 to 1, where it gave 0.89.
        inner = ["integral", ["mul", "x", ["sqrt", ["add", "x", ["pow", "y", 2]]]], "x", 0, 1]
        half = reply(["integral", inner, "y", 0, 1])
        self.assertEqual(half["checked"], "no")
        whole = reply(["integral", inner, "y", -1, 1])
        for answer, wanted in ((half, 0.489896), (whole, 0.979792)):
            with self.subTest(wanted):
                self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {}) - wanted), 0, 5)

    def test_integrals_drawn_at_random_are_right_on_both_sides_of_0_wherever_the_line_is_real(self):
        draw, answered = Draws(529), 0
        for _ in range(40):
            under = draw.choice([SQUARES, ["add", "x", "a"], ["add", "x", ["pow", "a", 2]], ["add", ["mul", "a", "x"], 1],
                                 ["add", ["mul", ["pow", "a", 2], ["pow", "x", 2]], 1], ["mul", "a", "x"]])
            line = draw.choice([["sqrt", under], ["div", 1, ["sqrt", under]], ["mul", "x", ["sqrt", under]],
                                ["mul", ["abs", "a"], "x"], ["ln", under]])
            line = draw.choice([line, line, ["add", line, ["mul", "a", "x"]]])
            low, high = draw.choice([(1, 2), (1, 3), (-2, -1)])
            answer = reply(["integral", line, "x", low, high])
            answered += "failed" not in answer
            for a in (0.7, -0.7, 2.3, -2.3) if "failed" not in answer else ():
                truth = summed(line, low, high, {"a": a})
                if truth is not None:
                    with self.subTest(line, a=a, ends=(low, high)):
                        found = value(answer["forms"][0]["expression"], {"a": a})
                        self.assertAlmostEqual(abs(found - truth) / max(1, abs(truth)), 0, 4)
        self.assertGreater(answered, 30)


if __name__ == "__main__":
    unittest.main()
