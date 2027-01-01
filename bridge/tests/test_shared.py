"""Powers of one thing to decimals, each written by a few of them (bridge/shared.py)."""

import unittest

import sympy
from sympy import E, Rational, exp, sqrt

from bridge import shared

A, B = sympy.symbols("a b")


def raised(base, thousandths):
    return sympy.Pow(base, Rational(thousandths, 1000))


class SharedTests(unittest.TestCase):
    def test_what_is_put_is_the_value_again_with_the_powers_back(self):
        for values in ([raised(E, -693), raised(E, -1386), raised(E, 347)], [raised(10, 699), raised(10, 301), A * raised(2, 77)],
                       [exp(Rational(-693, 1000) * A) + B, exp(Rational(-1386, 1000) * A)], [raised(E, 798), raised(E, 693), raised(E, 105)],
                       [1 / (A - raised(E, 231)), sqrt(2), E ** 2]):
            with self.subTest(values):
                powers = shared.Shared(values)
                put = [powers.put(value) for value in values]
                self.assertEqual([powers.back(value) for value in put], values)
                self.assertTrue(powers)

    def test_what_is_so_of_the_powers_is_so_of_their_symbols(self):
        half, whole = raised(E, -693), raised(E, -1386)
        powers = shared.Shared([half, whole])
        self.assertEqual(powers.put(half) ** 2, powers.put(whole))
        powers = shared.Shared([raised(10, 699), raised(10, 301)])
        self.assertEqual(sympy.expand(powers.put(raised(10, 699)) * powers.put(raised(10, 301))), 10)

    def test_powers_of_e_to_tenths_are_of_one_symbol(self):
        value = -A ** 2 * raised(E, 1200) - E * A ** 2 + A ** 2 * raised(E, 1300) + A * raised(E, 400) + A * raised(E, 500) - 1
        self.assertEqual(len(shared.Shared([value]).put(value).free_symbols), 2)

    def test_a_root_beside_a_decimal_power_of_its_number_is_of_the_same_symbol(self):
        value = A * raised(2, 150) + B * sympy.root(2, 4) + sympy.sqrt(6)
        powers = shared.Shared([value])
        self.assertEqual(len(powers.put(value).free_symbols - {A, B}), 1)
        self.assertEqual(powers.back(powers.put(value)), value)
        self.assertFalse(shared.Shared([A + B * sympy.root(2, 4) + sympy.sqrt(6)]))

    def test_a_small_power_is_left_as_it_is(self):
        for value in (E ** 2 + A, sqrt(2) * A, sympy.Pow(2, Rational(1, 12)), exp(2 * A) + exp(A), sympy.Integer(3)):
            with self.subTest(value):
                self.assertFalse(shared.Shared([value]))
                self.assertEqual(shared.factor_list(value), sympy.factor_list(value))

    def test_factors_are_those_of_the_symbols_and_come_to_the_value(self):
        for value, count in ((A ** 2 - raised(E, 1386), 1), ((A - raised(E, 347)) * (A + raised(E, 693)), 2),
                             ((A - B * raised(E, 231)) * (B + raised(E, -1386)), 2), (raised(10, 301) * A - 10, 1)):
            with self.subTest(value):
                number, found = shared.factor_list(sympy.expand(value))
                self.assertEqual(sympy.expand(number * sympy.Mul(*(factor ** times for factor, times in found)) - value), 0)
                self.assertEqual(len(found), count)

    def test_no_power_is_larger_than_it_has_to_be(self):
        self.assertEqual(shared.at_its_least(A * raised(E, 17693) - 2 * raised(E, 17000)), A * raised(E, 693) - 2)
        self.assertEqual(shared.at_its_least(A * E ** 3 - E ** 2), A * E ** 3 - E ** 2)
        _, ((factor, _),) = shared.factor_list(A * raised(E, -693) + raised(E, -1386) * 3 + raised(E, -231))
        self.assertEqual(shared.at_its_least(factor), factor)

    def test_what_would_take_long_is_told_by_its_size(self):
        self.assertTrue(shared.is_small(raised(E, 693) * A + B))
        self.assertTrue(shared.is_small((A + B) ** 90))
        self.assertFalse(shared.is_small((raised(E, 693) * A + B + raised(E, 347)) ** 30))
        self.assertFalse(shared.is_small(sympy.Add(*(raised(E, 1000 + count ** 3) * sympy.Symbol("a%d" % count) for count in range(1, 6)))))

    def test_a_power_with_a_letter_that_is_divided_by_is_a_factor(self):
        number, found = shared.factor_list(A * exp(Rational(-693, 1000) * B))
        self.assertEqual(number * sympy.Mul(*(factor ** times for factor, times in found)), A * exp(Rational(-693, 1000) * B))
        self.assertIn((exp(Rational(-693, 1000) * B), 1), found)
