"""Solve of an equation with x in a denominator: that each reply lists every root
and none at which the equation as typed divides by 0, with SymPy asked to simplify
nothing where the coefficients are rational."""

import json
import unittest

import sympy

import bridge
from bridge import build, check, coding, quotients, roots, sentences
from bridge.tests import patch
from bridge.tests.test_coding import request
from bridge.tests.test_polynomials import X, built, power, solved

x = sympy.Symbol("x")


def polynomial(expression):
    return sympy.Poly(expression, x, domain="QQ")


def typed(structure):
    return build.as_typed(coding.request(request(json.dumps(structure, separators=(",", ":"))))[1])


def over(above, below):
    return ["div", above, below]


def less(*terms):
    return ["add"] + list(terms)


def asked(left, right=0):
    """The reply to solve for left = right, SymPy free to simplify."""
    return json.loads(bridge.reply(request(json.dumps(["eq", left, right], separators=(",", ":")), "solve", '"x"')))


class NumeratorTests(unittest.TestCase):
    def test_the_polynomial_has_the_roots_at_which_nothing_is_divided_by_0(self):
        quintic = less(power(5), X, -2)
        for structure, expected in (
                (over(quintic, less(X, -1)), x**4 + x**3 + x**2 + x + 2),
                (over(less(power(7), -2), X), x**7 - 2),
                (less(over(1, less(power(5), X)), -1), x**5 + x - 1),
                (less(over(1, X), power(3), -3), x**4 - 3 * x + 1),
                # Each as often as it is a root, and once.
                (over(["pow", less(X, 1), 3], less(X, 2)), x + 1),
                # Not in lowest terms, and one that comes to a polynomial.
                (over(["mul", less(X, -1), less(X, -2)], ["mul", less(X, -1), less(X, 3)]), x - 2),
                (over(["pow", X, 2], X), 1), (over(1, X), 1), (less(over(X, X), -2), 1),
                # What is divided by in what is divided by, at 0 and −1.
                (over(1, over(1, X)), 1), (over(X, less(1, over(1, X))), 1), (["pow", over(X, less(X, 1)), -2], 1),
                (over(less(power(2), X), less(1, over(1, less(X, -2)))), x * (x + 1)),
                # To the power 0, which a quotient with no value is not 1 to.
                (less(X, ["pow", over(1, X), 0], -1), 1), (less(X, ["pow", over(1, less(X, 1)), 0], -1), x),
                # What is divided by in an exponent, at 0, and at 0 and −1.
                (less(["pow", less(X, 1), over(X, X)], over(-2, less(X, 2))), x + 3),
                (less(over(["pow", less(X, 1), over(X, X)], less(X, 2)), over(-1, 2)), 1),
                (less(["pow", X, over(X, X)], over(-1, less(X, 1)), 1), x + 2),
                (less(["pow", X, ["pow", 2, over(X, X)]], over(["mul", -1, X], less(X, 1))), x**2 + x - 1),
                # The same denominator in two of its terms.
                (less(over(X, less(X, 1)), over(1, less(X, 1))), 1),
                (less(over(1, X), over(1, less(X, 1)), -1), x**2 - x - 1)):
            with self.subTest(structure):
                found = quotients.numerator(typed(structure), x)
                self.assertEqual(found.monic(), polynomial(expected).monic())

    def test_anything_else_is_none(self):
        for structure in (less(power(2), -2), over(X, 2), over(X, "a"), over(["sqrt", X], X), over(["sqrt", 2], X),
                          over(1, less(X, ["mul", -1, X])), less(over(1, X), over(-1, X)), over(["sin", X], X),
                          ["pow", X, -201], ["pow", over(1, less(X, 1)), 201], over(1, ["pow", 2, X]), 3):
            with self.subTest(structure):
                self.assertIsNone(quotients.numerator(typed(structure), x))


