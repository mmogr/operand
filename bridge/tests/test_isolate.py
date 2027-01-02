"""The roots of a polynomial over the rationals as isolate.py gives them, held to
workings of its own at many more digits."""

import unittest

import sympy

from bridge import decimals, isolate
from bridge.sentences import Failed
from bridge.tests import patch
from bridge.tests.test_bounds import Chance

X = sympy.Symbol("x")
DIGITS = 30


def polynomial(expression):
    return sympy.Poly(expression, X, domain="QQ")


def coefficients(chance, kind):
    count = chance.randint(3, 8)
    if kind == "small":
        found = [chance.randint(-9, 9) for _ in range(count)]
    elif kind == "far apart":
        found = [chance.choice([-1, 1]) * chance.randint(1, 9) * 10 ** chance.randint(0, 25) for _ in range(count)]
    else:
        # Roots that are nearly rational, and may be nearly the same.
        whole = polynomial(1)
        for _ in range(count - 1):
            whole *= polynomial(X - sympy.Rational(chance.randint(-9, 9), chance.randint(1, 4)))
        found = (whole + sympy.Rational(1, 10 ** chance.randint(3, 40))).all_coeffs()
    return found if found[0] else [1] + found[1:]


class PolynomialTests(unittest.TestCase):
    def test_a_polynomial_is_read_as_it_was_typed(self):
        with sympy.evaluate(False):
            typed = sympy.Add(sympy.Add(4, sympy.Mul(-1, X**4)), sympy.Mul(-1, X))
            over = sympy.Mul(sympy.Add(X, 1)**2, sympy.Pow(3, -1))
        self.assertEqual(isolate.polynomial(typed, X), polynomial(4 - X**4 - X))
        self.assertEqual(isolate.polynomial(over, X), polynomial((X + 1)**2 / 3))

    def test_anything_else_is_none(self):
        a = sympy.Symbol("a")
        with sympy.evaluate(False):
            cancelled = sympy.Mul(X**2, sympy.Pow(X, -1))
        for value in (cancelled, 1 / X, X**a, a * X, sympy.sqrt(2) * X, sympy.sqrt(X), sympy.sin(X), abs(X),
                      sympy.Integer(3), X**(isolate.MOST_DEGREE + 1), (X + 1)**10**6, (X**2 + 1)**isolate.MOST_DEGREE):
            with self.subTest(value):
                self.assertIsNone(isolate.polynomial(value, X))


class HeldTests(unittest.TestCase):
    def test_a_root_with_no_writing_is_held_and_has_its_decimals_by_the_one_way(self):
        whole = sympy.Poly(X**9 + X - 1, X, domain="QQ")
        held = isolate.held(whole)
        self.assertEqual(len(set(held)), 9)
        self.assertEqual([root.is_real for root in held].count(True), 1)
        for root in held:
            self.assertFalse(root.free_symbols)
            # To 100 digits it is a root, and so is SymPy's own of the same number, by the same steps.
            self.assertLess(abs(decimals.worked(root**9 + root - 1, 100)), sympy.Rational(1, 10**95))
            near = [abs(decimals.worked(other - root, 60)) < sympy.Rational(1, 10**50) for other in whole.all_roots()]
            self.assertEqual(near.count(True), 1)
        (real,) = (root for root in held if root.is_real)
        # e to it is the real solution of (ln x)⁹ + ln x = 1, as mpmath has it by itself.
        self.assertEqual(str(decimals.worked(sympy.exp(real), 30)), "2.28028529204794564633242980070")
        # A quadratic with one for a coefficient is a polynomial.
        self.assertEqual(sympy.Poly(X**2 - 2 * real * X + 1, X).degree(), 2)

    def test_the_roots_of_a_polynomial_of_real_numbers_are_each_in_a_disc_of_its_own(self):
        chance = Chance(474)
        numbers = (sympy.pi, sympy.E, sympy.sqrt(2), sympy.log(2), 1 / sympy.pi, sympy.root(5, 3), sympy.Rational(2, 7))
        for _ in range(12):
            whole = sympy.Poly([chance.choice([-1, 1]) * chance.choice(numbers) * chance.randint(1, 9)
                                for _ in range(chance.randint(4, 8))], X, domain="EX")
            held = isolate.held(whole)
            self.assertEqual(len(set(held)), whole.degree(), whole)
            # On the real line as many as Sturm's count of a polynomial of fractions too near it for one to be lost.
            near = sympy.Poly([sympy.Rational(str(sympy.N(times, 60))) for times in whole.all_coeffs()], X)
            self.assertEqual([root.is_real for root in held].count(True), near.count_roots(), whole)
            for root in held:
                self.assertLess(abs(whole.as_expr().subs(X, decimals.worked(root, 80)).evalf(60)), sympy.Rational(1, 10**45))

    def test_a_root_that_is_one_twice_is_not_told_apart(self):
        whole = sympy.Poly(sympy.expand((X - sympy.pi) ** 2 * (X ** 2 + X + sympy.E)), X, domain="EX")
        with self.assertRaises(Failed):
            isolate.held(whole)
        # So near each other that they are told apart by 100 digits alone.
        near = sympy.Poly(sympy.expand((X - sympy.pi) * (X - sympy.pi - sympy.Rational(1, 10**30)) * (X ** 2 + X + sympy.E)),
                          X, domain="EX")
        self.assertEqual([root.is_real for root in isolate.held(near)].count(True), 2)


