"""An integral of a line that is real is given in a form that is real where
the line is, on both sides of 0 for each name in it, and is written with no
ⅈ: each line of a table, by its own slope and its own value at points, what
is held to be real, and what is given as it was."""

import unittest

import sympy
from sympy import I, atan, cos, log, sin, sqrt

from bridge import check, real_form, templates
from bridge.tests import patch
from bridge.tests.test_areas import SQUARES, reply, summed
from bridge.tests.test_operations import value

A, B, X = sympy.symbols("a b x")
LESS = ["add", ["pow", "a", 2], ["mul", -1, ["pow", "x", 2]]]
OVER_SQUARES = ["div", 1, SQUARES]


class RealFormTests(unittest.TestCase):
    def held(self, line, form, points):
        """Whether a form is written with no ⅈ, is real at each point, and has the line for its slope there."""
        self.assertNotIn("['constant', 'i']", str(form))
        for x, a in points:
            wanted, step = value(line, {"x": x, "a": a, "b": 0.7}), 1e-5
            beside = [value(form, {"x": x + way * step, "a": a, "b": 0.7}) for way in (1, -1)]
            with self.subTest(form, x=x, a=a):
                self.assertAlmostEqual(beside[0].imag, 0, 9)
                self.assertAlmostEqual((beside[0] - beside[1]).real / (2 * step), wanted.real, 5)

    def test_a_real_line_has_an_antiderivative_that_is_real_where_it_is(self):
        everywhere = [(x, a) for x in (0.4, -0.7, 1.9, -2.6) for a in (0.9, -1.2)]
        inside = [(x, a) for x in (0.4, -0.7) for a in (0.9, -1.2)]
        cosine, cube = ["cos", "x"], ["add", ["pow", "x", 2], "a"]
        for line, points in (
                (OVER_SQUARES, everywhere), (["div", 1, ["add", ["mul", ["pow", "a", 2], ["pow", "x", 2]], 1]], everywhere),
                (["div", 1, cosine], everywhere), (["div", 1, ["sin", "x"]], everywhere),
                (["div", 1, ["mul", 3, ["pow", cosine, 3]]], everywhere),
                (["div", 1, ["sqrt", LESS]], inside), (["sqrt", LESS], inside), (["div", ["sqrt", LESS], "x"], inside),
                (["div", 1, ["sqrt", SQUARES]], everywhere), (["ln", SQUARES], everywhere),
                (["div", 1, ["add", ["pow", "x", 4], ["pow", "a", 4]]], everywhere),
                (["div", 1, ["mul", SQUARES, ["add", ["pow", "x", 2], ["pow", "b", 2]]]], everywhere),
                (["div", ["exp", "x"], ["add", ["exp", ["mul", 2, "x"]], ["pow", "a", 2]]], everywhere),
                (["div", 1, ["sqrt", ["add", "a", ["mul", -1, ["pow", "x", 2]]]]], [(0.4, 0.9), (-0.7, 0.9)]),
                (["div", 1, ["mul", "x", ["sqrt", ["add", ["pow", "x", 2], ["mul", -1, ["pow", "a", 2]]]]]],
                 [(1.9, 0.9), (-2.6, -1.2), (2.6, -1.2)]),
                # Real for each a, and for x below 0 where a is above it.
                (["div", 1, ["sqrt", cube]], [(1.9, 0.9), (1.9, -1.2), (-2.6, 0.9)])):
            result = reply(line, "integrate", '"x"')
            self.assertIn("forms", result, line)
            self.held(line, result["forms"][0]["expression"], points)

    def test_a_root_of_what_is_never_above_0_is_no_part_of_a_real_form(self):
        everywhere = [(x, a) for x in (0.4, -0.7, 1.9, -2.6) for a in (0.9, -1.2)]
        square, more = ["pow", "x", 2], ["add", ["pow", "a", 2], 1]
        both = ["add", ["pow", "a", 2], ["pow", "b", 2]]
        for line in (["add", square, more], ["add", square, both], ["add", square, "x", more], ["add", ["mul", more, square], 1],
                     ["add", square, ["pow", "a", 4], 1], ["add", square, ["exp", "a"]], ["add", more, ["cos", "x"]],
                     ["add", square, ["pow", "a", 2], ["mul", -1, "a", "b"], ["pow", "b", 2]],
                     ["mul", ["add", square, both], ["add", square, ["pow", "b", 2]]],
                     # SymPy looked for the real roots of the two together for over a minute.
                     ["mul", ["add", ["mul", ["exp", "a"], square], 1], ["add", square, ["pow", "a", 2]]]):
            result = reply(["div", 1, line], "integrate", '"x"')
            self.held(["div", 1, line], result["forms"][0]["expression"], everywhere)
            self.assertNotIn("['div', -1", str(result))
        self.assertEqual(reply(["div", "x", ["add", ["pow", "x", 4], more]], "integrate", '"x"')["forms"][0]["expression"],
                         ["div", ["atan", ["div", square, ["sqrt", more]]], ["mul", 2, ["sqrt", more]]])
        for never in (-1 / (A ** 2 + 1), -1 / (A ** 2 + B ** 2), -abs(A), -1 / (A ** 2 - A * B + B ** 2), -sympy.exp(-A)):
            self.assertTrue(real_form.is_of_no_real_number(sqrt(never)), never)
        for some in (-1 / A, A ** 2 - 4, A * B, -A ** 2 - 3 * A * B - B ** 2, X - 5000):
            self.assertFalse(real_form.is_of_no_real_number(sqrt(some)), some)

    def test_an_answer_that_is_held_is_not_lost_to_the_search_for_a_real_one(self):
        line = ["div", 1, ["mul", ["add", SQUARES, ["pow", "b", 2]], ["add", ["pow", "x", 2], ["pow", "b", 2]]]]

        def simplified(value):
            raise AssertionError(value)
        with patch.attribute(check, "simplified_to_zero", simplified):
            # To simplify the slope of what SymPy finds took it minutes.
            for asked in (reply(["integral", line, "x", 0, 1]), reply(line, "integrate", '"x"')):
                self.assertIn("forms", asked)
                self.assertNotIn("'i'", str(asked))
        # Where no form is real, or SymPy fails as one is looked for, what was held is given.
        asked = ["integral", OVER_SQUARES, "x", 0, 1]
        with patch.attribute(real_form, "forms", lambda *_: iter(())), patch.attribute(templates, "_by_terms", lambda *_: iter(())):
            self.assertIn("'i'", str(reply(asked)))

    def test_a_sum_over_roots_that_are_real_is_as_sympy_gives_it(self):
        for line in (sympy.exp(X) / (sympy.exp(2 * X) - 2), 1 / (X * (log(X) ** 2 - 2)), sympy.exp(X) / (sympy.exp(2 * X) + sympy.exp(X) - 1)):
            found = sympy.integrate(line, X)
            self.assertTrue(found.has(sympy.RootSum))
            self.assertTrue(real_form.is_real(found, line, X), line)
        line = sympy.exp(X) / (sympy.exp(2 * X) + 2)
        self.assertIn("forms", reply(["div", ["add", "x", 1], ["add", ["pow", "x", 4], ["pow", "a", 4]]], "integrate", '"x"'))
        self.assertFalse(real_form.is_real(sympy.RootSum(8 * X ** 2 + 1, sympy.Lambda(X, X * log(sympy.exp(A) + X))), line, A))

    def test_an_answer_that_is_real_is_as_sympy_gives_it(self):
        for found, line in ((log(X - A), 1 / (X - A)), (log(X), 1 / X), (log(X - 5000), 1 / (X - 5000)),
                            ((log(X - A) - log(X + A)) / (2 * A), 1 / (X ** 2 - A ** 2)), (atan(X / A) / A, 1 / (X ** 2 + A ** 2)),
                            (log(sqrt(X) - 50), 1 / (2 * sqrt(X) * (sqrt(X) - 50))), (log(sin(X)), cos(X) / sin(X)),
                            # Of a line that is itself not real nothing is asked.
                            (I * X, sympy.S.One * I), (log(X - I), 1 / (X - I))):
            with self.subTest(found):
                self.assertTrue(real_form.is_real(found, line, X))
        logarithms = I * (log(X + I * A) - log(X - I * A)) / (2 * A)
        for found, line in ((logarithms, 1 / (X ** 2 + A ** 2)), (log(sin(X) - 1), cos(X) / (sin(X) - 1)),
                            (log(sqrt(4 - X ** 2) - 2), 1 / sqrt(4 - X ** 2))):
            with self.subTest(found):
                self.assertFalse(real_form.is_real(found, line, X))
                self.assertFalse(real_form.is_real_with(found, line, X))
        # Real for a above 0 alone, where the line is for each a.
        self.assertFalse(real_form.is_real_with(atan(X / sqrt(A)) / sqrt(A), 1 / (X ** 2 + A), X))
        self.assertTrue(real_form.is_real_with(log(X - A), 1 / (X - A), X))

    def test_an_integral_between_two_ends_is_written_with_no_i(self):
        for line, low, high in ((OVER_SQUARES, 0, 1), (["div", 1, ["add", ["mul", ["pow", "a", 2], ["pow", "x", 2]], 1]], 0, 1),
                                (["ln", SQUARES], 0, 1), (OVER_SQUARES, -1, 2),
                                (["div", 1, ["add", ["pow", "x", 4], ["pow", "a", 4]]], 0, 1)):
            result = reply(["integral", line, "x", low, high])
            self.assertEqual(result["checked"], "numerically")
            for a in (0.9, -1.2):
                found = value(result["forms"][0]["expression"], {"a": a})
                with self.subTest(line, a=a):
                    self.assertAlmostEqual(found, summed(line, low, high, {"a": a}), 5)
            self.assertNotIn("['constant', 'i']", str(result))
        for line, low, high, wanted in ((OVER_SQUARES, 0, ["constant", "infinity"], 1.5707963267948966 / 1.2),
                                        (["sqrt", LESS], 0, "a", -1.44 * 0.7853981633974483), (["div", 1, ["sqrt", LESS]], 0, 1, None)):
            result = reply(["integral", line, "x", low, high])
            found = value(result["forms"][0]["expression"], {"a": -1.2})
            self.assertAlmostEqual(found, summed(line, low, high, {"a": -1.2}) if wanted is None else wanted, 5)

    def test_what_has_no_one_form_for_both_signs_is_as_it_was(self):
        line = ["div", 1, ["add", ["pow", "x", 2], "a"]]
        under = ["sqrt", ["div", -1, "a"]]
        found = reply(line, "integrate", '"x"')["forms"][0]["expression"]
        self.assertIn(str(under), str(found))


if __name__ == "__main__":
    unittest.main()
