"""An integral whose antiderivative jumps between the ends: what it is held to, at which numbers for its letters, and what
a request then gives, held to a quadrature of these tests' own."""

import unittest

import sympy

from bridge import areas, decide, decimals, sample, templates, write
from bridge.tests import patch
from bridge.tests.test_areas import reply
from bridge.tests.test_operations import Draws, value

P, X = sympy.symbols("p x")
PI, OO, I = sympy.pi, sympy.oo, sympy.I
FAILED = {"version": 6, "failed": "check-failed"}
UNDER = ["add", "p", ["mul", -1, "x"]]


def integral(line, low, high):
    return reply(["integral", line, "x", low, high])


def summed(line, low, high, at=None, breaks=()):
    """The integral of a structure in x, real or not, from one number to another: by the rule of three points of Gauss on
    parts that halve towards each end and each of `breaks`, by Python's own numbers and none of the bridge."""
    ends, total = [low, *sorted(place for place in breaks if low < place < high), high], 0
    for first, last in zip(ends, ends[1:]):
        half = (last - first) / 2
        for end, way in ((first, half), (last, -half)):
            for count in range(48):
                start, step = 0.5 ** (count + 1), 0.5 ** (count + 1) / 4
                for part in range(4):
                    for where, weight in ((-0.6 ** 0.5, 5), (0, 8), (0.6 ** 0.5, 5)):
                        along = start + (part + (1 + where) / 2) * step
                        total += value(line, {**(at or {}), "x": end + along * way}) * weight / 18 * step * abs(way)
    return total


def roots(p):
    """Where x² + p·x + 5 is 0."""
    half = complex(p * p / 4 - 5) ** 0.5
    return -p / 2 - half, -p / 2 + half


def written(line):
    """A line of SymPy's as a structure, which a request holds."""
    return write.write(sympy.sympify(line))


def is_told(found, line, low, high, asked=()):
    return areas.bears_out(sympy.sympify(found), sympy.Integral(line, (X, low, high)),
                           {name: (-OO, OO) for name in sympy.sympify(line).free_symbols | sympy.sympify(high).free_symbols
                            if name != X}, asked)


class HeldTests(unittest.TestCase):
    def test_what_is_not_real_is_held_to_the_integral_along_the_real_numbers(self):
        half = sympy.S.Half
        for line, low, high, right, wrong in (
                (sympy.sqrt(6 - 5 * X), 1, 2, (2 + 16 * I) / 15, (-2 + 16 * I) / 15),
                (sympy.log(X), -1, 1, -2 + I * PI, -2 - I * PI), (1 / (X + I), -1, 1, -I * PI / 2, I * PI / 2),
                (sympy.exp(I * X), 0, PI, 2 * I, -2 * I), (sympy.exp(-X ** 2 + I * X), -OO, OO, sympy.sqrt(PI) * sympy.exp(-half / 2), 1),
                (sympy.asin(X), 1, 2, None, 0)):
            with self.subTest(line):
                if right is not None:
                    self.assertEqual(is_told(right, line, low, high), areas.HELD)
                self.assertEqual(is_told(wrong, line, low, high), areas.WRONG)

    def test_one_far_smaller_than_its_line_is_held_closer(self):
        line = sympy.exp(2 * I * PI * X) + sympy.Rational(1, 10 ** 7)
        self.assertEqual(is_told(sympy.Rational(1, 10 ** 7), line, 0, 1), areas.HELD)
        self.assertEqual(is_told(0, line, 0, 1), areas.WRONG)

    def test_a_number_that_nothing_shows_is_not_given_where_the_line_is_not_real(self):
        def never_settles(line, start, end, *_, **__):
            line((start + end) / 3 - 0.5)
            raise areas.Untold

        with patch.attribute(areas, "area", never_settles):
            self.assertEqual(is_told(-2 + I * PI, sympy.log(X), -1, 1), areas.WRONG)
            self.assertEqual(is_told(1, 2 * X, 0, 1), areas.UNTOLD)

    def test_a_letter_is_tried_near_each_side_of_all_that_parts_its_values_and_past_the_outermost(self):
        for line, low, high, apart in ((sympy.log((X + 1) / (X - 5)), 0, P, (-1, 0, 5)), (sympy.log(5 - X), 1, P, (5,)),
                                       (sympy.log(X ** 2 - 1), 0, P, (-1, 0, 1)), (sympy.log(X ** 2 + P * X + 5), 0, 4, (-5.25, -4.4721, 4.4721)),
                                       (1 / (P - X), 1, 3, (1, 3))):
            integral = areas._Asked(sympy.S.Zero, sympy.Integral(line, (X, low, high)), {P: (-OO, OO)})
            # A letter is on one side of 0 at a time.
            tried = [float(number) for side in areas.SIDES.values() for number in integral._in_each_stretch(P, {P: 0}, *side)]
            edges = sorted({-float("inf"), 0, *apart, float("inf")})
            for one, other in zip(edges, edges[1:]):
                with self.subTest(line, stretch=(one, other)):
                    within = [number for number in tried if one < number < other]
                    self.assertTrue(within)
                    for end in (one, other):
                        if abs(end) < 9 and other - one < 99:
                            self.assertLess(min(abs(number - end) for number in within), 0.1 * (other - one))

    def test_a_statement_of_what_has_no_value_does_not_hold(self):
        asked = decide.Asked(sympy.log(P), "gt", sympy.S.Zero)
        self.assertFalse(areas.is_met(asked, {P: sympy.S.Zero}))
        with patch.attribute(areas.sympy, "N", raising(ValueError)):
            self.assertFalse(areas.is_met(asked, {P: sympy.S.One}))