class RootTests(unittest.TestCase):
    def test_every_digit_is_the_roots(self):
        chance, seen = Chance(397), 0
        for turn in range(60):
            whole = polynomial(sympy.Poly(coefficients(chance, ("small", "far apart", "near")[turn % 3]), X).as_expr())
            if whole.degree() < 1:
                continue
            found = isolate.roots(whole, DIGITS)
            self.assertEqual(sum(times for _, _, times, _ in found), whole.degree(), whole)
            step = (whole.sqf_part() / whole.sqf_part().diff()).as_expr() if whole.sqf_part().degree() > 1 else X
            for exact, decimal, _, _ in found:
                if exact is not None:
                    self.assertEqual(sympy.expand(whole.as_expr().subs(X, exact)), 0)
                    continue
                # Newton's method from the decimal settles within half of one in
                # its last digit.
                near = sympy.N(decimal, 200)
                for _ in range(6):
                    near = sympy.N(near - step.subs(X, near), 200)
                for part, true in zip(decimal.as_real_imag(), near.as_real_imag()):
                    # The digits as written, which the Float is only nearest to.
                    written = sympy.Rational(str(part))
                    last = decimals.last_place(part) if part else sympy.Rational(1, 10**100)
                    self.assertLessEqual(abs(sympy.Rational(true) - written), last / 2, (whole, decimal))
                    seen += 1
        self.assertGreater(seen, 200)

    def test_a_root_with_rational_parts_is_exact_and_every_other_is_not(self):
        cubic = X**3 - 3 * X + 1
        for factor, expected in ((2 * X - 3, [sympy.Rational(3, 2)]), (X, [0]), (X**2 - X + sympy.Rational(5, 2), [
                sympy.Rational(1, 2) - 3 * sympy.I / 2, sympy.Rational(1, 2) + 3 * sympy.I / 2])):
            for times in (1, 3):
                found = isolate.roots(polynomial(factor**times * cubic), DIGITS)
                with self.subTest(factor=factor, times=times):
                    self.assertEqual([root for root, _, _, _ in found if root is not None], expected)
                    self.assertEqual([count for root, _, count, _ in found], [
                        times if root is not None else 1 for root, _, _, _ in found])
        self.assertEqual({root for root, _, _, _ in isolate.roots(polynomial((X**2 - 2) * (X**2 + 2)), DIGITS)}, {None})

    def test_a_part_that_is_0_is_0_and_one_that_is_small_is_not(self):
        def parts(expression):
            return [decimal.as_real_imag() for _, decimal, _, _ in isolate.roots(polynomial(expression), DIGITS)]
        self.assertEqual([real == 0 for real, _ in parts(X**4 + 3 * X**2 + 1)], [True] * 4)
        self.assertEqual([imaginary == 0 for _, imaginary in parts(X**3 - 3 * X + 1)], [True] * 3)
        for power in (30, 100, 400):
            small = sympy.Rational(1, 10**power)
            for real, imaginary in parts((X - 1)**2 + 2 * small):
                self.assertEqual((real, imaginary != 0), (sympy.Float(1, DIGITS), True), power)
            # The real part of two of these is about half of `small`.
            found = [real for real, imaginary in parts(X**3 + X**2 * small + X + 2 * small) if imaginary != 0]
            self.assertEqual([real > 0 for real in found], [True, True], power)

    def test_numbers_that_are_near_no_root_show_none(self):
        # Whatever SymPy gives for the numbers near the roots, a decimal comes
        # only of one shown to be near one.
        for wrong in ([1, 2, 3], [1, 1, 1], [sympy.Float(1.5), sympy.Float(0.3), sympy.Float(-1.9)]):
            with self.subTest(wrong), patch.attribute(sympy.Poly, "nroots", lambda *_, **__: list(map(sympy.Float, wrong))):
                with self.assertRaises(isolate.Failed):
                    isolate.roots(polynomial(X**3 - 3 * X + 1), DIGITS)

    def test_a_decimal_is_shown_only_where_it_is_a_roots_to_its_last_digit(self):
        # The last two are steep: at 30 right digits of their roots they are far
        # from 0. Of each root a step of one in the last digit is refused, and
        # so is a number near another root or near none.
        steep = sympy.prod(X - 100 * place for place in range(1, 6)) - 1
        for expression in (X**3 - 3 * X + 1, X**4 + 3 * X**2 + 1, X**5 - X + 1, steep, X**5 - 2 * (1000 * X - 1)**2):
            factor = polynomial(expression)
            found = isolate.roots(factor, DIGITS)
            self.assertEqual(len(found), factor.degree())
            for place, (_, decimal, _, (_, near)) in enumerate(found):
                self.assertTrue(isolate.is_root_to_last_place(factor, near, decimal))
                other = found[place - 1][3][1]
                far = tuple(part + 1 for part in near)
                self.assertFalse(isolate.is_root_to_last_place(factor, other, decimal))
                self.assertFalse(isolate.is_root_to_last_place(factor, far, decimal))
                real, imaginary = decimal.as_real_imag()
                for part, unit in ((real, 1), (imaginary, sympy.I)):
                    for way in (-1, 1):
                        wrong = decimal + way * unit * decimals.last_place(part)
                        if part == 0:
                            wrong = decimal + way * unit * sympy.Float("1e-90", DIGITS)
                        for hint in (near, tuple(sympy.Rational(each) for each in wrong.as_real_imag())):
                            with self.subTest(expression=expression, wrong=wrong):
                                self.assertFalse(isolate.is_root_to_last_place(factor, hint, wrong))

    def test_a_part_is_shown_to_be_0_only_where_a_roots_is(self):
        # The roots are 1 ± 10⁻⁵⁰i and ±i + 10⁻⁵⁰.
        tiny, one = sympy.Rational(1, 10**50), sympy.Float(1, DIGITS)
        beside = polynomial((X - 1)**2 + tiny**2)
        above = polynomial((X - tiny)**2 + 1)
        for near in ((sympy.Integer(1), sympy.S.Zero), (sympy.Integer(1), tiny), (1 + tiny, sympy.S.Zero)):
            self.assertFalse(isolate.is_root_to_last_place(beside, near, one))
        for near in ((sympy.S.Zero, sympy.Integer(1)), (tiny, sympy.Integer(1))):
            self.assertFalse(isolate.is_root_to_last_place(above, near, one * sympy.I))
        self.assertTrue(isolate.is_root_to_last_place(beside, (sympy.Integer(1), tiny), one + sympy.Float("1e-50", 30) * sympy.I))

    def test_numbers_known_near_the_roots_are_made_nearer_and_are_not_believed(self):
        for expression in (X**5 - X - 1, X**4 - 2, X**2 + 10**20 * X + 3, X**3 - 10**30 * X + 1):
            factor = polynomial(expression)
            known = [at for at, _ in isolate.discs(factor, DIGITS)]
            fine = isolate.discs(factor, 200)
            for near in (known, [known[0]] * len(known), [(one + 1, other) for one, other in known]):
                with self.subTest(expression=expression, near=near):
                    found = isolate.discs(factor, 200, near)
                    self.assertEqual(len(found), len(fine))
                    for (real, imaginary), radius in fine:
                        beside = [one for (one, other), wide in found
                                  if (one - real)**2 + (other - imaginary)**2 <= (radius + wide)**2]
                        self.assertEqual(len(beside), 1)

    def test_the_decimal_of_a_span_is_the_one_both_ends_have(self):
        third = sympy.Rational(1, 3)
        for low, high, digits, expected in (
                (third, third + sympy.Rational(1, 10**9), 5, "0.33333"), (-third - sympy.Rational(1, 10**9), -third, 5, "-0.33333"),
                (sympy.Rational(99999, 10**4), sympy.Rational(99999, 10**4), 3, "10.0"),
                (sympy.Rational(12345, 1), sympy.Rational(12345, 1), 4, "12350")):
            with self.subTest(low):
                self.assertEqual(decimals.of_all_between(low, high, digits), sympy.Float(expected, digits))
        for low, high in ((-third, third), (sympy.Integer(0), third), (sympy.Rational(124, 100), sympy.Rational(126, 100))):
            with self.subTest(low):
                self.assertIsNone(decimals.of_all_between(low, high, 2))


if __name__ == "__main__":
    unittest.main()
