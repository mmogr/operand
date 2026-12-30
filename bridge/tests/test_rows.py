"""Each row of solve's method by itself (rows.py): where it says its function has a value, held to what
the function comes to, on a grid that holds the edges of its range. A range that is too wide and one that
is too narrow both fail here.

The numbers below are not worked out by the bridge. Each is f(g(w)) for a w of the grid, f the function
and g what undoes it, worked out by mpmath 1.3.0 to 50 digits and written to 10, a number made exactly
real, or exactly imaginary, where its other part was nothing beside it, so that one on a cut is on it. None
is where g(w) has no value. The function is w somewhere exactly where f(g(w)) is w."""

import unittest

import sympy

from bridge import decide, limits, rows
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

    def test_an_edge_is_told_from_what_is_beside_it_however_near_that_is(self):
        for beside, is_in in ((sympy.Rational(1, 10**40), False), (sympy.Rational(-1, 10**40), True), (0, True),
                              (sympy.exp(-300), False), (-sympy.exp(-300), True)):
            self.assertIs(rows.RECORDS[sympy.log].row.fits(sympy.I * (sympy.pi + beside)), is_in)
            self.assertIs(rows.RECORDS[sympy.asin].row.fits(HALF + beside), is_in)

    def test_a_range_is_not_guessed_where_an_edge_is_not_told_from(self):
        # Nearer π than any digits that are worked out, and not π.
        beside = 1 + sympy.exp(-10**5)
        self.assertIsNone(rows.RECORDS[sympy.log].row.fits(sympy.I * sympy.pi * beside))


class RootTests(unittest.TestCase):
    def test_a_number_is_a_root_exactly_where_it_is_the_root_of_its_power(self):
        for index, values in ROOTS.items():
            row = rows.Root(index)
            for number, value in zip(TRIED, values, strict=True):
                with self.subTest(index=index, number=number):
                    self.assertIs(row.fits(number), same(value, number))
                    self.assertEqual(row.undone(number), [number ** index])


