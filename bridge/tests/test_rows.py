"""Each row of solve's method by itself (rows.py): where it says its function has a value, held to what
the function comes to, on a grid that holds the edges of its range. A range that is too wide and one that
is too narrow both fail here.

The numbers below are not worked out by the bridge. Each is f(g(w)) for a w of the grid, f the function
and g what undoes it, worked out by mpmath 1.3.0 to 50 digits and written to 10, a number made exactly
real, or exactly imaginary, where its other part was nothing beside it, so that one on a cut is on it. None
is where g(w) has no value. The function is w somewhere exactly where f(g(w)) is w."""

import unittest

import sympy

from bridge import limits, rows
from bridge.tests import patch

HALF = sympy.pi / 2
# The grid of a strip: across it, below the axis, on it and above; along it, each end and a seventh to
# each side of it.
ACROSS = (sympy.Rational(-3, 2), sympy.S.Zero, sympy.Rational(2, 3))
BESIDE = (sympy.Rational(-1, 7), sympy.S.Zero, sympy.Rational(1, 7))
# f(g(w)) at each w of the grid, across first, as (real part, imaginary part).
STRIPS = {
    sympy.log: [
        (-1.5, 2.998735511), (-1.5, 3.141592654), (-1.5, -2.998735511), (-1.5, 2.998735511),
        (-1.5, 3.141592654), (-1.5, -2.998735511), (0.0, 2.998735511), (0.0, 3.141592654), (0.0, -2.998735511),
        (0.0, 2.998735511), (0.0, 3.141592654), (0.0, -2.998735511), (0.6666666667, 2.998735511),
        (0.6666666667, 3.141592654), (0.6666666667, -2.998735511), (0.6666666667, 2.998735511),
        (0.6666666667, 3.141592654), (0.6666666667, -2.998735511),
    ],
    sympy.asin: [
        (-1.427939184, 1.5), (-1.570796327, 1.5), (-1.427939184, -1.5), (1.427939184, -1.5),
        (1.570796327, -1.5), (1.427939184, 1.5), (-1.427939184, 0.0), (-1.570796327, 0.0), (-1.427939184, 0.0),
        (1.427939184, 0.0), (1.570796327, 0.0), (1.427939184, 0.0), (-1.427939184, -0.6666666667),
        (-1.570796327, 0.6666666667), (-1.427939184, 0.6666666667), (1.427939184, 0.6666666667),
        (1.570796327, -0.6666666667), (1.427939184, -0.6666666667),
    ],
    sympy.acos: [
        (0.1428571429, 1.5), (0.0, 1.5), (0.1428571429, -1.5), (2.998735511, -1.5), (3.141592654, -1.5),
        (2.998735511, 1.5), (0.1428571429, 0.0), (0.0, 0.0), (0.1428571429, 0.0), (2.998735511, 0.0),
        (3.141592654, 0.0), (2.998735511, 0.0), (0.1428571429, -0.6666666667), (0.0, 0.6666666667),
        (0.1428571429, 0.6666666667), (2.998735511, 0.6666666667), (3.141592654, -0.6666666667),
        (2.998735511, -0.6666666667),
    ],
    sympy.atan: [
        (1.427939184, -1.5), (-1.570796327, -1.5), (-1.427939184, -1.5), (1.427939184, -1.5),
        (-1.570796327, -1.5), (-1.427939184, -1.5), (1.427939184, 0.0), None, (-1.427939184, 0.0),
        (1.427939184, 0.0), None, (-1.427939184, 0.0), (1.427939184, 0.6666666667), (1.570796327, 0.6666666667),
        (-1.427939184, 0.6666666667), (1.427939184, 0.6666666667), (1.570796327, 0.6666666667),
        (-1.427939184, 0.6666666667),
    ],
    sympy.asinh: [
        (1.5, -1.427939184), (-1.5, -1.570796327), (-1.5, -1.427939184), (-1.5, 1.427939184),
        (1.5, 1.570796327), (1.5, 1.427939184), (0.0, -1.427939184), (0.0, -1.570796327), (0.0, -1.427939184),
        (0.0, 1.427939184), (0.0, 1.570796327), (0.0, 1.427939184), (-0.6666666667, -1.427939184),
        (-0.6666666667, -1.570796327), (0.6666666667, -1.427939184), (0.6666666667, 1.427939184),
        (0.6666666667, 1.570796327), (-0.6666666667, 1.427939184),
    ],
    sympy.atanh: [
        (-1.5, 1.427939184), (-1.5, 1.570796327), (-1.5, -1.427939184), (-1.5, 1.427939184),
        (-1.5, 1.570796327), (-1.5, -1.427939184), (0.0, 1.427939184), None, (0.0, -1.427939184),
        (0.0, 1.427939184), None, (0.0, -1.427939184), (0.6666666667, 1.427939184),
        (0.6666666667, -1.570796327), (0.6666666667, -1.427939184), (0.6666666667, 1.427939184),
        (0.6666666667, -1.570796327), (0.6666666667, -1.427939184),
    ],
    sympy.acosh: [
        (1.5, -2.998735511), (1.5, 3.141592654), (1.5, 2.998735511), (1.5, -2.998735511), (1.5, 3.141592654),
        (1.5, 2.998735511), (0.0, 2.998735511), (0.0, 3.141592654), (0.0, 2.998735511), (0.0, 2.998735511),
        (0.0, 3.141592654), (0.0, 2.998735511), (0.6666666667, 2.998735511), (0.6666666667, 3.141592654),
        (0.6666666667, -2.998735511), (0.6666666667, 2.998735511), (0.6666666667, 3.141592654),
        (0.6666666667, -2.998735511),
    ],
}
# The numbers a root is tried at: 0, the real line, each edge of the roots of index 2, 3 and 4, and a
# little to each side of it.
TRIED = (
    sympy.S.Zero, sympy.Integer(2), sympy.Integer(-2), sympy.I, -sympy.I, 1 + sympy.I, 1 - sympy.I,
    -1 + sympy.I / 3, sympy.Rational(1, 10) + sympy.I, sympy.Rational(-1, 10) + sympy.I,
    sympy.Rational(1, 10) - sympy.I, sympy.Rational(-1, 10) - sympy.I, 1 + sympy.sqrt(3) * sympy.I,
    1 - sympy.sqrt(3) * sympy.I, 1 + sympy.Rational(7, 4) * sympy.I, 1 + sympy.Rational(17, 10) * sympy.I,
    1 - sympy.Rational(17, 10) * sympy.I, -1 + sympy.I, 3 * sympy.I)