def raising(error):
    def raises(*_, **__):
        raise error("not told")
    return raises


class ComplexTests(unittest.TestCase):
    def test_a_line_worked_out_in_complex_doubles_is_what_sympy_makes_of_it(self):
        inverses = (sympy.asin, sympy.acos, sympy.atan, sympy.asinh, sympy.acosh, sympy.atanh)
        waves = (sympy.sin, sympy.cos, sympy.tan, sympy.sinh, sympy.cosh, sympy.tanh)
        for function in (*inverses, *waves, sympy.log, sympy.exp, sympy.sqrt, sympy.erf, abs, lambda z: z ** sympy.Rational(-3, 4)):
            for rest in (0, 2 * I, -I / 3):
                line = function(X + rest)
                made = sample.function(written(line), "x", {}, tables=sample.COMPLEX)
                for at in (-2.6, -0.7, 0.4, 3.1):
                    with self.subTest(line, at=at):
                        wanted = complex(sympy.N(line.subs(X, sympy.Rational(at))))
                        self.assertAlmostEqual(abs(complex(made(at)) - wanted) / (1 + abs(wanted)), 0, 9)


class ReplyTests(unittest.TestCase):
    def test_one_of_a_line_that_is_not_real_all_the_way_is_the_integral(self):
        pi, e = ["constant", "pi"], ["constant", "e"]
        for line, low, high, breaks in (
                (["mul", ["add", 7, ["mul", -3, "x"]], ["sqrt", ["add", 6, ["mul", -5, "x"]]]], 1, e, [1.2]),
                (["mul", ["add", 8, ["mul", -4, "x"]], ["sqrt", ["add", 6, ["mul", -3, "x"]]]], 1, 4, [2]),
                (["sin", ["ln", "x"]], -1, 1, [0]), (["mul", ["sqrt", "x"], ["ln", "x"]], -2, 1, [0]),
                (["mul", ["sqrt", "x"], ["ln", "x"]], -2, 0, []),
                (["div", "x", ["sqrt", ["add", ["mul", -4, "x"], -2]]], -1, 1, [-0.5]), (["ln", "x"], -1, 1, [0]),
                (["pow", ["ln", "x"], 2], -1, 2, [0]), (["ln", ["add", "x", -5]], 2, 1, []),
                (["mul", ["add", ["mul", 2, "x"], -7], ["sqrt", ["add", 6, ["mul", -2, "x"]]]], 1, pi, [3])):
            with self.subTest(line):
                answer = integral(line, low, high)
                ends = [value(end, {}).real if isinstance(end, list) else end for end in (low, high)]
                wanted = summed(line, *ends, breaks=breaks) if ends[0] < ends[1] else -summed(line, *ends[::-1], breaks=breaks)
                self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {}) - wanted), 0, 6)

    def test_one_whose_simpler_writing_is_another_number_is_the_integral(self):
        line, e = ["ln", ["add", ["pow", "x", 2], -1]], ["constant", "e"]
        for low, high, half_turns in ((0, e, 1), (["mul", -1, e], 2, 2)):
            with self.subTest(low):
                ends = [value(end, {}).real if isinstance(end, list) else end for end in (low, high)]
                self.assertAlmostEqual(summed(line, *ends, breaks=(-1, 1)).imag, half_turns * float(PI), 6)
                given = value(integral(line, low, high)["forms"][0]["expression"], {})
                self.assertAlmostEqual(abs(given - summed(line, *ends, breaks=(-1, 1))), 0, 6)
        # Its real part is a 0 that decimals do not show to be one.
        e = sympy.E
        apart = -e * sympy.log(e ** 2 - 1) - sympy.log(1 + e) + sympy.log(e - 1) \
            + sympy.log((-1) ** e * (1 - e ** 2) ** e / sympy.tanh(sympy.S.Half))
        self.assertTrue(decimals.is_shown_not_zero(apart))
        self.assertFalse(decimals.is_shown_not_zero(sympy.re(apart)))

    def test_what_is_not_real_is_kept_where_it_is_small_beside_the_rest(self):
        for line, low, high, breaks in (
                (["add", ["sqrt", ["add", ["mul", 2, ["pow", "x", 2]], ["mul", -2, "x"], -9]],
                  ["mul", -1, ["add", "x", 9], ["pow", ["add", 1, ["mul", -5, "x"]], 5]]], 0, ["constant", "pi"], [0.5 + 19 ** 0.5 / 2]),
                (["add", ["mul", 7000000, ["pow", "x", 2]], ["ln", ["add", 6, ["mul", -3, "x"]]]], 2, 4, [])):
            answer = integral(line, low, high)
            if "failed" not in answer:
                with self.subTest(line):
                    wanted = summed(line, low, float(PI) if isinstance(high, list) else high, breaks=breaks).imag
                    self.assertGreater(wanted, 6)
                    self.assertAlmostEqual(value(answer["forms"][0]["expression"], {}).imag, wanted, 5)

    def test_one_that_nothing_shows_is_refused(self):
        self.assertEqual(integral(["ln", ["ln", "x"]], -3, 1), FAILED)

    def test_one_that_no_point_shows_is_refused_with_a_letter_too(self):
        # It has a pole at 2, which is not looked for in a line with i in it.
        line = ["add", ["ln", ["add", 1, ["mul", ["constant", "i"], "p", "x"]]], ["div", 1, ["add", ["mul", 2, "x"], -4]]]
        self.assertEqual(integral(line, 0, 3), FAILED)

    def test_one_wrong_only_where_two_letters_are_each_in_one_stretch_is_not_given(self):
        # SymPy's is wrong for an a just past π and a b between −π and −2, and nowhere that either is tried by itself.
        line = ["ln", ["div", ["add", "a", ["mul", -1, "x"]], ["add", "x", "b"]]]
        answer = integral(line, 2, ["constant", "pi"])
        if "failed" not in answer:
            wanted = summed(line, 2, float(PI), {"a": 3.276, "b": -3.0}, (3.0,))
            self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {"a": 3.276, "b": -3.0}) - wanted), 0, 4)

    def test_one_that_sympy_gives_with_no_writing_is_had_by_another_antiderivative(self):
        line = ["mul", ["add", "x", ["mul", -1, "p"]], ["sqrt", ["add", ["mul", 4, "x"], -2]]]
        answer = integral(line, -5, ["div", 1, 2])
        for p in (-3.3, 2.1):
            wanted = summed(line, -5, 0.5, {"p": p}, (0.5,))
            self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {"p": p}) - wanted), 0, 5)

    def test_one_of_a_line_with_i_in_it_is_the_integral(self):
        i, over = ["constant", "i"], ["constant", "infinity"]
        for line, low, high in ((["mul", "x", ["exp", ["mul", i, "x"]]], 0, 4), (["sqrt", ["add", 1, ["mul", i, "x"]]], -2, 1),
                                (["div", 1, ["add", ["pow", "x", 2], i]], 0, 2)):
            with self.subTest(line):
                answer = integral(line, low, high)
                self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {}) - summed(line, low, high)), 0, 6)
        # What these come to has erf of what is not real in it.
        for line in (["exp", ["mul", i, ["pow", "x", 2]]], ["mul", ["sqrt", "x"], ["exp", ["mul", i, "x"]]]):
            self.assertIn("forms", integral(line, 0, 1))
        whole = integral(["exp", ["add", ["mul", -1, ["pow", "x", 2]], ["mul", i, "x"]]], ["mul", -1, over], over)
        self.assertAlmostEqual(abs(value(whole["forms"][0]["expression"], {}) - float(sympy.sqrt(PI) * sympy.exp(-sympy.Rational(1, 4)))), 0, 9)

    def test_one_to_a_letter_is_right_on_every_stretch_of_it_or_says_which_or_is_refused(self):
        for line, low, high, others, places in (
                (["ln", ["div", ["add", "x", 1], ["add", "x", -5]]], 0, "p", {}, (-1, 0, 5)), (["ln", ["add", 5, ["mul", -1, "x"]]], 1, "p", {}, (5,)),
                (["ln", ["add", ["pow", "x", 2], -1]], 0, "p", {}, (-1, 1)), (["ln", ["add", ["pow", "x", 2], ["mul", "p", "x"], 5]], 0, 4, {}, ()),
                (["div", 1, ["add", "p", ["mul", -1, "x"], ["mul", ["constant", "i"], "a"]]], 1, 3, {"a": -0.7}, ())):
            answer = integral(line, low, high)
            if "failed" in answer:
                continue
            for p in (-6.1, -4.9, -1.3, -0.4, 0.6, 1.4, 2.2, 4.8, 5.3, 9.7):
                numbers = {"p": p, **others}
                said = [value(one, numbers).real for _, one, _ in answer.get("only-where", ())]
                if any(one <= 0 for one in said):
                    continue
                with self.subTest(line, p=p):
                    end = p if high == "p" else high
                    crossed = (*places, *(root.real for root in roots(p) if abs(root.imag) < 1e-9)) if low == 0 and high == 4 else places
                    wanted = summed(line, min(low, end), max(low, end), numbers, crossed) * (1 if low < end else -1)
                    self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], numbers) - wanted), 0, 4)

    def test_one_that_holds_for_some_values_and_cannot_say_which_is_refused(self):
        with patch.attribute(templates.pieces, "said", lambda asked: ["p"] if asked else []):
            self.assertEqual(integral(["mul", ["sqrt", ["add", ["pow", "x", 2], "p"]], "x"], -3, -2).get("only-where"), None)
            with patch.attribute(templates, "_others", lambda *_: iter(())):
                self.assertEqual(integral(["ln", UNDER], 1, 3), FAILED)

    def test_one_with_a_letter_is_right_on_both_sides_of_each_end_or_says_where_it_is(self):
        for line, low, high in ((["ln", UNDER], 1, 3), (["mul", "x", ["sqrt", ["add", "x", "p"]]], 0, 3),
                                (["div", "x", ["sqrt", ["add", "x", "p"]]], 0, 2), (["sqrt", UNDER], 0, 2),
                                (["ln", ["add", "x", "p"]], 0, 1), (["mul", "p", ["sin", ["ln", "x"]]], -1, 1),
                                (["mul", "p", ["sqrt", "x"]], -1, 1),
                                # Right for p below −1 and above 0, and minus the integral between them.
                                (["div", ["pow", "x", 2], ["sqrt", ["add", "x", "p"]]], -3, 1)):
            answer = integral(line, low, high)
            with self.subTest(line):
                self.assertEqual((answer["checked"], "only-where" in answer), ("numerically", False))
            for p in (-4.3, -1.7, -0.4, 0.3, 1.6, 2.4, 5.2):
                with self.subTest(line, p=p):
                    wanted = summed(line, low, high, {"p": p}, (0, p, -p))
                    self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {"p": p}) - wanted), 0, 5)

    def test_one_that_no_other_antiderivative_mends_says_for_which_letters_it_is_right(self):
        with patch.attribute(templates, "_others", lambda *_: iter(())):
            answer = integral(["ln", UNDER], 1, 3)
        self.assertEqual(answer["only-where"], [["gt", ["mul", ["add", "p", -3], ["add", "p", -1]], 0]])
        for p in (-2.3, 0.4, 3.7, 9.1):
            with self.subTest(p):
                wanted = summed(["ln", UNDER], 1, 3, {"p": p})
                self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {"p": p}) - wanted), 0, 6)

    def test_one_that_simplify_makes_another_number_of_is_the_integral(self):
        # −cosh π/2 − 1/2 + i·sinh π/2, of which SymPy's simplify makes √2·i·sinh(5π/4)/2 − 1/2.
        line = ["mul", ["exp", "x"], ["exp", ["mul", ["constant", "i"], "x"]]]
        given = value(integral(line, 0, ["constant", "pi"])["forms"][0]["expression"], {})
        self.assertAlmostEqual(abs(given - summed(line, 0, float(PI))), 0, 6)

    def test_those_drawn_at_random_are_the_integral_or_are_refused(self):
        draw, answered = Draws(636), 0
        for _ in range(40):
            slope, height, low = draw.choice([-3, -2, -1, 1, 2]), draw.choice([-4, -1, 1, 3, 5]), draw.choice([-2, -1, 0, 1])
            under = ["add", ["mul", slope, "x"], height]
            line = [draw.choice(["sqrt", "ln"]), under]
            line = draw.choice([line, ["mul", ["add", "x", draw.choice([-2, 1, 3])], line], ["add", line, ["cos", "x"]]])
            high = low + draw.choice([1, 2, 4])
            answer = integral(line, low, high)
            answered += "failed" not in answer
            if "failed" not in answer:
                with self.subTest(line, ends=(low, high)):
                    wanted = summed(line, low, high, breaks=(-height / slope,))
                    self.assertAlmostEqual(abs(value(answer["forms"][0]["expression"], {}) - wanted), 0, 6)
        self.assertGreater(answered, 36)


if __name__ == "__main__":
    unittest.main()