class QuotientTests(unittest.TestCase):
    def holds(self, left, right, count, approximate):
        values, rounded = solved(left, right)
        self.assertIsInstance(values, list, values)
        self.assertEqual((len(values), rounded), (count, approximate))
        numbers = [sympy.N(built(value), 40) for value in values]
        difference = built(left) - built(right)
        for place, number in enumerate(numbers):
            self.assertLess(abs(sympy.N(difference.subs(x, number), 40)), sympy.Rational(1, 10**20))
            for other in numbers[:place]:
                self.assertGreater(abs(number - other), sympy.Rational(1, 10**6))

    def test_an_equation_with_x_in_a_denominator_gives_every_root(self):
        self.holds(over(less(power(7), -2), X), 0, 7, False)
        self.holds(over(1, less(power(5), X)), 1, 5, False)
        self.holds(less(over(1, X), power(3)), 3, 4, True)
        self.holds(less(over(1, X), over(1, less(X, 1)), over(1, less(X, 2))), 1, 3, True)
        self.holds(over(1, power(7)), 2, 7, False)

    def test_a_number_at_which_a_denominator_is_0_is_no_root(self):
        self.holds(over(less(power(5), X, -2), less(X, -1)), 0, 4, True)
        self.holds(over(less(power(4), ["mul", -5, power(2)], 6), less(power(2), -2)), 0, 2, False)
        for left, right in ((over(power(2), X), 0), (over(["pow", less(power(2), -2), 2], less(power(4), -4)), 0),
                            (over(1, less(1, over(1, X))), 0), (over(X, X), 2)):
            with self.subTest(left):
                self.assertEqual(solved(left, right)[0], "no-solution")

    def test_neither_is_a_number_at_which_one_written_another_way_is(self):
        # ∛(2 + √5) is (1 + √5)/2, and √(5 + 2√6) is √2 + √3.
        golden, cube = over(less(1, ["sqrt", 5]), 2), less(2, ["sqrt", 5])
        minus = ["mul", -1, golden]
        reply = asked(over(less(power(3), ["mul", -1, cube]), less(X, minus)))
        self.assertEqual(len(reply["forms"][0]["expression"]) - 1, 2)
        sum_of_two = less(X, ["mul", -1, ["sqrt", 2]], ["mul", -1, ["sqrt", 3]])
        reply = asked(over(less(power(2), -5, ["mul", -2, ["sqrt", 6]]), sum_of_two))
        self.assertEqual(reply["forms"][0]["expression"][0], "eq")
        # Nor is any where what is divided by is 0 at every x, or holds a quotient
        # that divides by 0 there.
        self.assertIn("failed", asked(over(less(X, minus), less(["root", cube, 3], minus))))
        self.assertIn("failed", asked(over(["mul", ["sqrt", 2], X], less(1, over(1, X)))))

    def test_an_equation_that_divides_by_a_number_that_is_0_is_refused(self):
        hidden = less(["ln", 4], ["mul", -2, ["ln", 2]])
        for left, right in ((less(over(1, X), over(0, hidden)), 1), (less(over(1, X), over(hidden, hidden)), 3),
                            (less(X, over(0, hidden)), 1), (less(power(7), over(0, hidden)), 2),
                            (less(X, ["root", over(0, hidden), 3]), 1), (less(["mul", "a", X], over(0, hidden)), 1)):
            with self.subTest(left):
                self.assertEqual(asked(left, right)["failed"], "cannot-solve")
        # One that is not 0 is as it was, and one not told from 0 is not passed over.
        beside = less(over(1, X), over(0, less(["sqrt", 2], -1)))
        self.assertEqual(asked(beside, 1)["forms"][0]["expression"], ["eq", X, 1])
        with patch.attribute(check, "is_small_and_zero", lambda _: None):
            self.assertEqual(asked(beside, 1)["failed"], "check-failed")

    def test_what_is_divided_by_and_not_told_from_0_is_not_passed_over(self):
        near = ["add", X, ["mul", -1, ["sqrt", 2]]]
        with patch.attribute(check, "is_small_and_zero", lambda _: None), patch.routes_alone():
            self.assertEqual(asked(over(near, less(X, 1)))["failed"], "check-failed")
            with self.assertRaises(sentences.Failed):
                check.divides_by_zero(1 / (x + 1), x, sympy.sqrt(2))
        self.assertFalse(check.divides_by_zero(1 / (x + 1), x, sympy.sqrt(2)))
        self.assertTrue(check.divides_by_zero((x - 1) / (x**2 - 2), x, sympy.sqrt(2)))


class IrrationalTests(unittest.TestCase):
    def test_a_power_equal_to_any_number_gives_every_root_exactly(self):
        root, pi, e = ["sqrt", 2], ["constant", "pi"], ["constant", "e"]
        for exponent, number in ((7, root), (7, pi), (11, root), (7, less(1, root)), (7, ["mul", -1, pi]), (9, over(1, pi)),
                                 (7, ["constant", "i"]), (7, less(2, ["constant", "i"])), (7, ["ln", 2]), (7, ["log", 5]),
                                 (7, ["sin", 1]), (9, ["cos", over(pi, 7)]), (7, e), (9, ["exp", less(1, root)]),
                                 (7, ["pow", 2, root]), (7, ["mul", root, pi])):
            with self.subTest(exponent=exponent, number=number):
                values, approximate = solved(power(exponent), number)
                self.assertIsInstance(values, list, values)
                self.assertEqual((len(values), approximate), (exponent, False))
                numbers = [sympy.N(built(value), 40) for value in values]
                for place, one in enumerate(numbers):
                    self.assertLess(abs(sympy.N(one**exponent - built(number), 30)), sympy.Rational(1, 10**20))
                    for other in numbers[:place]:
                        self.assertGreater(abs(one - other), sympy.Rational(1, 10**6))
        # SymPy is not asked whether a polynomial has a value at each.
        values, approximate = solved(power(30), root)
        self.assertEqual((len(values), approximate), (30, True))
        self.assertEqual(solved(power(7), root)[0][0], ["root", 2, 14])
        self.assertEqual(solved(power(7), pi)[0][0], ["root", pi, 7])

    def test_a_root_of_two_factors_written_two_ways_is_listed_once(self):
        golden, cube = over(less(1, ["sqrt", 5]), 2), less(2, ["sqrt", 5])
        product = ["mul", less(X, ["mul", -1, golden]), less(power(3), ["mul", -1, cube])]
        self.assertEqual(len(asked(product)["forms"][0]["expression"]) - 1, 3)
        two = sympy.sqrt(2)
        self.assertEqual(roots.each_once([1 + two, sympy.sqrt(3 + 2 * two), -two, sympy.Symbol("a")]),
                         [-two, 1 + two, sympy.Symbol("a")])
        near = two + sympy.Rational(1, 10**60)
        self.assertEqual(roots.each_once([near, two]), [two, near])
        with patch.attribute(check, "is_small_and_zero", lambda _: None):
            with self.assertRaises(sentences.Failed):
                roots.each_once([sympy.sqrt(3 + 2 * two), 1 + two])
            self.assertEqual(roots.each_once([1 + two, two]), [two, 1 + two])


if __name__ == "__main__":
    unittest.main()
