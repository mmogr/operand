"""An integral over a pole, or one whose line is too large far off, has no value: it is said not to converge where that is
shown whatever the letters are, and with letters that settle it the answer says where it holds. ∞ is no part of one."""

import json
import unittest

import sympy

from bridge import areas, decide, poles, rows, templates
from bridge.tests import patch
from bridge.tests.test_areas import reply, summed
from bridge.tests.test_operations import Draws, value

A, B, X, N = sympy.symbols("a b x n")
OO, HALF = sympy.oo, sympy.S.Half
INFINITY = ["constant", "infinity"]
NONE, FAILED = {"version": 6, "failed": "does-not-converge"}, {"version": 6, "failed": "check-failed"}
APART = ["add", "x", ["mul", -1, "a"]]
SQUARE = ["pow", "x", 2]


def integral(line, low, high):
    return reply(["integral", line, "x", low, high])


def asks(line, low, high, variable=X):
    """What a line asks of its letters, as pairs of each statement and what it is to stand to, or "none" where it has a
    pole whatever they are."""
    try:
        found = poles.asks(line, variable, sympy.S(low), sympy.S(high))
    except poles.Diverges:
        return "none"
    return found if found is None else [(one.value, one.relation, one.bound) for one in decide.joined(found)]


class ReplyTests(unittest.TestCase):
    def test_one_over_a_pole_or_too_large_far_off_does_not_converge(self):
        beside = ["add", "x", ["div", -1, 2]]
        for line, low, high in ((["div", ["cos", ["pow", beside, 2]], beside], 0, 1), (["div", 1, beside], 0, 1),
                                (["div", SQUARE, ["add", SQUARE, ["pow", "b", 2]]], 1, INFINITY),
                                (["div", ["add", ["mul", "a", "x"], "b"], ["add", SQUARE, 2]], 1, INFINITY),
                                (["div", 1, ["add", "x", ["pow", "a", 2]]], 0, INFINITY), (["pow", "x", -2], -1, 1),
                                (["add", "a", ["div", "b", SQUARE]], 1, INFINITY), (["pow", "x", -2], 0, "a"),
                                (["div", 1, ["add", ["exp", "x"], -2]], 0, 1)):
            with self.subTest(line):
                self.assertEqual(integral(line, low, high), NONE)

    def test_a_sum_to_infinity_too_large_far_off_does_not_and_infinity_is_beside_nothing(self):
        for line in (["add", ["div", "a", "n"], ["div", "b", ["pow", "n", 2]]],
                     ["div", ["add", ["mul", "a", "n"], "b"], ["add", ["pow", "n", 2], 4]],
                     ["div", ["pow", "n", 2], ["add", ["pow", "n", 2], ["pow", "b", 2]]]):
            with self.subTest(line):
                self.assertEqual(reply(["sum", line, "n", 1, INFINITY]), NONE)
        self.assertEqual(reply(["sum", ["div", "a", ["pow", "n", 2]], "n", 1, INFINITY])["forms"][0]["expression"],
                         ["div", ["mul", ["pow", ["constant", "pi"], 2], "a"], 6])
        # SymPy's own of what is not told to be too large.
        with patch.attribute(poles, "is_too_large", lambda *_: False):
            for line in (["add", ["div", "a", "n"], ["div", "b", ["pow", "n", 2]]],):
                self.assertEqual(reply(["sum", line, "n", 1, INFINITY]), FAILED)
            found = integral(["div", SQUARE, ["add", SQUARE, ["pow", "b", 2]]], 1, INFINITY)
            self.assertEqual(found, FAILED)

    def test_one_with_a_letter_says_where_it_has_no_pole(self):
        away = [["gt", ["mul", "a", ["add", "a", -10]], 0]]
        for line, low, high, asked in (
                (["pow", APART, -2], 0, 10, away), (["pow", APART, -1], 0, 10, away), (["div", 1, "x"], 1, "a", [["gt", "a", 0]]),
                (["div", 1, ["add", ["mul", "a", "x"], 3]], 0, 1, [["gt", ["add", "a", 3], 0]]),
                (["div", 1, ["add", ["exp", "x"], -2]], 0, "a", [["lt", "a", ["ln", 2]]]),
                (["pow", APART, -1], 2, INFINITY, None)):
            with self.subTest(line):
                answer = integral(line, low, high)
                if asked is None:
                    self.assertEqual(answer, NONE)
                    continue
                self.assertEqual((answer["only-where"], answer["checked"]), (asked, "numerically"))
                for at in ({"a": -1.5}, {"a": 0.5}, {"a": 14}):
                    if value(asked[0][1], at).real > 0 and asked[0][0] == "gt":
                        ends = [value(end, at).real for end in (low, high)]
                        self.assertAlmostEqual(value(answer["forms"][0]["expression"], at).real, summed(line, *ends, at), 3)
        # Put in, a number at which it holds leaves nothing to say, and one at which there is a pole has no value.
        area = ["integral", ["pow", APART, -2], "x", 0, 10]
        self.assertNotIn("only-where", reply(area, "substitute", '"a",12'))
        self.assertEqual(reply(area, "substitute", '"a",5'), NONE)

    def test_where_no_statement_says_it_the_letters_are_said(self):
        under = ["add", SQUARE, ["mul", -1, "a", "x"], 1]
        answer = integral(["div", 1, under], 0, 2)
        self.assertEqual(answer["only-where"], ["a"])
        self.assertEqual(reply(["integral", ["div", 1, under], "x", 0, 2], "substitute", '"a",3'), NONE)
        found = reply(["integral", ["div", 1, under], "x", 0, 2], "substitute", '"a",1')["forms"][0]["expression"]
        self.assertAlmostEqual(value(found, {}).real, summed(["div", 1, ["add", SQUARE, ["mul", -1, "x"], 1]], 0, 2, {}), 5)

    def test_a_0_at_an_end_of_where_a_function_is_real_is_of_half_the_order(self):
        # ∫₀¹ 1/cos⁻¹x is 1.37…, and that of its square has no value: cos⁻¹x is as √(2(1 − x)) beside 1.
        turned = ["add", ["asin", "x"], ["div", ["mul", -1, ["constant", "pi"]], 2]]
        for line, low, high in ((["div", 1, ["acos", "x"]], 0, 1), (["div", 1, ["acos", "x"]], -1, 1), (["div", 1, ["acosh", "x"]], 1, 2),
                                (["div", "x", ["acosh", "x"]], 1, 2), (["div", 1, turned], 0, 1),
                                (["div", 1, ["acos", ["add", 1, ["mul", -1, "x"]]]], 0, 1)):
            with self.subTest(line):
                self.assertNotEqual(integral(line, low, high), NONE)
        for line, low, high in ((["div", 1, ["pow", ["acos", "x"], 2]], 0, 1), (["div", 1, ["pow", ["acosh", "x"], 2]], 1, 2),
                                (["div", 1, ["acos", ["add", 1, ["mul", -1, SQUARE]]]], 0, 1), (["div", 1, ["asin", "x"]], 0, 1)):
            with self.subTest(line):
                self.assertEqual(integral(line, low, high), NONE)

    def test_one_that_converges_is_answered_as_it_was(self):
        for line, low, high, wanted in ((["div", ["sin", "x"], "x"], 0, INFINITY, ["div", ["constant", "pi"], 2]),
                                        (["div", 1, ["sqrt", "x"]], 0, 1, 2), (["div", "x", ["abs", "x"]], -1, 1, 0),
                                        (["div", ["add", SQUARE, ["div", -1, 4]], ["add", "x", ["div", -1, 2]]], 0, 1, 1),
                                        (["div", 1, SQUARE], 1, INFINITY, 1), (["ln", "x"], 0, 1, -1),
                                        (["div", 1, ["mul", "x", ["pow", ["ln", "x"], 2]]], 0, ["exp", -1], 1),
                                        (["div", ["exp", ["div", -1, "x"]], SQUARE], 0, 1, ["exp", -1])):
            with self.subTest(line):
                self.assertEqual(integral(line, low, high)["forms"][0]["expression"], wanted)

    def test_what_is_over_a_factor_and_is_0_where_that_is_leaves_no_pole(self):
        double = ["mul", 2, "x"]
        for line, low, high, at, asked in (
                (["div", APART, ["add", ["sqrt", "x"], ["mul", -1, ["sqrt", "a"]]]], "a", ["mul", 4, "a"], (0.5, 2), None),
                (["div", ["add", "x", ["mul", -1, ["pow", "a", 2]]], ["add", ["sqrt", "x"], ["mul", -1, "a"]]], 0, 4, (-3, -1, 1, 5), None),
                (["div", ["add", ["exp", double], ["mul", -1, ["pow", "a", 2]]], ["add", ["exp", "x"], ["mul", -1, "a"]]], 0, 1, (-2, 2, 9), None),
                (["div", ["add", ["pow", ["ln", "x"], 2], ["mul", -1, ["pow", "a", 2]]], ["mul", "x", ["add", ["ln", "x"], ["mul", -1, "a"]]]],
                 1, 3, (-2, 0.5, 4), None),
                (["div", ["add", ["exp", ["mul", "a", double]], -1], ["add", ["exp", ["mul", "a", "x"]], -1]], -1, 1, (-2, 1),
                 [["ne", "a", 0]])):
            with self.subTest(line):
                answer = integral(line, low, high)
                self.assertEqual(answer.get("only-where"), asked)
                for a in at:
                    ends = [value(end, {"a": a}).real for end in (low, high)]
                    self.assertAlmostEqual(value(answer["forms"][0]["expression"], {"a": a}), summed(line, *ends, {"a": a}), 3)
        # Of these no antiderivative is known.
        for under in (["add", ["exp", APART], -1], ["sinh", APART]):
            self.assertEqual(integral(["div", APART, under], ["add", "a", -1], ["add", "a", 1])["failed"], "no-antiderivative")
        # √x − a is 0 at a² for an a above 0 alone, and x − a² is there for any: there is a pole for an a from −2 to 0.
        answer = integral(["div", ["add", ["sqrt", "x"], ["mul", -1, "a"]], ["add", "x", ["mul", -1, ["pow", "a", 2]]]], 0, 4)
        self.assertEqual(answer["only-where"], [["gt", ["mul", "a", ["add", "a", 2]], 0]])
        whole = ["integral", ["div", ["add", "x", ["mul", -1, ["pow", "a", 2]]], ["add", ["sqrt", "x"], ["mul", -1, "a"]]], "x", 0, 4]
        self.assertEqual(reply(whole, "substitute", '"a",1')["forms"][0]["expression"], ["div", 28, 3])
        self.assertEqual(reply(["eq", whole, 8], "solve", '"a"')["forms"][0]["expression"], ["eq", "a", ["div", 2, 3]])

    def test_one_whose_poles_are_not_told_is_held_at_every_point_or_not_given(self):
        with patch.attribute(poles, "asks", lambda *_: None):
            self.assertEqual(integral(["pow", APART, -2], 0, 10), FAILED)
            self.assertEqual(integral(["div", 1, ["add", SQUARE, ["pow", "a", 2], 1]], 0, 1)["checked"], "numerically")
        # The one is 0 at an x from 1 to 2 where a is from −0.84 to −0.45, where what SymPy has is a real number; and
        # what it has for the other is none there.
        slope, under = ["add", "a", ["cos", "x"]], ["add", ["mul", "a", "x"], ["sin", "x"]]
        self.assertEqual(integral(["div", slope, ["pow", under, 2]], 1, 2), FAILED)
        self.assertEqual(integral(["div", slope, under], 1, 2)["checked"], "numerically")
        self.assertEqual(integral(["div", ["add", ["mul", 3, SQUARE], "a"], ["add", ["pow", "x", 3], ["mul", "a", "x"], 1]], 0, 1), FAILED)

    def test_drawn_ones_have_the_lines_area_where_they_say_they_hold_and_a_pole_elsewhere(self):
        draw = Draws(572)
        for _ in range(16):
            low = draw.choice(range(-4, 4))
            high, power, more = low + draw.choice((1, 2, 5)), draw.choice((1, 2, 3)), draw.choice((1, 2, 3, 4))
            line = draw.choice([["pow", ["add", "x", "a"], -power], ["div", "x", ["add", SQUARE, "a"]],
                                ["div", ["add", "x", more], ["add", "x", "a"]], ["div", 1, ["add", SQUARE, ["mul", -1, ["pow", "a", 2]]]]])
            answer = integral(line, low, high)
            self.assertIn("only-where", answer, json.dumps(line))
            for a in (-19.3, -2.3, -0.7, 0.6, 1.4, 17.2):
                holds = all(not isinstance(one, str) and value(["add", one[1], ["mul", -1, one[2]]], {"a": a}).real
                            * (1 if one[0] == "gt" else -1) > 0 for one in answer["only-where"])
                under = {"pow": line[1], "div": line[-1]}[line[0]]
                sides = {value(under, {"a": a, "x": low + (high - low) * place / 400}).real > 0 for place in range(401)}
                with self.subTest(line, low=low, high=high, a=a):
                    self.assertEqual(holds, len(sides) == 1)
                    if holds:
                        found, wanted = value(answer["forms"][0]["expression"], {"a": a}), summed(line, low, high, {"a": a})
                        self.assertLess(abs(found - wanted), 1e-3 * max(1, abs(wanted)))


