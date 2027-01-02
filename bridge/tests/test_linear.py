"""Elimination without fractions over the kinds of number in a system (bridge/linear.py)."""

import unittest

import sympy
from sympy import E, I, Rational, cos, cosh, exp, log, pi, root, sin, sinh, sqrt

from bridge import decide, factors, linear
from bridge.sentences import Failed
from bridge.tests import patch

A, B = sympy.symbols("a b")


def worked(rows, letters=()):
    kinds = linear.Kinds([sympy.sympify(entry) for row in rows for entry in row], set(letters))
    quotients = [[kinds.quotient(sympy.sympify(entry)) for entry in row] for row in rows]
    return linear.Worked(kinds, [[over for over, _ in row] for row in quotients], range(len(rows[0]) - 1))


def solution(found):
    """What each unknown with a pivot is where those left free are 0."""
    return {column: found.kinds.over(found.rows[row][-1], found.divisor) for column, row in found.pivots}


class LinearTests(unittest.TestCase):
    def setUp(self):
        decide.forget()

    def test_numbers_are_written_by_ones_with_no_factor_in_common(self):
        self.assertEqual(factors.with_none_in_common([6, 2]), [2, 3])
        self.assertEqual(factors.with_none_in_common([12, 18]), [2, 3])
        self.assertEqual(factors.with_none_in_common([1, 36, 35]), [6, 35])
        self.assertEqual(factors.with_none_in_common([10 ** 40 + 1]), [10 ** 40 + 1])

    def test_a_value_is_the_quotient_of_the_two_polynomials_it_is_read_as(self):
        for value in (Rational(3, 7), sqrt(2) + sqrt(3) * sqrt(6), 1 / (1 + sqrt(2)), root(2, 3) ** 2 / 5, root(Rational(8, 27), 6),
                      log(6) - log(2) * log(Rational(2, 3)), pi * E ** 2 / (3 + E), exp(2 * A + 1) / exp(A), (A + I) ** 3 / (A - B),
                      2 ** (A + 2) + 2 ** (A / 2), sqrt(A) ** 3 * sin(A), sqrt(3 + 2 * sqrt(2)), 1 / (sqrt(2) + root(2, 3) + I)):
            with self.subTest(value):
                kinds = linear.Kinds([value], value.free_symbols)
                over, under = kinds.quotient(value)
                made = (kinds.over(over, under) - value).subs({A: Rational(7, 5), B: Rational(4, 9)})
                self.assertLess(abs(sympy.N(made, 40)), 10 ** -30)

    def test_what_is_0_in_the_field_of_the_roots_or_by_the_factors_of_a_logarithm_is_nothing(self):
        for value in (sqrt(2) * sqrt(3) - sqrt(6), log(6) - log(2) - log(3), root(4, 3) - root(2, 3) ** 2, log(8) - 3 * log(2)):
            with self.subTest(value):
                parts = sympy.Add.make_args(value)
                kinds = linear.Kinds(parts, ())
                self.assertFalse(sum((kinds.quotient(part)[0] for part in parts), kinds.ring.zero))

    def test_the_squares_of_a_sine_and_a_cosine_are_1_together(self):
        for one, other, sign in ((sin(A), cos(A), 1), (cosh(A), sinh(A), -1)):
            kinds = linear.Kinds([one, other], {A})
            made = kinds.quotient(one ** 2 + sign * other ** 2)[0]
            self.assertEqual(kinds.value(made), 1)

    def test_the_rank_says_how_many_solutions_there_are(self):
        one = worked([[1, 1, 3], [1, -1, 1]])
        self.assertEqual((solution(one), one.free, one.left), ({0: 2, 1: 1}, [], []))
        none = worked([[1, 1, 3], [2, 2, 7]])
        self.assertEqual((len(none.pivots), len(none.left)), (1, 1))
        many = worked([[1, 1, 3], [2, 2, 6]])
        self.assertEqual((solution(many), many.free, many.left), ({0: 3}, [1], []))

    def test_an_unknown_given_by_dividing_by_a_number_goes_before_one_given_by_a_letter(self):
        found = worked([[A, 2, 1]], {A})
        self.assertEqual((found.pivots, found.divisor), ([(1, 0)], 2))
        self.assertEqual([column for column, _ in worked([[A, B, 1]], {A, B}).pivots], [0])

    def test_nothing_is_divided_by_that_is_not_shown_not_to_be_0(self):
        # π + ln 2 is not 0, and where that is not shown it is no pivot and leaves nothing said.
        rows = [[pi + log(2), 1]]
        self.assertEqual(len(worked(rows).pivots), 1)
        with patch.attribute(decide, "is_zero", lambda _: None), self.assertRaises(Failed) as refused:
            worked(rows)
        self.assertEqual(refused.exception.key, "could-not-do-this")
        # Nor is it said that there is no solution, where what is left of an equation is not told from 0.
        with patch.attribute(decide, "is_zero", lambda _: None), self.assertRaises(Failed):
            worked([[1, 0], [1, pi + log(2)]])
        with patch.attribute(decide, "is_zero", lambda _: True):
            self.assertEqual((worked(rows).pivots, len(worked(rows).left)), ([], 1))

    def test_what_is_too_large_is_said_before_the_first_step(self):
        steps = []
        dense = [[pi ** row + E ** column + log(2) + row * column for column in range(9)] for row in range(8)]
        with patch.attribute(linear.Worked, "_step", lambda *step: steps.append(step)), self.assertRaises(Failed) as refused:
            worked(dense)
        self.assertEqual((refused.exception.key, steps), ("too-large", []))
        with self.assertRaises(Failed) as refused:
            worked([[10 ** 13_000, 1]])
        self.assertEqual(refused.exception.key, "too-large")

    def test_numbers_that_would_get_long_are_too_large_before_the_first_step(self):
        # A·X = X·A, ten by ten, with fractions of two digits in A, and with whole numbers of one.
        def commuting(entry):
            size = range(10)
            return [[(entry(row, place) if column == other else 0) - (entry(other, column) if row == place else 0)
                     for place in size for other in size] + [0] for row in size for column in size]

        class Begun(Exception):
            pass

        def begins(*_):
            raise Begun

        with patch.attribute(linear.Worked, "_step", begins):
            with self.assertRaises(Failed) as refused:
                worked(commuting(lambda row, column: Rational(17 * row + column - 80, 7 * column + row + 11)))
            self.assertEqual(refused.exception.key, "too-large")
            with self.assertRaises(Begun):
                worked(commuting(lambda row, column: (row * column + 3 * row) % 10 - 4))

    def test_no_entry_on_the_way_has_more_terms_than_was_said(self):
        rows = [[A + 1, B, 2, A], [B * A, 3, A - 1, 1], [1, A ** 2, B + 2, B]]
        kinds = linear.Kinds([sympy.sympify(entry) for row in rows for entry in row], {A, B})
        most = kinds.terms([[kinds.quotient(sympy.sympify(entry))[0] for entry in row] for row in rows])
        lengths, step = [], linear.Worked._step

        def recorded(self, column, row):
            step(self, column, row)
            lengths.extend(len(entry) for line in self.rows for entry in line)
        with patch.attribute(linear.Worked, "_step", recorded):
            worked(rows, {A, B})
        self.assertGreater(max(lengths), 1)
        self.assertLessEqual(max(lengths), most)

    def test_a_solution_that_the_equations_do_not_hold_for_is_not_given(self):
        step = linear.Worked._step

        def wrong(self, column, row):
            step(self, column, row)
            self.rows[row][-1] += 1
        with patch.attribute(linear.Worked, "_step", wrong), self.assertRaises(Failed) as refused:
            worked([[1, 1, 3], [1, -1, 1]])
        self.assertEqual(refused.exception.key, "check-failed")


if __name__ == "__main__":
    unittest.main()
