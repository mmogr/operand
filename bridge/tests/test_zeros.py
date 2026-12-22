"""An equation is said to have no solution that is not real only when each
factor of the difference of its sides is one whose zeros are all real."""

import unittest

import sympy

from bridge import zeros

x = sympy.Symbol("x")
sin, cos, tan, cot, pi = sympy.sin, sympy.cos, sympy.tan, sympy.cot, sympy.pi
half = sympy.Rational(1, 2)


class ZerosTests(unittest.TestCase):
    def test_waves_at_a_real_level_within_their_range_have_only_real_zeros(self):
        for difference in (
                sin(x), cos(x), sin(x) - half, cos(2 * x + 1) + 1, 3 * sin(x / 2) - 3, tan(x) - 5, cot(x) + 7,
                sin(pi * x / 180) - half, 2 * sin(x) * cos(x), sin(x)**2 - 1, cos(x)**2 - sympy.Rational(1, 4),
                x * sin(x), (x - 1) * sin(x), (x**2 - 4) * sin(x), sin(x) / x, sympy.exp(x) * sin(x), tan(x) * cos(x),
                sin(x) / (sin(x) - half), (x**3 - 3 * x + 1) * cos(x), 2 * sin(x)**2 - sin(x), sin(x)**3):
            with self.subTest(difference):
                self.assertTrue(zeros.all_real(difference, x))

    def test_what_may_be_0_off_the_real_line_is_not_said_to_be_real(self):
        for difference in (
                sin(x) - 2, cos(x) + sympy.Rational(3, 2), (sin(x) - 2) * sin(x), (x**2 + 1) * sin(x),
                (x**3 - 1) * sin(x), sin(x)**2 - 4, sin(x) - sympy.I, tan(x) - sympy.I,
                # Sums of waves, and a wave of what is not a real multiple of x.
                sin(x) - cos(x), sin(x) + cos(x) - 1, sin(x) + sin(3 * x), sin(x) - sin(2 * x), sin(x**2),
                sin(sympy.I * x), sympy.sec(x) - 2, sympy.cosh(x) * sin(x), x + sin(x), sin(x) * (sympy.exp(x) - 2)):
            with self.subTest(difference):
                self.assertFalse(zeros.all_real(difference, x))


if __name__ == "__main__":
    unittest.main()
