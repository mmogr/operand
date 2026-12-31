"""A derivative is given as it is written by hand, where that is shorter: over one bottom, with what cancels cancelled, and
with what that leaves out said."""

import unittest

import sympy

from bridge import build, lengths, tidy
from bridge.tests import patch
from bridge.tests.test_areas import reply
from bridge.tests.test_operations import Draws, slope, value

A, X = sympy.symbols("a x")
SQUARE = ["pow", "x", 2]
# Points on both sides of 0, and off the real line.
AT = ({"x": 0.37, "a": 1.9}, {"x": -1.43, "a": 0.7}, {"x": 2.6, "a": -1.1}, {"x": -0.52, "a": -2.3},
      {"x": 0.8 + 0.6j, "a": 1.2 - 0.4j})


def less(one, other):
    return ["add", one, -other if isinstance(other, int) else ["mul", -1, other]]


def given(line, name="x"):
    """The derivative of a line, and what is said of the values it leaves out."""
    answer = reply(line, "differentiate", '"%s"' % name)
    return answer["forms"][0]["expression"], answer.get("only-where", [])


def by_the_rules(line, name="x"):
    """What SymPy gives, which is what was given before."""
    with patch.attribute(tidy, "derivative", lambda found, *_: (found, [])):
        return given(line, name)[0]


def size(structure):
    return 1 + sum(map(size, structure[1:])) if isinstance(structure, list) else 1


