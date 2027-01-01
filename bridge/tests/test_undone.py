"""The decimal of a line of numbers with an integral in it that has no exact form: each line of a table against its
value to 15 digits, worked out by Gauss's rule of 18 points on parts that narrow to each kink, root and peak, to 50
digits and by none of the bridge; and what is refused as it was."""

import unittest

import sympy

from bridge import undone
from bridge.tests import patch
from bridge.tests.test_areas import reply
from bridge.tests.test_operations import value

X, HALVED = sympy.Symbol("x"), sympy.Rational(1, 2)
WAVES = ["exp", ["cos", "x"]]
HALF = ["add", "x", ["mul", -1, ["div", 1, 2]]]
THIRD = ["add", "x", ["mul", -1, ["div", 1, 3]]]
INFINITY = ["constant", "infinity"]
SQUARE = ["pow", "x", 2]

ROOT_OF_WAVES = 0.580042064509104776
# A line, its two ends and its integral: smooth, a root and a logarithm that are 0 at an end, one that is divided by, a
# kink, a peak a thousandth wide, to an infinity and from one, an odd root on both sides of 0, sinh, and one that
# swings 159 times.
TABLE = (
    (WAVES, 0, 1, 2.34157484171305316), (WAVES, 1, 0, -2.34157484171305316),
    (["mul", ["sqrt", "x"], ["cos", SQUARE]], 0, 1, ROOT_OF_WAVES),
    (["pow", "x", "x"], 0, 1, 0.783430510712134407), (["ln", ["sin", "x"]], 0, 1, -1.05672020599158493),
    (["div", ["cos", SQUARE], ["sqrt", ["add", 1, ["mul", -1, "x"]]]], 0, 1, 1.61793359916187327),
    (["mul", ["abs", THIRD], ["sin", SQUARE]], 0, 1, 0.128482785994227508),
    (["div", ["sin", "x"], ["add", ["pow", THIRD, 2], ["div", 1, 1000000]]], 0, 1, 1026.90760553584229),
    (["mul", ["exp", ["mul", -1, SQUARE]], ["ln", ["add", "x", 2]]], 0, INFINITY, 0.823109951944760203),
    (["div", 1, ["add", ["pow", "x", 4], "x", 1]], ["mul", -1, INFINITY], INFINITY, 2.68354824425647648),
    (["div", 1, ["add", ["pow", "x", 4], "x", 1]], 2, INFINITY, 0.038347731970061114),
    (["mul", ["pow", "x", ["div", 1, 3]], ["cos", SQUARE]], -1, 2, -0.540410312289258303),
    (["div", ["sinh", "x"], ["sqrt", ["add", 1, ["mul", -1, "x"]]]], 0, 1, 1.49199896236593656),
    (["sin", ["pow", "x", 3]], 0, 10, 0.444613323444597199))


