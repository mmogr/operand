"""The roots of an equation of two terms, cxⁿ = d, and of one that is such an equation
with x + b in the place of x: that there are as many as the degree, that the real ones
are written with a root alone, and that they are exact wherever those of xⁿ = c are."""

import unittest

import sympy

from bridge import binomials
from bridge.tests import patch
from bridge.tests.test_polynomials import X, built, power, solved

PI = ["constant", "pi"]
ROOT_2 = ["sqrt", 2]


def negative(number):
    if isinstance(number, int):
        return -number
    return ["div", -number[1], number[2]] if number[0] == "div" else ["mul", -1, number]


def moved(exponent, by=1, times=1):
    return ["pow", ["add", ["mul", times, X] if times != 1 else X, by], exponent]


def heads(structure):
    if not isinstance(structure, list):
        return {structure}
    return {structure[0]}.union(*map(heads, structure[1:]))


class BinomialTests(unittest.TestCase):
    def holds(self, left, right, shift, size, count):
        """Holds the reply to `count` exact roots, no two the same, the `count`th power
        of each plus `shift` being `size`, in order, and each real one to be written with
        no i, sine or cosine; and gives them."""
        values, approximate = solved(left, right)
        self.assertIsInstance(values, list, values)
        self.assertFalse(approximate)
        numbers = [sympy.N(built(value), 60) for value in values]
        self.assertEqual(len(numbers), count)
        for place, number in enumerate(numbers):
            self.assertLess(abs(sympy.N((number + shift) ** count - size, 60)), abs(sympy.N(size)) / 10**50)
            for other in numbers[:place]:
                self.assertGreater(abs(number - other), sympy.Rational(1, 10**6))
        real = [value for value, number in zip(values, numbers) if abs(sympy.im(number)) < sympy.Rational(1, 10**40)]
        self.assertEqual(len(real), 1 if count % 2 else 2 if sympy.N(size) > 0 else 0)
        self.assertEqual(real, values[:len(real)])
        for value in real:
            self.assertFalse(heads(value) & {"i", "sin", "cos"}, value)
        return values

    def test_the_roots_of_a_number_below_0_are_as_short_as_those_of_one_above_it(self):
        for exponent in range(3, 15):
            for right in (-3, ["div", -1, 2], negative(PI)):
                with self.subTest(exponent=exponent, right=right):
                    self.holds(power(exponent), right, 0, built(right), exponent)

    def test_the_real_root_of_a_number_below_0_is_minus_that_of_its_size(self):
        for exponent in range(3, 15, 2):
            for number in (2, 3, 5, PI):
                with self.subTest(exponent=exponent, number=number):
                    self.assertEqual(solved(power(exponent), negative(number))[0][0],
                                     ["mul", -1, ["root", number, exponent]])
        # Of 15 the exact roots of 3 are short enough to give, and those of 2 are not.
        self.assertEqual(solved(power(15), -3)[0][0], ["mul", -1, ["root", 3, 15]])
        self.assertEqual([solved(power(15), number)[1] for number in (2, -2, 3, -3)], [True, True, False, False])
        self.assertEqual([solved(power(5), number)[0][0] for number in (-1, -32)], [-1, -2])

    def test_a_factor_of_two_terms_and_one_in_a_denominator(self):
        minus = ["mul", -1, ["root", 2, 7]]
        for left, right, real in (
                (["add", power(8), ["mul", 2, X]], 0, [minus, 0]),
                (["mul", ["add", X, -1], ["add", power(7), 2]], 0, [minus, 1]),
                (["add", power(14), ["mul", 3, power(7)]], -2, [minus, -1]),
                (["div", ["add", power(7), 2], X], 0, [minus]),
                (["div", ["add", power(7), ROOT_2], X], 0, [["mul", -1, ["root", 2, 14]]])):
            with self.subTest(left):
                values, approximate = solved(left, right)
                self.assertFalse(approximate)
                self.assertEqual(values[:len(real)], real)

    def test_a_power_of_a_linear_expression_has_the_roots_of_the_power_moved(self):
        for exponent in range(3, 15):
            for right, times, by in ((2, 1, 1), (["div", -4, 9], 2, -3), (ROOT_2, 2, -3), (negative(PI), 1, 1)):
                with self.subTest(exponent=exponent, right=right):
                    self.holds(moved(exponent, by, times), right, sympy.Rational(by, times),
                               built(right) / times**exponent, exponent)
        # That of x¹⁵ = 5 is 50 operations long, and 1 less is as good.
        self.assertFalse(solved(moved(15), 5)[1])
        self.assertTrue(solved(moved(15), 2)[1])
        # So with a number that is not rational: the roots of x¹⁵ = √5 are short enough.
        self.holds(moved(15), ["sqrt", 5], 1, sympy.sqrt(5), 15)

    def test_the_roots_of_a_logarithm_that_splits_are_exact(self):
        # ln 4 is 2 ln 2, and SymPy writes the root of one with the other.
        ln_4 = ["ln", 4]
        for exponent, right in ((7, ln_4), (7, negative(ln_4)), (7, ["ln", ["div", 4, 9]]), (9, negative(["ln", 8])),
                                (11, negative(ln_4)), (7, ["add", 1, negative(["ln", 9])]), (13, negative(ln_4)),
                                (7, negative(["ln", ["mul", 2, PI]])), (8, negative(ln_4))):
            with self.subTest(exponent=exponent, right=right):
                self.holds(power(exponent), right, 0, built(right), exponent)
        self.holds(["mul", ["constant", "e"], power(7)], negative(ln_4), 0, -sympy.log(4) / sympy.E, 7)
        self.holds(moved(7), negative(ln_4), 1, -sympy.log(4), 7)

    def test_the_power_of_a_function_that_is_undone_has_its_roots_exactly(self):
        for function, first in (("asinh", ["mul", -1, ["sinh", 1]]), ("asin", ["mul", -1, ["sin", 1]]),
                                ("atan", ["mul", -1, ["tan", 1]])):
            with self.subTest(function):
                self.assertEqual(self.of_a_function(["pow", [function, X], 7], -1, 7), first)
        # Those of (ln x)ⁿ = −2, and of what divides by x, or is multiplied by it.
        real, seventh = ["exp", ["mul", -1, ["root", 2, 7]]], ["pow", ["ln", X], 7]
        for left, right in ((seventh, -2), (["mul", X, seventh], ["mul", -2, X]), (["div", seventh, X], ["div", -2, X])):
            with self.subTest(left):
                self.assertEqual(self.of_a_function(left, right, 7), real)
        self.of_a_function(["pow", ["ln", ["add", X, 1]], 9], -2, 9)
        self.of_a_function(["pow", ["log", X], 7], -2, 7)

    def of_a_function(self, left, right, count):
        """The first of the `count` exact roots, once each is found to be one to 40 digits
        and no two to be the same."""
        values, approximate = solved(left, right)
        self.assertIsInstance(values, list, values)
        self.assertEqual((len(values), approximate), (count, False))
        difference = built(left) - built(right)
        numbers = [sympy.N(built(value), 60) for value in values]
        for number in numbers:
            self.assertLess(abs(sympy.N(difference.subs(sympy.Symbol(X), number), 50)), sympy.Rational(1, 10**40))
        self.assertEqual(len({sympy.N(number, 20) for number in numbers}), count)
        return values[0]

    def test_such_a_power_multiplied_out_or_beside_other_factors(self):
        real = ["add", -1, ["root", 2, 7]]
        out = ["add"] + [["mul", int(sympy.binomial(7, place)), power(place)] for place in range(7, 0, -1)]
        less = ["add", moved(7), -2]
        for left, right, expected in (
                (out, 1, [real]), (["pow", less, 2], 0, [real]),
                (["mul", less, ["add", power(2), -3]], 0, [["mul", -1, ["sqrt", 3]], real, ["sqrt", 3]]),
                (["mul", X, moved(7)], ["mul", 2, X], [0, real]), (["div", less, X], 0, [real]),
                (["div", less, ["add", power(3), -1]], 0, [real]), (["div", 2, moved(7)], 1, [real])):
            with self.subTest(left):
                values, approximate = solved(left, right)
                self.assertFalse(approximate)
                self.assertEqual(values[:len(expected)], expected)
        # One root beside them that is not written makes them all decimals.
        self.assertTrue(solved(["mul", less, ["add", power(5), negative(X), 1]])[1])

    def test_what_only_looks_like_such_a_power_is_none(self):
        # The first three terms are those of (x + 1)⁷.
        self.assertTrue(solved(["add", power(7), ["mul", 7, power(6)], ["mul", 21, power(5)], X], 1)[1])
        self.assertEqual(solved(moved(7), 0), ([-1], False))
        # x/x has no value at 0, which is a root of (x + 1)⁷ = 1 and of (x + 1)⁷ = √1.
        for right in (1, ["div", ROOT_2, ROOT_2]):
            values, _ = solved(["mul", moved(7), ["div", X, X]], right)
            self.assertEqual((len(values), 0 in values), (6, False))

    def test_sympy_writes_every_other_polynomial_of_two_terms(self):
        asked = []

        def sympys(polynomial):
            asked.append(polynomial)
            return []

        x, a = sympy.symbols("x a")
        with patch.attribute(binomials, "SYMPYS", sympys):
            for constant in (-2, sympy.I, a, -a):
                binomials.roots_binomial(sympy.Poly(x**4 + constant, x))
            self.assertEqual(len(asked), 4)
            binomials.roots_binomial(sympy.Poly(x**4 + 2, x))
            self.assertEqual(len(asked), 4)


if __name__ == "__main__":
    unittest.main()