# The root of index q of w to the power q, as the app reads a root, at each of them.
ROOTS = {
    2: [
        (0.0, 0.0), (2.0, 0.0), (2.0, 0.0), (0.0, 1.0), (0.0, 1.0), (1.0, 1.0), (1.0, -1.0),
        (1.0, -0.3333333333), (0.1, 1.0), (0.1, -1.0), (0.1, -1.0), (0.1, 1.0), (1.0, 1.732050808),
        (1.0, -1.732050808), (1.0, 1.75), (1.0, 1.7), (1.0, -1.7), (1.0, -1.0), (0.0, 3.0),
    ],
    3: [
        (0.0, 0.0), (2.0, 0.0), (-2.0, 0.0), (0.8660254038, -0.5), (0.8660254038, 0.5), (1.0, 1.0), (1.0, -1.0),
        (0.7886751346, 0.6993587371), (0.8160254038, -0.5866025404), (0.9160254038, -0.4133974596),
        (0.8160254038, 0.5866025404), (0.9160254038, 0.4133974596), (-2.0, 0.0), (-2.0, 0.0),
        (1.015544457, -1.741025404), (1.0, 1.7), (1.0, -1.7), (1.366025404, 0.3660254038), (2.598076211, -1.5),
    ],
    4: [
        (0.0, 0.0), (2.0, 0.0), (2.0, 0.0), (1.0, 0.0), (1.0, 0.0), (1.0, 1.0), (1.0, 1.0),
        (1.0, -0.3333333333), (1.0, -0.1), (1.0, 0.1), (1.0, 0.1), (1.0, -0.1), (1.732050808, -1.0),
        (1.732050808, 1.0), (1.75, -1.0), (1.7, -1.0), (1.7, 1.0), (1.0, 1.0), (3.0, 0.0),
    ],
}
NEAR = 1e-8


def same(value, number):
    """Whether what mpmath made of a number is the number."""
    return value is not None and abs(complex(*value) - complex(sympy.N(number, 20))) < NEAR


class StripTests(unittest.TestCase):
    def test_each_function_is_a_number_exactly_where_undoing_it_and_doing_it_gives_the_number(self):
        for function, values in STRIPS.items():
            row = rows.RECORDS[function].row
            grid = [(across, beside + end) for across in ACROSS for end in (row.low, row.high) for beside in BESIDE]
            self.assertEqual(len(grid), len(values))
            for (across, along), value in zip(grid, values):
                number = across + along * sympy.I if row.of_imaginary else along + across * sympy.I
                with self.subTest(function=function.__name__, number=number):
                    self.assertIs(row.fits(number), same(value, number))

    def test_each_function_undoes_what_its_row_undoes_it_to(self):
        for function, row in ((function, rows.RECORDS[function].row) for function in STRIPS):
            for number in (sympy.Rational(1, 3), sympy.Rational(1, 4) + sympy.I / 5):
                with self.subTest(function=function.__name__, number=number):
                    self.assertTrue(row.fits(number))
                    (undone,) = row.undone(number)
                    self.assertLess(abs(sympy.N(function(undone) - number, 30)), NEAR)

    def test_a_range_is_not_guessed_where_an_edge_is_not_told_from(self):
        # Past π by less than the decimals show, and not π.
        for beside in (sympy.Rational(1, 10**40), sympy.Rational(-1, 10**40)):
            self.assertIsNone(rows.RECORDS[sympy.log].row.fits(sympy.I * (sympy.pi + beside)))
            self.assertIsNone(rows.RECORDS[sympy.asin].row.fits(HALF + beside))


