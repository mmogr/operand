"""An infinite sum or product is worked out a way that is not SymPy's, and
held to the digits that way leaves sure."""

import unittest

import sympy

from bridge import sums
from bridge.tests import patch

n = sympy.Symbol("n")
INFINITY = sympy.oo


def text(number):
    return sympy.sstr(number, full_prec=True)


class SumsTests(unittest.TestCase):
    def test_a_sum_that_runs_out_is_its_terms(self):
        # SymPy reads the size of a term from 3 digits of it, and so stops
        # this sum at its 27th term, to whatever digits it is asked for.
        self.assertEqual(sympy.log(1 + sympy.Rational(1, 2**30)).evalf(3), 0)
        total = sympy.Sum(sympy.log(1 + 1 / 2**n), (n, 1, INFINITY))
        self.assertEqual(text(sympy.N(total, 30)), "0.868876637757393841312905547928")
        with patch.attribute(sums, "_transformed", None):
            real, imaginary = sums.another(total, 30)
            self.assertEqual(text(real), "0.868876652658554998153127801314")
            self.assertEqual(imaginary, 0)
            # e, and a product: e to the sum of the logarithms.
            self.assertEqual(text(sums.another(sympy.Sum(1 / sympy.factorial(n), (n, 0, INFINITY)), 30)[0]),
                             "2.71828182845904523536028747135")
            self.assertEqual(text(sums.another(sympy.Product(1 + 1 / 2**n, (n, 0, INFINITY)), 30)[0]),
                             "4.76846205806274344829979857736")

    def test_terms_that_run_out_and_come_back_within_as_many_again_are_summed(self):
        # The terms of 1/2ⁿ run out, to 48 digits, at n = 165, and the sum is
        # taken once as many terms again have stayed too small to matter.
        asked = []
        own = sums._number

        def counted(value, digits):
            asked.append(value)
            return own(value, digits)
        with patch.attribute(sums, "_number", counted):
            self.assertEqual(text(sums.another(sympy.Sum(1 / 2**n, (n, 0, INFINITY)), 30)[0]), "2." + "0" * 29)
        self.assertGreater(len(asked), 2 * 110)
        self.assertLess(len(asked), 2 * 130 + 2)
        # These run out by n = 170 and are largest again near n = 80: SymPy
        # stops at the first term that is small, and gives 2.
        back = sympy.Sum(1 / 2**n + 80**n / sympy.factorial(n) / sympy.exp(80) * sympy.log(n + 2), (n, 0, INFINITY))
        self.assertEqual(text(sums.another(back, 30)[0]), "6.40071136545073635291490835575")
        # A known limit, as sums.py says: these come back near n = 300, later
        # than as many terms again, and the sum, which is 8.42373…, is taken
        # to be the terms before, here and by SymPy.
        late = sympy.Sum((1 + 300**n / sympy.exp(300) * sympy.log(n + 1)) / sympy.factorial(n), (n, 0, INFINITY))
        self.assertEqual(text(sums.another(late, 30)[0]), text(sympy.N(sympy.E, 30)))
        self.assertEqual(text(sympy.N(late, 30)), text(sympy.N(sympy.E, 30)))

    def test_a_sum_that_does_not_run_out_is_transformed_or_summed_with_an_integral(self):
        with patch.attribute(sums, "_by_integral", None):
            self.assertEqual(text(sums.another(sympy.Sum(1 / n**2, (n, 1, INFINITY)), 30)[0]),
                             text(sympy.N(sympy.pi**2 / 6, 30)))
            self.assertEqual(text(sums.another(sympy.Product(1 + 1 / n**2, (n, 1, INFINITY)), 30)[0]),
                             text(sympy.N(sympy.sinh(sympy.pi) / sympy.pi, 30)))
        # The transformation does not settle where the term holds a
        # logarithm: this sum is −ζ′(2), and its first term is 0.
        slow = sympy.Sum(sympy.log(n) / n**2, (n, 1, INFINITY))
        terms = [sympy.N(sympy.log(k) / k**2, 120) for k in range(1, 81)]
        partial = [sympy.Add(*terms[:count]) for count in range(1, 81)]
        self.assertGreater(sums._by_transformation(terms, partial)[1], sympy.Rational(1, 10**6))
        self.assertEqual(text(sums.another(slow, 30)[0]), "0.937548254315843753702574094568")
        # Held to the digits that are sure: with one correction, to fewer.
        with patch.attribute(sums, "CORRECTIONS", 1):
            self.assertEqual(text(sums.another(slow, 30)[0]), "0.937548254")

    def test_an_integral_sympy_cannot_count_the_digits_of_is_not_asked_for(self):
        for body, tame in ((sympy.log(n) / n**2, True), (sympy.log(1 + 1 / n**2), True), (sympy.sin(n) / n**2, True),
                           (sympy.log(n ** (1 / n**2)), True), (sympy.log(1 + 2**-n), False),
                           (sympy.log(1 + sympy.exp(-sympy.sqrt(n))), False), (sympy.log(sympy.tanh(n)), False),
                           (sympy.sin(2**n) / n**2, False)):
            with self.subTest(body):
                self.assertEqual(sums._is_tame(body, n, 2049), tame)
        # No integral is asked for of this product, and what the
        # transformation leaves sure of it is 10 digits.
        with patch.attribute(sums, "_by_integral", None):
            found = sums.another(sympy.Product(1 + sympy.exp(-sympy.sqrt(n)), (n, 1, INFINITY)), 30)[0]
        self.assertEqual(text(found)[:8], "4.711663")
        self.assertLess(found._prec, 40)

    def test_a_sum_that_ends_or_runs_both_ways_or_is_of_another_shape(self):
        self.assertEqual(text(sums.another(sympy.Sum(sympy.sqrt(n), (n, 1, 100)), 30)[0]),
                         "671.462947103147753934214096880")
        self.assertEqual(text(sums.another(sympy.Product(sympy.sqrt(n), (n, 1, 20)), 30)[0]),
                         text(sympy.N(sympy.sqrt(sympy.factorial(20)), 30)))
        # e^(−n²) over every whole number, and from −∞ to 0.
        both = sums.another(sympy.Sum(sympy.exp(-n**2), (n, -INFINITY, INFINITY)), 30)[0]
        self.assertEqual(text(both), "1.77263720482665215303125055116")
        half = sums.another(sympy.Sum(sympy.exp(-n**2), (n, -INFINITY, 0)), 30)[0]
        self.assertEqual(text(2 * half - 1), text(both))
        m = sympy.Symbol("m")
        for template in (sympy.Sum(1 / n**2, (n, sympy.Rational(1, 2), INFINITY)),
                         sympy.Sum(1 / (n * m) ** 2, (n, 1, INFINITY), (m, 1, INFINITY)),
                         sympy.Sum(sympy.sqrt(n), (n, 1, sums.LONGEST + 1))):
            with self.subTest(template):
                with self.assertRaises(NotImplementedError):
                    sums.another(template, 30)
        self.assertEqual(sums.another(sympy.Sum(sympy.Integer(0), (n, 1, INFINITY)), 30), (0, 0))
        # A term that is 0 among those that are not has no place in the transformation.
        terms = [sympy.N(sympy.sin(sympy.pi * k / 3) / k**2, 120) for k in range(1, 81)]
        with self.assertRaises(NotImplementedError):
            sums._by_transformation(terms, [sympy.Add(*terms[:count]) for count in range(1, 81)])
        # (−1)ⁿ is not smooth between the whole numbers: nothing of this is sure.
        with self.assertRaises((NotImplementedError, ArithmeticError, TypeError, ValueError)):
            sums.another(sympy.Sum((-1) ** n / sympy.sqrt(n) * sympy.sin(n), (n, 1, INFINITY)), 30)


if __name__ == "__main__":
    unittest.main()
