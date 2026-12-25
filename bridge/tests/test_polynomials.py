"""Solve of polynomials with rational coefficients: that each reply lists every
root, with SymPy asked to simplify nothing and to search for no polynomial, each
of which could take minutes."""

import json
import unittest

import sympy

import bridge
from bridge import build, check, coding, roots, searches, surds
from bridge.tests import patch
from bridge.tests.test_coding import request

X = "x"


def power(exponent):
    return X if exponent == 1 else ["pow", X, exponent]


def refused(*_, **__):
    raise AssertionError("SymPy was asked for what can take minutes")


def built(structure):
    return build.build(coding.request(request(json.dumps(structure, separators=(",", ":"))))[1])


def solved(left, right=0):
    """The values solve gives for left = right, and whether they are rounded."""
    equation = json.dumps(["eq", left, right], separators=(",", ":"))
    with patch.attribute(sympy, "simplify", refused), patch.attribute(searches, "SYMPYS", refused):
        reply = json.loads(bridge.reply((
            '{"version":3,"operation":"solve","expression":%s,"arguments":["x"]}' % equation).encode("utf-8")))
    if "failed" in reply:
        return reply["failed"], None
    listed = reply["forms"][0]["expression"]
    return [value for _, _, value in (listed[1:] if listed[0] == "list" else [listed])], reply["forms"][0]["approximate"]