class RootTests(unittest.TestCase):
    def test_a_number_is_a_root_exactly_where_it_is_the_root_of_its_power(self):
        for index, values in ROOTS.items():
            row = rows.Root(index)
            for number, value in zip(TRIED, values, strict=True):
                with self.subTest(index=index, number=number):
                    self.assertIs(row.fits(number), same(value, number))
                    self.assertEqual(row.undone(number), [number ** index])


class RowsWithNoEndTests(unittest.TestCase):
    def test_e_to_a_power_is_never_0_and_is_real_only_above_0(self):
        row = rows.RECORDS[sympy.exp].row
        self.assertFalse(row.fits(sympy.S.Zero))
        self.assertFalse(row.fits(sympy.log(4) - 2 * sympy.log(2)))
        for number in (sympy.Integer(-2), sympy.I, sympy.Rational(1, 3)):
            self.assertTrue(row.fits(number))
        self.assertEqual(row.real(sympy.Integer(5)), [sympy.log(5)])
        for number in (sympy.Integer(-2), sympy.S.Zero, 1 + sympy.I):
            self.assertEqual(row.real(number), [])

    def test_an_absolute_value_is_never_below_0_or_off_the_real_line(self):
        row = rows.RECORDS[sympy.Abs].row
        for number, fits in ((sympy.Integer(-2), False), (sympy.I, False), (1 - sympy.I, False), (sympy.S.Zero, True),
                             (sympy.Rational(3, 2), True), (sympy.sqrt(2) - 1, True), (1 - sympy.sqrt(2), False)):
            self.assertIs(row.fits(number), fits)
        self.assertEqual(row.real(sympy.Rational(3, 2)), [sympy.Rational(3, 2), sympy.Rational(-3, 2)])
        self.assertEqual(row.real(sympy.S.Zero), [sympy.S.Zero])

    def test_sin_and_cos_are_from_minus_1_to_1_on_the_real_line(self):
        for row in (rows.RECORDS[sympy.sin].on_the_line, rows.RECORDS[sympy.cos].on_the_line):
            for number in (sympy.Integer(2), sympy.Rational(-11, 10), sympy.I, 1 + sympy.I / 100):
                self.assertEqual(row.real(number), [])
            for number in (sympy.S.Zero, sympy.Integer(1), sympy.Integer(-1), sympy.Rational(1, 2)):
                with self.assertRaises(rows.Declined):
                    row.real(number)


class PartsTests(unittest.TestCase):
    def test_a_part_is_written_out_only_where_its_decimals_do_not_say(self):
        def refused(_):
            raise AssertionError

        with patch.attribute(rows, "PARTS", (refused, refused)):
            for function in STRIPS:
                self.assertTrue(rows.RECORDS[function].row.fits(sympy.Rational(1, 3) + sympy.I / 5))
            self.assertFalse(rows.RECORDS[sympy.log].row.fits(4 * sympy.I))
            with self.assertRaises(AssertionError):
                rows.RECORDS[sympy.log].row.fits(sympy.I * sympy.pi)

    def test_what_undoes_a_function_is_left_as_it_is_of_a_long_number(self):
        row = rows.RECORDS[sympy.log].row
        self.assertEqual(row.undone(sympy.log(2, evaluate=False)), [2])
        long = sympy.log(sum(sympy.sqrt(prime) for prime in sympy.primerange(50)))
        self.assertGreater(sympy.count_ops(long), limits.MOST_BUILT)
        self.assertEqual(row.undone(long), [sympy.exp(long, evaluate=False)])
        self.assertIsInstance(row.undone(long)[0], sympy.exp)


class NamesTests(unittest.TestCase):
    def test_with_names_a_range_is_not_decided(self):
        name = sympy.Symbol("a")
        ranged = [rows.RECORDS[function].row for function in STRIPS]
        for row in ranged + [rows.Root(2), rows.Root(3), rows.RECORDS[sympy.Abs].row]:
            self.assertIsNone(row.fits(name))
            self.assertIsNone(row.fits(name ** 2 + sympy.I))
        self.assertTrue(rows.RECORDS[sympy.exp].row.fits(name))