class RowsWithNoEndTests(unittest.TestCase):
    def test_an_odd_root_of_a_name_is_the_real_one_and_is_joined_with_no_other_power(self):
        a, third = sympy.Symbol("a"), sympy.Rational(1, 3)
        root = rows.odd_root(a, 3)
        self.assertEqual([root.xreplace({a: sympy.Integer(value)}) for value in (-8, 8)], [-2, 2])
        with sympy.evaluate(False):
            below = root.xreplace({a: sympy.log(sympy.Rational(1, 2))})
        self.assertEqual(sympy.N(below, 20), -sympy.N(sympy.log(2) ** third, 20))
        self.assertEqual((root * a ** (third / 2)).atoms(rows.OddRoot), {root})
        # Of what is not real it is the principal root, and SymPy's own of what is not below 0.
        self.assertEqual(sympy.N(root.xreplace({a: sympy.I}) - sympy.I ** third, 20, chop=True), 0)
        self.assertEqual(rows.odd_root(a ** 2 + 1, 3), (a ** 2 + 1) ** third)
        self.assertEqual((rows.odd_root(8 * a, 3), rows.odd_root(root, 5)), (2 * root, rows.OddRoot(a, 15)))
        self.assertEqual((rows.odd_root(sympy.S.Zero, 3), rows.odd_root(sympy.S.Zero, 5)), (0, 0))
        self.assertEqual(rows.reduced(rows.OddRoot((a - 1) ** 3, 3)), a - 1)
        self.assertEqual((rows.reduced(root ** 4), rows.reduced(1 / root), rows.reduced(root ** 3 - a)),
                         (a * root, root ** 2 / a, 0))

    def test_an_odd_root_has_its_slope_its_power_in_lowest_terms_and_the_number_it_is_of_a_number(self):
        a, x, third = sympy.Symbol("a"), sympy.Symbol("x"), sympy.Rational(1, 3)
        root, fifth = rows.OddRoot(a, 3), rows.OddRoot(x ** 2 - 1, 5)
        # The slope SymPy has of a power, which is that of the real root where a is below 0: 1/12 at −8.
        self.assertEqual(sympy.diff(root, a), root / (3 * a))
        self.assertEqual(sympy.diff(root, a).subs(a, -8), sympy.Rational(1, 12))
        self.assertEqual(sympy.diff(fifth, x), 2 * x * fifth / (x ** 2 - 1) / 5)
        # A whole power of it is in lowest terms, as SymPy has a power to a fraction, and joins with no other.
        ninth = rows.OddRoot(a, 9)
        self.assertEqual((root ** 3, root ** 6, root ** -3, ninth ** 3, ninth ** 12),
                         (a, a ** 2, 1 / a, root, root ** 4))
        self.assertEqual((root ** 4).args, (root, 4))
        self.assertEqual((root * root ** 2, root ** 4 / root, sympy.expand((root + 1) ** 3)),
                         (a, a, a + 3 * root ** 2 + 3 * root + 1))
        # Of a number it is the number the app reads: the real root below 0, and the principal one off the line.
        self.assertEqual((rows.OddRoot(sympy.Integer(-8), 3), rows.OddRoot(-sympy.pi, 3), rows.OddRoot(sympy.I, 3)),
                         (-2, -sympy.pi ** third, sympy.I ** third))
        self.assertEqual((root.subs(a, -27), root.subs(a, -sympy.sqrt(2))), (-3, -sympy.Integer(2) ** (third / 2)))

    def test_an_odd_root_of_what_is_never_below_0_is_sympys_own_power(self):
        a, third = sympy.Symbol("a"), sympy.Rational(1, 3)
        # √a is no real number below 0 whatever a is, and √a − 1 is one where a is under 1.
        shown = [(sympy.sqrt(a), True), (sympy.sqrt(a) + 1, True), (a ** 2 + a + 1, True), (sympy.I * a, True),
                 (a, False), (sympy.sqrt(a) - 1, False), (a ** 2 - 1, False), (sympy.sin(a), False)]
        for under, never in shown:
            with self.subTest(under):
                self.assertIs(rows.is_never_below_0(under), never)
                self.assertEqual(rows.odd_root(under, 3).has(rows.OddRoot), not never)
        self.assertEqual(rows.odd_root(sympy.sqrt(a), 3), a ** (third / 2))
        # An odd root of a whole power of an odd root of what is real is that power of one root.
        self.assertEqual(rows.odd_root(rows.OddRoot(a, 5) ** -4, 3), rows.OddRoot(a, 15) ** -4)
        self.assertEqual(rows.odd_root(rows.OddRoot(a, 5) ** 12, 3), rows.OddRoot(a, 5) ** 4)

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


A = sympy.Symbol("a")


def at_least(value, bound=0):
    return decide.Asked(value, decide.GE, sympy.sympify(bound))