class AskTests(unittest.TestCase):
    def test_what_a_line_asks(self):
        for line, low, high, wanted in (
                (1 / (X - A), 0, 10, [(A * (A - 10), "gt", 0)]), (1 / X, B, A, [(A * B, "gt", 0)]),
                (1 / (X ** 2 - 2), 1, A, [((-sympy.sqrt(2), "lt", A), "lt", sympy.sqrt(2))]), (1 / (X ** 2 + A), 0, 1, [(A * (A + 1), "gt", 0)]),
                (1 / (X ** 2 + A ** 2 + 1), 0, 1, []), (1 / (X - A) ** 2, A ** 2 + 1, OO, []), (1 / (A * sympy.exp(X) + 1), 0, OO, [(A * (A + 1), "gt", 0)]),
                (1 / (X * sympy.log(X)), 2, A, [(A, "gt", 1)]), (1 / (X * sympy.log(X) ** 2), 2, OO, []), (1 / (X ** 3 - A), 0, 1, [(A * (1 - A), "lt", 0)]),
                (1 / (sympy.sqrt(X) - 1), 2, A, [(A, "gt", 1)]), (X / (sympy.exp(X) - 1), -1, 1, []), (X / sympy.sin(X), 0, 1, []),
                (sympy.sin(X - A) / (X - A), 0, 1, []), ((1 - sympy.cos(X)) / X ** 2, 0, 3, []), (1 / sympy.sqrt(sympy.Abs(X - HALF)), 0, 1, []),
                (1 / (X * sympy.log(X) ** 2), 0, HALF, []), (sympy.exp(-1 / X) / X ** 2, 0, 1, []),
                (sympy.exp(1 / X) / X ** 2, -1, 0, []), (1 / (X * (1 + sympy.log(X) ** 2)), 0, A, []), (1 / (X ** 4 - A * X - 1), -1, 1, None),
                (1 / sympy.tanh(X), 1, A, [(A, "gt", 0)]), (1 / (2 * sympy.tanh(X) - 1), 1, A, [(A, "gt", sympy.atanh(HALF))]), (1 / (sympy.log(X + 3) - 1), 0, A, [(A + 3, "gt", sympy.E)]),
                (1 / (sympy.atan(X - A) - 1), 0, 1, [((sympy.atan(A) + 1) * (sympy.atan(A - 1) + 1), "gt", 0)]),
                (1 / (X * sympy.exp(X) + 1), B, A, []), (1 / (sympy.cosh(X) - 1 + A ** 2), 0, B, [(A, "ne", 0)]),
                (1 / (X - sympy.I), 0, 1, []), (1 / ((X - 1) * sympy.log(X - 1) ** 2), -1, 0, []), (1 / (sympy.exp(1 / X) - 2), -1, 1, None)):
            with self.subTest(line, low=low, high=high):
                self.assertEqual(asks(line, low, high), wanted)

    def test_a_root_in_common_is_looked_for_in_each_kind_of_factor(self):
        root, wave, three = sympy.sqrt, sympy.exp(X), sympy.Integer(3)
        cube, size = rows.OddRoot(X, three), sympy.Abs(A)
        for line, low, high, wanted in (
                ((X - A) / (sympy.exp(X - A) - 1), A - 1, A + 1, []), ((X - A) / sympy.sinh(X - A), A - 1, A + 1, []),
                ((X - A) / (cube - rows.OddRoot(A, three)), 0, 1, []), ((X - root(A)) / (X ** 2 - A), 0, 1, None),
                ((X ** 2 - A) / (X - root(A)), 0, 1, []), ((X ** 2 - A ** 2) / (X - size), 0, 1, []), ((X - size) / (X - A), -1, 1, None),
                ((X - A) / (wave - A), 0, 1, [((sympy.E - A) * (1 - A), "gt", 0)]),
                ((X ** 2 - A) / (wave - X - A), 1, 2, None), ((wave ** 2 - A ** 2) / (X * wave - A * X), 1, 2, []),
                ((sympy.exp(A * X) - 1) / X, -1, 1, []), ((wave ** 2 - A ** 2) / (wave - A - 1), 0, 1, [(A * (sympy.E - 1 - A), "lt", 0)]), ((X - sympy.sin(A)) / (X ** 2 - 1 + sympy.cos(A) ** 2), 1, 2, [((sympy.sin(A) + 1) * (sympy.sin(A) + 2), "gt", 0)]), ((X - A) / (sympy.atan(X) - sympy.atan(A)), 0, 1, []),
                ((2 ** X - 2 ** A) / (4 ** X - 4 ** A), 0, A + 1, []), ((2 ** X - A) / (4 ** X - A ** 2), 0, 1, [((A + 1) * (A + 2), "gt", 0)]), ((X - A) / (sympy.log(X) - B), 1, 2, [(B * (sympy.log(2) - B), "lt", 0)]),
                ((sympy.sin(X) - sympy.sin(A)) / (X - A), 0, 1, []), (1 / (X - root(A)), 0, 2 * root(A), "none"),
                # An odd root is the real one, and a logarithm is of what is above 0.
                (1 / (1 + cube), 2, A, [(A, "gt", -1)]), (1 / (1 + X ** sympy.Rational(1, 3)), -2, 2, "none"),
                (1 / (X * sympy.log(A * X)), 1, 2, [(sympy.log(A) * sympy.log(2 * A), "gt", 0)]),
                # Smaller than over the factor beside it, or larger than any power of that.
                (1 / ((X - A) * sympy.log(X - A) ** 2), A, A + HALF, []), (1 / ((X + 3) * (sympy.log(X + 3) - 1) ** 2), A, 0, [(A + 3, "gt", sympy.E)]), (sympy.exp(1 / (X - A)) / (X - A) ** 2, 0, 1, [(A * (A - 1), "gt", 0)]),
                ((2 * X - 1) * sympy.exp(1 / X), -1, 1, "none"),
                # Each is a root, and one that is 0 twice at a place, or two that are 0 at one, may be a pole.
                (wave / root(wave ** 2 - 2 * A * wave + A ** 2), -1, 1, [((A - sympy.E) * (A - sympy.exp(-1)), "gt", 0)]), (sympy.cos(X) / root(1 - sympy.sin(X)), 0, 3, None),
                (1 / (root(X) * root(wave - 1)), 0, 1, None), (1 / (root(X) * root(X + X ** 2)), 0, 1, "none"), (1 / (root(X) * root(X + root(X))), 0, 1, []),
                (1 / root((X - A) * (B - X)), A, B, [])):
            with self.subTest(line, low=low, high=high):
                self.assertEqual(asks(line, low, high), wanted)

    def test_what_one_that_turns_once_asks_is_so_of_each_number(self):
        for base, low, high in ((sympy.cosh(2 * X) - A, B, 1), (X * sympy.exp(X) - A, B, 2), (sympy.exp(-(X + 1) ** 2) - A, B, 1),
                                (X ** 4 - A, -1, B), (X ** 2 - A * X + 1, 0, B)):
            asked = poles.asks(1 / base, X, sympy.S(low), sympy.S(high))
            for a in (-0.35, -2.1, 0.15, 0.6, 1.7, 3.3):
                for b in (-3.2, -0.9, 0.4, 2.6):
                    at = {A: a, B: b}
                    ends = sorted(float(sympy.S(end).subs(at)) for end in (low, high))
                    sides = {bool(base.subs(at).subs(X, ends[0] + (ends[1] - ends[0]) * place / 200) > 0) for place in range(201)}
                    with self.subTest(base, a=a, b=b):
                        self.assertEqual(all(areas.is_met(one, at) for one in asked), len(sides) == 1)

    def test_what_has_a_pole_whatever_its_letters_are(self):
        for line, low, high in ((sympy.cos((X - HALF) ** 2) / (X - HALF), 0, 1), (X / sympy.sin(X), 0, 4), (X ** -sympy.Rational(3, 2), 0, A),
                                (1 / sympy.sinh(X), 0, 1), (1 / (X - sympy.exp(-X)), 0, 1), (1 / (sympy.cosh(X) - 1), 0, 2), (1 / sympy.Abs(X), -1, 1),
                                (1 / (X ** 3 - 2), 0, 2), (1 / (sympy.cos(X ** 2) - HALF), 0, 2), (sympy.sin(X) / X ** 2, 0, 1), (1 / (X - 3), 1, OO),
                                (1 / (X ** 2 - A * X - 1), -OO, OO), (sympy.log(X + 2) / (X - HALF), 0, 1), (1 / sympy.log(X), HALF, 2),
                                (sympy.exp(1 / X) / X ** 2, -1, 1), (sympy.log(X) / X, 0, 1)):
            with self.subTest(line, low=low, high=high):
                self.assertEqual(asks(line, low, high), "none")

    def test_what_a_line_comes_to_far_off(self):
        for line, wanted in ((X ** 2 / (X ** 2 + B ** 2), (1, (0, 0))), ((A * X + B) / (X ** 2 + 2), (A, (-1, 0))), (A / X ** 2 + sympy.exp(-X), (A, (-2, 0))),
                             (sympy.sqrt(X ** 2 + 1), (1, (1, 0))), (sympy.log(X) / X, (1, (-1, 1))), (1 / (X * sympy.log(X) ** 2), (1, (-1, -2))),
                             (sympy.atan(X) / X, (sympy.pi / 2, (-1, 0))), (sympy.exp(1 / X), (1, (0, 0))), (sympy.sin(1 / X), (1, (-1, 0))),
                             (sympy.exp(-A * X), None), (sympy.sin(X) / X, None), (sympy.sqrt(X + 1) - sympy.sqrt(X), None), (sympy.gamma(X), None),
                             (sympy.acos(1 - 1 / X), (sympy.sqrt(2), (-HALF, 0))), (sympy.acosh(1 + 3 / X ** 2), (sympy.sqrt(6), (-1, 0))),
                             (sympy.asin(1 - 1 / X), (sympy.pi / 2, (0, 0))), (sympy.acos(1 + 1 / X), None), (sympy.acosh(1 - 1 / X), None),
                             (sympy.exp(-X ** 2) / X, (1, poles.UNDER)), ((-1) ** X / X, None), (2 ** X, (1, poles.PAST))):
            with self.subTest(line):
                found = poles.leading(line, X)
                self.assertEqual(found, wanted) if wanted is None else self.assertEqual((sympy.simplify(found[0] - wanted[0]), found[1]), (0, wanted[1]))

    def test_infinity_that_a_piece_names_is_not_beside_anything(self):
        whole = sympy.Piecewise((A, sympy.Ne(B, 0) & (B < OO)), (X, True))
        self.assertFalse(templates._is_beside_infinity(whole))
        self.assertTrue(templates._is_beside_infinity(sympy.Mul(OO, A, evaluate=False) + 1))


if __name__ == "__main__":
    unittest.main()