class UndoneTests(unittest.TestCase):
    def test_an_integral_of_numbers_with_no_exact_form_is_its_decimal(self):
        for line, low, high, wanted in TABLE:
            with self.subTest(line):
                result = reply(["integral", line, "x", low, high])
                self.assertEqual((result["forms"][0]["approximate"], result["checked"]), (True, "numerically"))
                self.assertAlmostEqual(value(result["forms"][0]["expression"], {}).real / wanted, 1, 14)

    def test_a_longer_line_is_a_decimal_as_a_whole(self):
        undone_one = ["integral", ["mul", ["sqrt", "x"], ["cos", SQUARE]], "x", 0, 1]
        result = reply(["add", 1, ["mul", 2, undone_one], ["integral", "x", "x", 0, 1]])
        self.assertTrue(result["forms"][0]["approximate"])
        self.assertAlmostEqual(value(result["forms"][0]["expression"], {}).real, 1.5 + 2 * ROOT_OF_WAVES, 13)
        # A name in it, or an integral of an integral, is not a number that is worked out here.
        for line in (["mul", "a", undone_one], ["integral", ["mul", undone_one, ["sin", ["pow", "y", 2]]], "y", 0, 1]):
            with self.subTest(line):
                self.assertIn("failed", reply(line))

    def test_one_that_does_not_converge_or_swings_has_no_decimal(self):
        for line, low, high in ((["div", ["ln", ["add", "x", 2]], HALF], 0, 1),
                                (["div", ["cos", SQUARE], ["pow", THIRD, 2]], 0, 1),
                                (["div", ["sin", ["pow", "x", 3]], ["add", "x", 1]], 0, INFINITY)):
            with self.subTest(line):
                self.assertIn("failed", reply(["integral", line, "x", low, high]))
        self.assertEqual(reply(["integral", ["div", 1, HALF], "x", 0, 1])["failed"], "does-not-converge")
        # As much below 0 on one side of its pole as above it on the other, and one with a pole that is not read off it.
        for line, high in ((sympy.exp(sympy.cos(X - HALVED)) / (X - HALVED), 1), (sympy.exp(X) / (sympy.cos(X) - HALVED), 2)):
            with self.subTest(line):
                self.assertIsNone(undone.decimal(sympy.Integral(line, (X, 0, high))))

    def test_a_number_that_is_what_two_large_ones_leave_has_no_decimal(self):
        # What is above 0 near π is all but what is below: 2.897085425·10⁻²⁴⁹² is left, of two parts of 5·10⁻⁵.
        for number, wave, high in ((10000, sympy.sin(X) ** 2, 4), (10000, sympy.sin(X) ** 2, 5), (1000, abs(sympy.sin(X)), 5)):
            self.assertIsNone(undone.decimal(sympy.Integral(sympy.sin(X) * sympy.exp(-number * wave), (X, 2, high))))
        line = ["integral", ["mul", ["sin", "x"], ["exp", ["mul", -10000, ["pow", ["sin", "x"], 2]]]], "x", 2, 4]
        self.assertIn("failed", reply(line))
        # Of an integral that is 0.58004206450910477…, less a number that is near it.
        root = ["integral", ["mul", ["sqrt", "x"], ["cos", SQUARE]], "x", 0, 1]
        found = reply(["add", root, ["div", -58, 100]])
        self.assertAlmostEqual(value(found["forms"][0]["expression"], {}).real / 4.2064509104776e-5, 1, 11)
        self.assertIn("failed", reply(["add", root, ["div", -58004206450910, 10 ** 14]]))

    def test_a_line_that_leaves_out_an_integral_has_no_decimal(self):
        root = ["mul", ["sqrt", "x"], ["cos", SQUARE]]
        over_a_pole = ["integral", ["div", root, HALF], "x", 0, 1]
        whole = ["integral", root, "x", 0, 1]
        for line in (["add", whole, ["mul", 0, over_a_pole]], ["add", whole, over_a_pole, ["mul", -1, over_a_pole]]):
            self.assertIn("failed", reply(line))
        self.assertIn("forms", reply(["add", whole, whole, ["mul", -1, whole]]))

    def test_one_that_has_an_exact_form_is_given_as_it_was(self):
        for line in (["div", 1, ["add", 1, SQUARE]], ["exp", "x"], ["mul", "x", ["ln", "x"]]):
            result = reply(["integral", line, "x", 0, 1])
            self.assertFalse(result["forms"][0]["approximate"], line)

    def test_it_is_not_given_where_the_two_ways_differ(self):
        line = ["integral", ["sqrt", ["add", 1, ["pow", "x", 3]]], "x", 0, 1]
        self.assertIn("forms", reply(line))
        whole = undone._area
        with patch.attribute(undone, "_area", lambda template: tuple(each * (1 + 1e-7) for each in whole(template))):
            self.assertEqual(reply(line), {"version": 6, "failed": "could-not-do-this"})

    def test_the_places_of_a_line_are_in_order_from_one_end_to_the_other(self):
        line = abs(3 * X - 1) * sympy.exp(-1000 * (X - HALVED) ** 2) * sympy.sqrt(abs(X ** 2 - 2))
        third, half = sympy.Rational(1, 3), HALVED
        self.assertEqual(undone._places(line, X, sympy.S.Zero, sympy.S.One), [third, half])
        self.assertEqual(undone._places(line, X, sympy.Integer(2), sympy.S.Zero), [sympy.sqrt(2), half, third])


if __name__ == "__main__":
    unittest.main()