class PolynomialTests(unittest.TestCase):
    def holds(self, left, right, count):
        """Holds the reply to `count` roots, no two the same, at each of which
        the sides agree; and gives whether they are rounded."""
        values, approximate = solved(left, right)
        self.assertIsInstance(values, list, values)
        numbers = [sympy.N(built(value), 40) for value in values]
        difference = built(left) - built(right)
        self.assertEqual(len(numbers), count)
        for place, number in enumerate(numbers):
            self.assertLess(abs(sympy.N(difference.subs(sympy.Symbol(X), number), 40)), sympy.Rational(1, 10**15))
            for other in numbers[:place]:
                self.assertGreater(abs(number - other), sympy.Rational(1, 10**6))
        return approximate

    def test_a_power_equal_to_a_number(self):
        for exponent in range(2, 16):
            for number in (2, -1, 1024, ["div", 1, 2], ["div", -3, 5]):
                with self.subTest(exponent=exponent, number=number):
                    self.holds(power(exponent), number, exponent)

    def test_the_eleven_roots_of_2_are_exact_and_the_real_one_is_first(self):
        values, approximate = solved(power(11), 2)
        self.assertFalse(approximate)
        self.assertEqual((len(values), values[0]), (11, ["root", 2, 11]))

    def test_a_quartic_with_a_rational_root_and_those_beside_it(self):
        values, approximate = solved(["add", power(4), X], 2)
        self.assertFalse(approximate)
        cubic, _ = solved(["add", power(3), power(2), X, 2])
        self.assertEqual(sorted(map(json.dumps, values)), sorted(map(json.dumps, [1] + cubic)))
        for number in range(-5, 6):
            with self.subTest(number):
                self.holds(["add", power(4), X], number, 4)

    def test_quartics_and_quintics_whose_roots_sympy_is_slow_to_write_or_to_simplify(self):
        for left, right, approximate in (
                (["add", power(4), ["mul", 3, power(3)], ["mul", -4, power(2)], ["mul", -4, X]], 4, True),
                (["add", ["mul", 2, power(5)], ["mul", 3, power(4)], ["mul", -5, power(3)], ["mul", -9, power(2)],
                  ["mul", -5, X]], 1, True),
                (["add", power(5), ["mul", 15, X], 12], 0, True),
                (["add", power(4), ["mul", -6, power(2)], X], 3, False),
                (["add", power(6), ["mul", -3, power(3)]], -3, False),
                (["pow", ["add", power(2), 1], 3], 2, False)):
            with self.subTest(left):
                degree = 6 if left[0] == "pow" else left[1][-1][-1] if left[1][0] == "mul" else left[1][-1]
                self.assertEqual(self.holds(left, right, degree), approximate)

    def expanded(self, *factors, less=0):
        """The encoded form of a product of polynomials, each as its
        coefficients from the highest, multiplied out, less a number."""
        product = sympy.Poly(1, sympy.Symbol(X))
        for factor in factors:
            product *= sympy.Poly(factor, sympy.Symbol(X))
        terms = [(power(place) if place else None, int(number)) for (place,), number in (product - less).terms()]
        return ["add"] + [number if part is None else ["mul", number, part] for part, number in terms]

    def assertRoots(self, structure, count):
        """Holds the reply to `count` roots, all rounded, each of which a step
        of Newton's method for one of a polynomial that has it once leaves
        where it is, to the 30 digits given."""
        values, approximate = solved(structure)
        self.assertIsInstance(values, list, values)
        self.assertEqual((len(values), approximate), (count, True))
        whole = sympy.Poly(built(structure), sympy.Symbol(X)).sqf_part()
        for value in values:
            number = sympy.N(built(value), 80)
            step = sympy.N(whole.eval(number) / whole.diff().eval(number), 80)
            self.assertLessEqual(abs(step), abs(number) / 10**29)

    def test_a_polynomial_that_is_steep_at_its_roots_or_has_them_more_than_once(self):
        self.assertRoots(self.expanded([1, -100, 1, 1], [1, -100, 1, 1]), 3)
        self.assertRoots(self.expanded(*[[1, -100 * place] for place in range(1, 6)], less=1), 5)
        self.assertRoots(self.expanded(*[[1, -10 * place] for place in range(1, 7)], less=1), 6)
        for count in (8, 10, 12, 15, 20):
            with self.subTest(count):
                self.assertRoots(self.expanded(*[[1, -place] for place in range(1, count + 1)], less=1), count)

    def test_a_polynomial_in_a_power_of_x(self):
        for coefficients, step in (([1, 0, -4, 1], 2), ([2, 9, 0, -1], 2), ([1, -4, 3, 1], 2), ([1, -9, -8, 6, -3], 2),
                                   ([8, 20, -7, 0, -17], 2), ([1, 0, -4, 1], 3), ([1, 2, 0, 5], 5), ([1, 0, 1, 7], 4)):
            spread = [number for each in coefficients for number in [each] + [0] * (step - 1)][:1 - step]
            with self.subTest(coefficients=coefficients, step=step):
                self.assertRoots(self.expanded(spread), len(spread) - 1)
        self.assertRoots(self.expanded([1, 0, 6, 0, -3, 0, -2], [1, 0]), 7)

    def test_a_polynomial_in_a_power_of_x_with_short_roots_has_them_exactly(self):
        for coefficients, count in (([1, 0, -5, 0, 6], 4), ([1, 0, 0, 0, 0, 0, -2], 6), ([1, 0, 0, -3, 0, 0, 3], 6),
                                    ([1, 0, -6, 0, 12, 0, -10], 6), ([1, 0, 4, 0, 6, 0, 4, 0, -1], 8)):
            with self.subTest(coefficients):
                structure = self.expanded(coefficients)
                self.assertFalse(self.holds(structure, 0, count))

    def test_roots_whose_exact_forms_are_not_shown_to_be_roots_are_decimals(self):
        # SymPy is asked to simplify here, and does not come to 0.
        structure = self.expanded([1, 0, 2, 0, -2, 0, 2, 0, 1])
        reply = json.loads(bridge.reply(request(json.dumps(["eq", structure, 0], separators=(",", ":")), "solve", '"x"')))
        self.assertEqual((len(reply["forms"][0]["expression"]) - 1, reply["forms"][0]["approximate"]), (8, True))
        with patch.attribute(surds, "is_root", lambda *_: False), \
                patch.attribute(check, "simplified_to_zero", lambda _: False):
            self.assertRoots(self.expanded([1, 0, -2]), 2)

    def test_a_polynomial_whose_roots_are_roots_of_1_has_them_exactly(self):
        for coefficients, count in (([1, 0, -1, 0, 1, 0, -1, 0, 1], 8), ([1, 0, 0, 0, 0, 0, 1, 0], 7),
                                    ([1, -1, 0, 0, 0, 0, 0, 0, 0, 0, 1, -1], 11)):
            with self.subTest(coefficients):
                self.assertFalse(self.holds(self.expanded(coefficients), 0, count))

    def test_roots_are_not_given_where_sympy_leaves_one_out(self):
        # x² = 2 is then answered from the polynomial, with both its roots.
        with patch.attribute(roots, "_solveset", lambda *_: sympy.FiniteSet(sympy.sqrt(2))):
            values, approximate = solved(power(2), 2)
        self.assertTrue(approximate)
        self.assertEqual(len(values), 2)

    def test_an_eigenvalue_is_given_as_often_as_it_is_one(self):
        # x⁴ + x − 2 is the characteristic polynomial of each of the two blocks.
        block = [[0, 0, 0, 2], [1, 0, 0, -1], [0, 1, 0, 0], [0, 0, 1, 0]]
        nothing = [0, 0, 0, 0]
        rows = [row + nothing for row in block] + [nothing + row for row in block]
        with patch.attribute(sympy, "simplify", refused), patch.attribute(searches, "SYMPYS", refused):
            reply = json.loads(bridge.reply((
                '{"version":3,"operation":"eigenvalues","expression":%s,"arguments":[]}'
                % json.dumps(["matrix"] + rows, separators=(",", ":"))).encode("utf-8")))
        values = reply["forms"][0]["expression"][1:]
        self.assertEqual((len(values), values.count(1)), (8, 2))


if __name__ == "__main__":
    unittest.main()
