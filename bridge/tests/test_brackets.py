"""The integral of a power of a bracket keeps the bracket, where that is shorter, and says which letters it divides by."""

import unittest

import sympy

from bridge import brackets, check
from bridge.tests import patch
from bridge.tests.test_areas import reply
from bridge.tests.test_operations import Draws, slope, value
from bridge.tests.test_tidy import AT, size

X = sympy.Symbol("x")
LINE, LETTERS = ["add", ["mul", 2, "x"], 3], ["add", ["mul", "a", "x"], "b"]
NOT_0 = [["ne", "a", 0]]


def given(line, name="x"):
    """The integral of a line, and what is said of the values it leaves out."""
    answer = reply(line, "integrate", '"%s"' % name)
    return answer["forms"][0]["expression"], answer.get("only-where", [])


def by_sympy(line, name="x"):
    """What was given before."""
    with patch.attribute(brackets, "antiderivative", lambda *_: None):
        return given(line, name)


class BracketTests(unittest.TestCase):
    def test_a_bracket_to_a_power_is_kept_alone_and_beside_its_slope(self):
        cube, wave = ["add", ["pow", "x", 3], 4], ["exp", "x"]
        for line, by_hand in (
                (["pow", LINE, 4], ["div", ["pow", LINE, 5], 10]),
                (["pow", LINE, -4], ["div", -1, ["mul", 6, ["pow", LINE, 3]]]),
                (["mul", ["pow", "x", 2], ["pow", cube, 6]], ["div", ["pow", cube, 7], 21]),
                (["mul", ["pow", ["add", wave, 1], 3], wave], ["div", ["pow", ["add", wave, 1], 4], 4]),
                (["pow", ["add", "x", 1], 20], ["div", ["pow", ["add", "x", 1], 21], 21]),
                # A fraction in the bracket is taken out of it, and what cancels with it is cancelled.
                (["pow", ["add", ["mul", 2, "x"], ["div", -1, 2]], -4],
                 ["div", -4, ["mul", 3, ["pow", ["add", ["mul", 4, "x"], -1], 3]]]),
                (["mul", "x", ["sqrt", ["add", ["pow", "x", 2], 1]]],
                 ["div", ["pow", ["add", ["pow", "x", 2], 1], ["div", 3, 2]], 3]),
                (["add", ["pow", ["add", "x", 1], 5], ["sin", "x"]],
                 ["add", ["div", ["pow", ["add", "x", 1], 6], 6], ["mul", -1, ["cos", "x"]]])):
            with self.subTest(line):
                self.assertEqual(given(line), (by_hand, []))
                self.assertEqual(reply(["integral", line, "x"])["forms"][0]["expression"], by_hand)

    def test_a_letter_it_divides_by_is_said_not_to_be_0_unless_the_line_divides_by_it(self):
        over = ["div", ["pow", LETTERS, 5], ["mul", 5, "a"]]
        for line, answer in ((["pow", LETTERS, 4], (over, NOT_0)),
                             (["mul", "a", ["pow", LETTERS, 4]], (["div", ["pow", LETTERS, 5], 5], [])),
                             (["pow", ["add", ["div", "x", "a"], 1], 3],
                              (["div", ["pow", ["add", "a", "x"], 4], ["mul", 4, ["pow", "a", 3]]], [])),
                             (["pow", ["add", "x", "a"], 6], (["div", ["pow", ["add", "a", "x"], 7], 7], []))):
            with self.subTest(line):
                self.assertEqual(given(line), answer)
        typed = reply(["integral", ["pow", LETTERS, 4], "x"])
        self.assertEqual((typed["forms"][0]["expression"], typed["only-where"]), (over, NOT_0))
        # (ax + bx)⁴ is 0 all along where a is −b, and so is what is given.
        line = ["pow", ["add", ["mul", "a", "x"], ["mul", "b", "x"]], 4]
        found, said = given(line)
        self.assertEqual((said, value(found, {"x": 2, "a": 3, "b": -3})), ([], 0))

    def test_what_a_number_put_for_the_letter_gives_is_not_lost_at_0(self):
        self.assertEqual(given(["pow", ["add", ["mul", 0, "x"], "b"], 4])[0], ["mul", ["pow", "b", 4], "x"])

    def test_a_line_with_no_such_bracket_and_one_no_shorter_are_as_they_were(self):
        for line in (["add", ["pow", "x", 2], ["mul", 2, "x"], 1], ["pow", LINE, -2], ["pow", LINE, -1], ["sqrt", LINE],
                     ["pow", ["add", ["pow", "x", 2], 1], 3], ["mul", ["pow", ["sin", "x"], 4], ["cos", "x"]],
                     ["mul", ["pow", ["add", "x", 1], 5], ["pow", ["add", "x", 2], 5]], ["pow", LETTERS, "n"],
                     ["mul", "x", ["exp", "x"]]):
            with self.subTest(line):
                self.assertEqual(given(line), by_sympy(line))

    def test_an_integral_between_ends_and_one_in_a_longer_line_are_as_they_were(self):
        whole = ["integral", ["pow", LINE, 4], "x"]
        for line in ([*whole, 0, 1], ["integral", ["pow", LETTERS, 4], "x", 0, 1], ["add", 1, whole], ["derivative", whole, "x"]):
            with self.subTest(line):
                found = reply(line)
                with patch.attribute(brackets, "antiderivative", lambda *_: None):
                    self.assertEqual(found, reply(line))
        self.assertEqual(reply([*whole, 0, 1])["forms"][0]["expression"], ["div", 1441, 5])

    def test_one_that_sympy_fails_at_is_what_was_found(self):
        def fails(*_):
            raise ValueError
        with patch.attribute(brackets, "antiderivative", fails):
            self.assertEqual(given(["pow", ["add", "x", 1], 2])[0],
                             ["add", ["div", ["pow", "x", 3], 3], ["pow", "x", 2], "x"])

    def test_nothing_is_made_of_a_bracket_beside_what_is_not_a_multiple_of_its_slope(self):
        points = check.Points(check.SEED)
        for line in (X * (X + 1) ** 3, (X ** 3 + X) ** 2 * X ** 2, sympy.sin(X) ** 3, 1 / (X + 1), X + 1):
            self.assertIsNone(brackets.antiderivative(line, X, points), line)

    def test_drawn_brackets_have_integrals_whose_slopes_are_the_lines(self):
        draws, changed = Draws(5730), 0
        for _ in range(60):
            times, more = draws.choice((2, 3, "a", -5)), draws.choice((1, -2, "a", 7))
            inner, beside = draws.choice((("x", 1), (["pow", "x", 2], "x"), (["pow", "x", 3], ["pow", "x", 2]),
                                          (["exp", "x"], ["exp", "x"]), (["sin", "x"], ["cos", "x"])))
            power = draws.choice((2, 3, 5, -3, -4, ["div", 3, 2], ["div", 1, 3]))
            line = ["mul", draws.choice((1, 4, "a")), beside, ["pow", ["add", ["mul", times, inner], more], power]]
            (found, _), (before, _) = given(line), by_sympy(line)
            changed += found != before
            with self.subTest(line):
                self.assertLessEqual(size(found), size(before))
                for at in AT[:4]:
                    if abs(value(line, at).imag) < 1e-12 and abs(value(line, at)) < 1e4:
                        self.assertLess(abs(slope(found, at, "x") - value(line, at)), 1e-4 * max(1, abs(value(line, at)), abs(value(found, at))))
        self.assertGreater(changed, 30)


if __name__ == "__main__":
    unittest.main()