class DerivativeTests(unittest.TestCase):
    def test_what_cancels_is_cancelled_and_the_fractions_of_one_quotient_are_over_one_bottom(self):
        up, down = ["add", "x", 1], ["add", "x", -1]
        beside = ["add", ["mul", 3, "x"], -4]
        for line, by_hand in (
                (["div", up, ["add", "x", 2]], ["div", 1, ["pow", ["add", "x", 2], 2]]),
                (["div", ["add", ["mul", 2, "x"], 1], beside], ["div", -11, ["pow", beside, 2]]),
                (["div", ["ln", "x"], "x"], ["div", less(1, ["ln", "x"]), SQUARE]),
                (["div", "x", ["add", SQUARE, 1]], ["div", less(1, SQUARE), ["pow", ["add", SQUARE, 1], 2]]),
                (["asin", ["div", "x", 2]], ["div", 1, ["sqrt", less(4, SQUARE)]]),
                (["ln", ["div", up, down]], ["div", -2, ["mul", down, up]]),
                (["div", ["sin", "x"], ["add", 1, ["cos", "x"]]], ["div", 1, ["add", ["cos", "x"], 1]]),
                (["div", "x", ["sqrt", ["add", SQUARE, 1]]], ["div", 1, ["pow", ["add", SQUARE, 1], ["div", 3, 2]]]),
                (["div", ["exp", "x"], "x"], ["div", ["mul", down, ["exp", "x"]], SQUARE]),
                # Longer as one quotient: its terms are tidied one by one, and the 4 over 2 of the first is 2.
                (["div", ["atan", ["div", "x", 2]], SQUARE],
                 ["add", ["div", 2, ["mul", SQUARE, ["add", SQUARE, 4]]],
                  ["div", ["mul", -2, ["atan", ["div", "x", 2]]], ["pow", "x", 3]]])):
            with self.subTest(line):
                self.assertEqual(given(line), (by_hand, []))

    def test_one_that_is_short_already_is_as_it_was(self):
        bracket, other = ["add", ["mul", 3, "x"], -2], ["add", "x", 1]
        for line in (["mul", "x", ["exp", "x"]], ["sqrt", ["add", SQUARE, 1]], ["tan", "x"], ["ln", ["sin", "x"]],
                     ["mul", ["pow", bracket, 4], ["pow", other, 3]], ["pow", "x", "a"], ["div", 1, ["ln", "x"]],
                     ["add", ["ln", "x"], ["div", 3, "x"], SQUARE], ["add", ["ln", "x"], ["ln", other]],
                     ["div", ["erf", "x"], "x"]):
            with self.subTest(line):
                self.assertEqual(given(line), (by_the_rules(line), []))

    def test_a_number_that_what_cancels_leaves_out_is_said_and_no_other_is(self):
        over = ["div", 1, "x"]
        for line, answer, said in (
                (["atan", over], ["div", -1, ["add", SQUARE, 1]], [["ne", "x", 0]]),
                (["atan", ["div", "x", "a"]], ["div", "a", ["add", ["pow", "a", 2], SQUARE]], [["ne", "a", 0]]),
                # (−x − 3)² is (x + 3)².
                (["div", ["mul", ["add", "x", 1], ["add", "x", -3]], less(9, SQUARE)], ["div", -2, ["pow", ["add", "x", 3], 2]],
                 [["ne", "x", 3]]),
                (["div", ["add", "x", -1], ["add", ["sqrt", "x"], -1]], ["div", 1, ["mul", 2, ["sqrt", "x"]]], [["ne", "x", 1]]),
                (["div", ["pow", ["sin", "x"], 2], less(1, ["cos", "x"])], ["mul", -1, ["sin", "x"]],
                 [["ne", ["add", ["cos", "x"], -1], 0]]),
                # x + √(x² + 1) is 0 nowhere.
                (["ln", ["add", "x", ["sqrt", ["add", SQUARE, 1]]]], ["div", 1, ["sqrt", ["add", SQUARE, 1]]], [])):
            with self.subTest(line):
                self.assertEqual(given(line), (answer, said))

    def test_one_with_more_to_say_than_is_said_of_an_answer_is_as_it_was(self):
        for count in (3, 4):
            line = ["atan", ["div", 1, ["mul", *(["add", "x", number] for number in range(1, count + 1))]]]
            found, said = given(line)
            self.assertEqual(said, [["ne", "x", -number] for number in range(1, 4)] if count == 3 else [])
            self.assertEqual(found == by_the_rules(line), count == 4)

    def test_a_derivative_typed_as_a_line_keeps_its_bracket_and_one_of_a_matrix_is_tidied_by_its_entries(self):
        line = ["div", "x", ["add", SQUARE, 1]]
        by_hand = ["div", less(1, SQUARE), ["pow", ["add", SQUARE, 1], 2]]
        self.assertEqual(reply(["derivative", line, "x"])["forms"][0]["expression"], by_hand)
        self.assertEqual(reply(["derivative", line, "x"], "differentiate", '"x"')["forms"][0]["expression"], by_hand)
        self.assertEqual(given(["matrix", [line, ["atan", ["div", 1, "x"]]]]),
                         (["matrix", [by_hand, ["div", -1, ["add", SQUARE, 1]]]], [["ne", "x", 0]]))
        # Of two fractions that came of one quotient by another letter.
        twice = given(["derivative", ["div", ["mul", "x", "a"], ["add", SQUARE, ["pow", "a", 2]]], "x"], "a")[0]
        self.assertEqual(twice[2], ["pow", ["add", ["pow", "a", 2], SQUARE], 3])

    def test_the_root_of_a_square_is_not_read_as_what_is_squared(self):
        for line in (["div", ["sqrt", SQUARE], ["add", SQUARE, 1]], ["div", ["mul", "x", ["sqrt", SQUARE]], ["pow", ["add", "x", 1], 2]]):
            found, before = given(line)[0], by_the_rules(line)
            self.assertLess(size(found), size(before), line)
            for at in AT:
                self.assertAlmostEqual(value(found, at), value(before, at), 12)

    def test_one_that_is_not_the_derivative_at_a_point_is_not_given(self):
        found = sympy.diff(X / (X + A), X)
        with patch.attribute(tidy, "_tidied", lambda value: A / (X + A)):
            self.assertEqual(tidy.derivative(found, X / (X + A), X), (found, []))

    def test_drawn_quotients_have_derivatives_that_are_no_longer_and_are_the_same_slopes(self):
        draws, changed = Draws(5740), 0
        inner = ("x", ["add", "x", 2], ["add", ["mul", "a", "x"], 1], ["add", SQUARE, 1], less(3, "x"), ["add", SQUARE, "a"])
        for _ in range(60):
            parts = [draws.choice((each, ["pow", each, 2], ["sqrt", each], ["ln", each], ["exp", each], ["sin", each]))
                     for each in (draws.choice(inner) for _ in range(3))]
            line = draws.choice((["div", parts[0], parts[1]], ["div", ["mul", *parts[:2]], parts[2]],
                                 ["div", ["add", *parts[:2]], parts[2]], ["atan", ["div", *parts[:2]]]))
            found, before = given(line)[0], by_the_rules(line)
            changed += found != before
            with self.subTest(line):
                self.assertLessEqual(size(found), size(before))
                for at in AT:
                    one, other = value(found, at), value(before, at)
                    self.assertLess(abs(one - other), 1e-9 * max(1, abs(other)))
                for at in (at for at in AT if value(parts[0], at).imag == 0 and value(line, at).imag == 0):
                    self.assertLess(abs(value(found, at) - slope(line, at, "x")), 1e-3 * max(1, abs(value(found, at))))
        self.assertGreater(changed, 30)


class LengthTests(unittest.TestCase):
    def test_a_form_is_measured_as_it_is_written(self):
        root = 1 / (2 * sympy.sqrt(1 - X ** 2 / 4))
        self.assertTrue(lengths.is_shorter(1 / sympy.sqrt(4 - X ** 2), root))
        self.assertFalse(lengths.is_shorter(root, root))
        # Fewer parts and more marks is no shorter, either way.
        for one, other in ((X + X ** 2, 1000000 * X), (1000000 * X, X + X ** 2)):
            self.assertFalse(lengths.is_shorter(one, other))
        self.assertEqual(lengths.shortest([X + X ** 2, X * (X + 1), X]), X)
        self.assertIsNone(lengths.of(build.sympy.zoo))

    def test_how_many_terms_a_line_has_multiplied_out_is_told_with_nothing_multiplied(self):
        for value_of, most, is_past in ((((X + 1) ** 3 * (X + A)), 8, False), (((X + 1) ** 3 * (X + A)), 7, True),
                                        ((X + 1) ** 10 ** 9, 40, True)):
            self.assertEqual(lengths.is_past(value_of, most), is_past)


if __name__ == "__main__":
    unittest.main()
