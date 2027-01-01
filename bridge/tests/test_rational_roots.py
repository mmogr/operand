"""A root whose real and imaginary parts are shown to be rational is exact
beside roots given as decimals, in its place among them and as often as it
is listed; and what shows the parts of a number to be rational."""

import json
import unittest

import sympy

from bridge import decimals
from bridge.tests import replies

X = "x"
I = ["constant", "i"]
# x³ − 3x + 1 and its roots, which have no exact form to write.
CUBIC = ["add", ["pow", X, 3], ["mul", -3, X], 1]
LOW, MIDDLE, HIGH = (["decimal", -187938524157181676810821855465, 29], ["decimal", 347296355333860697703433253539, 30],
                     ["decimal", 153208888623795607040478530111, 29])


def solved(left, right=0):
    """What solve gives for left = right: the values, and the reply."""
    equation = json.dumps(["eq", left, right], separators=(",", ":"))
    reply = json.loads(replies.reply((
        '{"version":6,"operation":"solve","expression":%s,"arguments":["x"]}' % equation).encode("utf-8")))
    listed = reply["forms"][0]["expression"]
    return [value for _, _, value in (listed[1:] if listed[0] == "list" else [listed])], reply


def marks(values):
    """Each value that is exact, and None for each that holds a decimal."""
    return [None if '"decimal"' in json.dumps(value) else value for value in values]


class RationalRootTests(unittest.TestCase):
    def test_a_rational_root_is_exact_in_its_place_among_the_decimals(self):
        def power(exponent):
            return ["pow", X, exponent]
        for left, right, expected in (
                (["add", power(5), X], 2, [1] + [None] * 4),
                (["add", power(5), ["mul", -2, X], 1], 0, [None, None, 1, None, None]),
                (["add", power(5), ["mul", -4, X], 3], 0, [None, None, 1, None, None]),
                (["add", power(4), ["mul", -3, power(2)], X, 1], 0, [None, None, 1, None]),
                (["add", ["mul", 2, power(4)], ["mul", -1, power(3)], ["mul", -6, power(2)], ["mul", 5, X], -1], 0,
                 [None, None, ["div", 1, 2], None]),
                (["mul", ["add", X, -3], ["add", power(4), X, 1]], 0, [3] + [None] * 4)):
            with self.subTest(left):
                values, reply = solved(left, right)
                self.assertEqual(marks(values), expected)
                self.assertTrue(reply["forms"][0]["approximate"])
                self.assertEqual(reply["checked"], "numerically")

    def test_the_decimals_beside_it_are_as_they_were(self):
        self.assertEqual(solved(["mul", ["add", X, -1], CUBIC])[0], [LOW, MIDDLE, 1, HIGH])
        self.assertEqual(solved(["mul", X, CUBIC])[0], [LOW, 0, MIDDLE, HIGH])

    def test_a_complex_root_with_rational_parts_is_exact_after_the_real_ones(self):
        self.assertEqual(solved(["mul", ["add", ["pow", X, 2], 1], CUBIC])[0], [LOW, MIDDLE, HIGH, ["mul", -1, I], I])

    def test_a_root_that_is_not_rational_and_one_that_is_near_one_are_decimals(self):
        root = ["decimal", 141421356237309504880168872421, 29]
        self.assertEqual(marks(solved(["mul", ["add", ["pow", X, 2], -2], CUBIC])[0]), [None] * 5)
        self.assertIn(root, solved(["mul", ["add", ["pow", X, 2], -2], CUBIC])[0])

    def test_an_eigenvalue_that_is_rational_is_exact_as_often_as_it_is_listed(self):
        rows = [[1, 0, 0, 0, 0], [0, 1, 0, 0, 0], [0, 0, 1, 2, 3], [0, 0, 2, 4, 5], [0, 0, 3, 5, 6]]
        reply = json.loads(replies.reply((
            '{"version":6,"operation":"eigenvalues","expression":%s,"arguments":[]}'
            % json.dumps(["matrix"] + rows, separators=(",", ":"))).encode("utf-8")))
        values = reply["forms"][0]["expression"][1:]
        self.assertEqual((len(values), marks(values).count(1), marks(values).count(None)), (5, 2, 3))


class RationalPartsTests(unittest.TestCase):
    def test_parts_shown_to_be_rational_are_given(self):
        i, two = sympy.I, sympy.sqrt(2)
        third = sympy.Rational(1, 3)
        for value, parts in ((sympy.Integer(0), 0), (third, third), (i, i), ((1 + i) * (2 + i) / 5, (1 + 3 * i) / 5),
                             ((1 + i) / (2 - i), (1 + 3 * i) / 5), ((1 + i)**-2, -i / 2), ((1 + 2 * i)**3, -11 - 2 * i),
                             ((two + i) * (two - i), 3)):
            with self.subTest(value):
                self.assertEqual(sympy.expand(decimals.rational_parts(value) - parts), 0)

    def test_any_other_number_has_none_and_a_large_power_is_not_worked_out(self):
        i, two = sympy.I, sympy.sqrt(2)
        for value in (two, 1 + two * i, two + i, sympy.pi, 2 + two / 10**40, i * sympy.log(2),
                      sympy.Pow(1 + i, 10**9, evaluate=False)):
            with self.subTest(value):
                self.assertIsNone(decimals.rational_parts(value))


if __name__ == "__main__":
    unittest.main()