class NamesTests(unittest.TestCase):
    """Of a value with names in it a row says what it asks of them, each a whole statement with its bound
    and whether the bound is one of the values."""

    def asked(self, row, value=A, real=False):
        found = row.fits(value, real)
        return found if found is True or found is False else list(found)

    def test_a_real_value_is_asked_to_be_in_the_range_of_the_function(self):
        row = {function: rows.RECORDS[function].row for function in STRIPS}
        self.assertEqual(self.asked(row[sympy.asin]), [at_least(A, -HALF), decide.Asked(A, decide.LE, HALF)])
        self.assertEqual(self.asked(row[sympy.acos]), [at_least(A), decide.Asked(A, decide.LE, sympy.pi)])
        # tan⁻¹ is neither end of its range.
        self.assertEqual(self.asked(row[sympy.atan]),
                         [decide.Asked(A, decide.GT, -HALF), decide.Asked(A, decide.LT, HALF)])
        self.assertEqual(self.asked(row[sympy.acosh]), [at_least(A)])
        self.assertEqual(self.asked(rows.RECORDS[sympy.Abs].row), [at_least(A)])
        self.assertEqual(self.asked(rows.Root(4)), [at_least(A)])
        # ln, sinh⁻¹ and tanh⁻¹ are every real number somewhere, and so is an odd root.
        for whole in (row[sympy.log], row[sympy.asinh], row[sympy.atanh], rows.Root(3)):
            self.assertIs(whole.fits(A), True)

    def test_on_the_real_line_e_to_a_power_is_asked_to_be_above_0(self):
        row = rows.RECORDS[sympy.exp].row
        self.assertIs(row.fits(A), True)
        self.assertEqual(self.asked(row, real=True), [decide.Asked(A, decide.GT)])
        self.assertEqual(row.real(A / 2), [sympy.log(A / 2)])

    def test_a_statement_goes_where_it_is_shown_and_the_value_where_it_is_shown_never_to_hold(self):
        for row in (rows.Root(2), rows.RECORDS[sympy.Abs].row, rows.RECORDS[sympy.acosh].row):
            self.assertIs(row.fits(A ** 2 + 1), True)
            self.assertIs(row.fits(-sympy.exp(A)), False)
            # Not below 0 at the values tried, which shows nothing.
            self.assertEqual(len(row.fits(A + 100)), 1)
        self.assertIs(rows.RECORDS[sympy.exp].row.fits(sympy.exp(A) + 1, True), True)
        self.assertIs(rows.RECORDS[sympy.exp].row.fits(-A ** 2, True), False)
        # A number off the real line beside what is real is above nothing. i·⁴√a is 0 where a is, though
        # SymPy takes it not to be real, so nothing is shown of it.
        self.assertIs(rows.RECORDS[sympy.exp].row.fits(sympy.root(2, 7) * sympy.exp(2 * sympy.I * sympy.pi / 7) - A, True),
                      False)
        self.assertNotIn(rows.RECORDS[sympy.exp].row.fits(sympy.I * sympy.root(A, 4) - 1, True), (True, False))
        # One bound of the two is shown, and the other is of what is squared.
        self.assertEqual(self.asked(rows.RECORDS[sympy.acos].row, A ** 2),
                         [decide.Asked(A, decide.GE, -sympy.sqrt(sympy.pi)), decide.Asked(A, decide.LE, sympy.sqrt(sympy.pi))])

    def test_a_value_with_a_part_that_is_not_real_is_asked_to_be_in_the_strip(self):
        # √a is i·√(−a) where a is below 0, and ln undoes e to that where √(−a) is at most π.
        end = -sympy.pi ** 2
        ln, sine = rows.RECORDS[sympy.log].row, rows.RECORDS[sympy.asin].row
        self.assertEqual(self.asked(ln, sympy.sqrt(A)), [at_least(A, end)])
        self.assertEqual(self.asked(ln, -sympy.sqrt(A)), [decide.Asked(A, decide.GT, end)])
        # Along the axis there is no end to what sin⁻¹ is, but at each end of its range.
        self.assertEqual(self.asked(sine, sympy.sqrt(A)), [decide.Asked(A, decide.LE, HALF ** 2)])
        self.assertIs(ln.fits(A + 3 * sympy.I), True)
        self.assertIs(ln.fits(A + 4 * sympy.I), False)
        self.assertIs(ln.fits(A - sympy.pi * sympy.I), False)
        self.assertEqual(self.asked(rows.Root(2), 1 - sympy.sqrt(A)), [decide.Asked(A, decide.LE, 1)])

    def test_e_to_i_times_a_real_number_is_never_off_the_circle_of_size_1(self):
        turned = rows.RECORDS[sympy.exp].row.is_turned_to
        for value in (0, 2, -HALF, 1 + sympy.I, 2 + sympy.sqrt(3), sympy.I / 2):
            self.assertIs(turned(sympy.Integer(0) + value), False, value)
        # Of size 1, or not told from that, and with a name in it nothing is said.
        for value in (sympy.Integer(-1), (sympy.sqrt(3) + sympy.I) / 2, 1 + sympy.Rational(1, 10 ** 40), A):
            self.assertIsNone(turned(value), value)

    def test_a_value_is_asked_for_as_one_quotient_where_that_shows_it(self):
        self.assertIs(rows.Root(2).fits((-A - 1 / A) / A), False)

    def test_a_value_that_is_not_shown_to_be_real_is_undecided(self):
        for value in (sympy.sin(sympy.log(A)), sympy.asin(A) + sympy.log(A)):
            for function in STRIPS:
                found = rows.RECORDS[function].row.fits(value)
                self.assertTrue(found is None or decide.is_unsaid(found), (function, value))
