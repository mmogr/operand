"""What solve's method shows of an equation, and what solve says by it (stands.py, operations.py): a root
that stands, no solution, or neither; a row that is wrong, seen both ways round; and a solution through a
function with a range of something with another name in it."""

import unittest

import sympy

from bridge import rows, stands
from bridge.tests import patch
from bridge.tests.test_inner import E, ln, root, shown, size
from bridge.tests.test_parameters import PI, UNIT, add, asked, less, over, power, times, typed

X = sympy.Symbol("x")
HALF = sympy.pi / 2



def comes_to_zero(left, right, at):
    return stands.comes_to_zero(typed(["eq", left, right]), X, at)


class GuardTests(unittest.TestCase):
    def test_the_equation_is_worked_out_from_the_inside_at_a_candidate(self):
        self.assertTrue(comes_to_zero(add(ln("x"), ln(add("x", 3))), ln(10), sympy.Integer(2)))
        self.assertFalse(comes_to_zero(add(ln("x"), ln(add("x", 3))), ln(10), sympy.Integer(-5)))
        self.assertTrue(comes_to_zero(root("x", 3), -2, sympy.Integer(-8)))
        self.assertFalse(comes_to_zero(root("x"), -2, sympy.Integer(4)))
        self.assertTrue(comes_to_zero(power(ln("x"), 2), less(0, power(PI, 2)), sympy.Integer(-1)))
        self.assertTrue(comes_to_zero(["asin", "x"], over(PI, 2), sympy.Integer(1)))

    def test_a_number_on_a_cut_is_taken_only_where_it_is_shown_to_be_real(self):
        # Not −1, and not told from it: the logarithm's cut is beside it.
        with self.assertRaises(stands.Undecided):
            comes_to_zero(ln("x"), times(UNIT, PI), -1 + sympy.I / 10**70)
        # i² is −1, which its decimals do not show to be real.
        with self.assertRaises(stands.Undecided):
            comes_to_zero(ln(power("x", 2)), times(UNIT, PI), sympy.I)
        self.assertTrue(comes_to_zero(ln(power("x", 2)), add(ln(2), times(UNIT, over(PI, 2))), 1 + sympy.I))
        # −1 that is shown to be real is on the cut, where the logarithm is iπ.
        self.assertTrue(comes_to_zero(ln(less(0, power("x", 2))), times(UNIT, PI), sympy.Integer(1)))

    def test_where_the_equation_has_no_value_it_is_shown_to_have_none_or_is_not_decided(self):
        for left, at in ((over(1, less("x", 2)), sympy.Integer(2)), (ln(less("x", 2)), sympy.Integer(2)),
                         (["atanh", "x"], sympy.Integer(1)), (power(less("x", 2), over(-1, 2)), sympy.Integer(2))):
            with self.assertRaises(stands.NoValue):
                comes_to_zero(left, 0, at)
        with self.assertRaises(stands.Undecided):
            comes_to_zero(over(1, less("x", 2)), 0, 2 + sympy.Rational(1, 10**70))
        with self.assertRaises(stands.Undecided):
            comes_to_zero(["tan", "x"], 0, HALF)
        self.assertTrue(comes_to_zero(times("x", root(less("x", 2))), 0, sympy.Integer(2)))

    def test_a_difference_that_two_workings_do_not_settle_is_not_decided(self):
        with self.assertRaises(stands.Undecided):
            comes_to_zero(less("x", 1), 0, 1 + sympy.Rational(1, 10**40))
        # Small is not 0: nothing turns on the size of the numbers.
        self.assertFalse(comes_to_zero("x", 0, sympy.Rational(1, 10**20)))
        self.assertFalse(comes_to_zero(over("x", 10**46), over(1, 10**46), sympy.Integer(2)))
        self.assertTrue(comes_to_zero(over("x", 10**46), over(1, 10**46), sympy.Integer(1)))


class WrongRowTests(unittest.TestCase):
    def test_a_range_that_is_too_wide_is_seen(self):
        # cosh⁻¹ without the half of its strip that it is never in.
        wide = rows.Strip(sympy.cosh, True, -sympy.pi, sympy.pi, rows.NEITHER, rows.BOTH)
        with patch.attribute(rows.RECORDS[sympy.acosh], "row", wide), self.assertRaises(stands.WrongRow):
            shown(add(times(5, ["acosh", "x"]), 9), 8)
        self.assertEqual(shown(add(times(5, ["acosh", "x"]), 9), 8), (stands.NONE, False))

    def test_a_range_that_is_too_narrow_is_seen_where_it_would_say_there_is_no_solution(self):
        narrow = rows.Strip(sympy.exp, True, -HALF, HALF, rows.NEITHER, rows.BOTH)
        with patch.attribute(rows.RECORDS[sympy.log], "row", narrow), self.assertRaises(stands.WrongRow):
            shown(ln("x"), times(2, UNIT))
        self.assertEqual(shown(ln("x"), times(2, UNIT)), (stands.ROOT, False))

    def test_a_candidate_a_range_leaves_out_may_be_a_root_that_another_gives(self):
        # ln x is never −iπ, and e to that is −1, which is the root that iπ gives.
        self.assertEqual(shown(power(ln("x"), 2), less(0, power(PI, 2))), (stands.ROOT, False))
        self.assertEqual(shown(power(["acos", "x"], 2), 4), (stands.ROOT, False))

    def test_solve_says_that_the_check_failed(self):
        wide = rows.Strip(sympy.cosh, True, -sympy.pi, sympy.pi, rows.NEITHER, rows.BOTH)
        equation = (power(add(times(5, ["acosh", "x"]), 1), 7), -2)
        self.assertEqual(asked(*equation), {"version": 3, "failed": "no-solution"})
        with patch.attribute(rows.RECORDS[sympy.acosh], "row", wide):
            self.assertEqual(asked(*equation), {"version": 3, "failed": "check-failed"})


class SizeTests(unittest.TestCase):
    """Nothing turns on how large or small the numbers of an equation are."""

    def test_no_solution_is_shown_of_small_numbers(self):
        planck = times(["decimal", 662607015, 8], power(10, -34), ["decimal", 1380649, 6], power(10, -23), root("x"))
        charge = times(-1, ["decimal", 16, 1], power(10, -19), ["decimal", 91, 1], power(10, -31))
        self.assertEqual(shown(planck, charge), (stands.NONE, False))
        self.assertEqual(shown(over(root(add("x", 1)), power(10, 46)), over(-1, power(10, 46))), (stands.NONE, False))

    def test_a_root_is_found_beside_small_and_large_numbers(self):
        for left, right in ((add(root(add("x", 1)), "x"), add(2, times(["decimal", 1054571817, 9], power(10, -34)))),
                            (add(root(add("x", 1)), root(add("x", 2))), add(5, power(10, -42))),
                            (add("x", root(add("x", 1))), power(10, 45))):
            self.assertEqual(shown(left, right), (stands.ROOT, False), (left, right))

    def test_a_coefficient_that_is_0_in_disguise_is_no_term(self):
        hidden = add(ln(6), times(-1, ln(2)), times(-1, ln(3)))
        self.assertEqual(shown(add(times(hidden, power("x", 2)), "x"), 1), (stands.ROOT, False))
        self.assertEqual(shown(add(times(hidden, power(ln("x"), 2)), ln("x")), 1), (stands.ROOT, False))


class DeclineTests(unittest.TestCase):
    """What the method cannot do is a decline, and the reply is then as it was."""

    def setUp(self):
        del stands.UNFORESEEN[:]

    def tearDown(self):
        self.assertEqual(stands.UNFORESEEN, [])

    def test_a_case_that_every_number_solves_is_declined(self):
        square = add(power(add("x", 3), 2), 1)
        for left, right in ((size(square), times(-1, add(power("x", 2), times(6, "x"), 10))),
                            (add(size(add(times(less("x", 1), add("x", 1)), 3)), power("x", 2), 2), 0),
                            (add(size(add(times("x", less("x", 4)), 5)), power(less("x", 2), 2), 1), 0)):
            self.assertEqual(shown(left, right, over_reals=True), (None, True))
            self.assertEqual(asked(left, right).get("failed"), "no-real-solution", (left, right))
        turned = add(ln(less(power("x", 2), 1)), times(4, PI, UNIT))
        self.assertEqual(shown(add(ln(less("x", 1)), ln(add("x", 1))), turned), (None, False))
        self.assertEqual(asked(add(ln(less("x", 1)), ln(add("x", 1))), turned).get("failed"), "no-solution")

    def test_roots_that_are_not_told_apart_are_declined(self):
        product = times(*(add(["acosh", "x"], number) for number in range(1, 21)))
        self.assertEqual(shown(add(product, 1), 0)[0], None)

    def test_what_sympy_shows_nothing_of_is_not_asked_of_it(self):
        # SymPy's own test of whether the imaginary part of a candidate is 0 raised here.
        self.assertEqual(shown(power(less(["atanh", "x"], 1), 5), -1, over_reals=True)[0], None)

    def test_e_to_a_power_too_large_to_work_out_is_declined(self):
        tower = ln(ln(ln("x")))
        self.assertEqual(shown(add(power(tower, 9), tower), power(10, 11))[0], None)

    def test_what_the_method_was_not_written_for_is_a_decline_and_is_counted(self):
        def raises(*_):
            raise ZeroDivisionError

        with patch.attribute(stands, "_of_numbers", raises):
            self.assertEqual(shown(ln("x"), 2), (None, False))
            self.assertEqual(asked(power(add(ln("x"), 1), 7), 2), {"version": 3, "failed": "no-solution"})
        self.assertEqual(stands.UNFORESEEN, ["ZeroDivisionError"] * 2)
        del stands.UNFORESEEN[:]
        with patch.attribute(stands, "_of_numbers", lambda *_: (_ for _ in ()).throw(KeyboardInterrupt())), \
                self.assertRaises(KeyboardInterrupt):
            shown(ln("x"), 2)


class NamesTests(unittest.TestCase):
    def test_no_solution_is_shown_where_the_method_ends_with_no_candidate(self):
        for left, right in ((power(E, times("a", "x")), 0), (root(add("x", "a")), root("x")),
                            (add(ln("x"), "a"), ln("x"))):
            self.assertEqual(shown(left, right), (stands.NONE, False))

    def test_a_root_at_a_point_of_the_names_shows_that_there_is_a_solution(self):
        for left, right in ((power(add(ln("x"), "b"), 7), "c"), (power(add(ln(times("a", "x")), 1), 5), 2),
                            (add(power(["atan", "x"], 9), times("b", ["atan", "x"])), 1)):
            self.assertEqual(shown(left, right), (stands.ROOT, False))


class SolveTests(unittest.TestCase):
    def failure(self, left, right=0, variable="x"):
        return asked(left, right, variable).get("failed")

    def test_no_solution_is_not_said_of_an_equation_the_method_finds_a_solution_of(self):
        for left, right in ((power(add(ln("x"), 1), 7), 2), (add(power(ln("x"), 9), ln("x")), 1),
                            (power(add(["asin", "x"], 1), 30), 2), (power(add(ln("x"), "b"), 7), "c"),
                            (power(add(ln("x"), 1), -7), 2)):
            self.assertEqual(self.failure(left, right), "cannot-solve", (left, right))

    def test_no_solution_is_still_said_where_there_is_none(self):
        for left, right in ((add(ln("x"), 1), ln("x")), (power(E, "x"), 0), (ln("x"), ln(add("x", 1))),
                            (over(ln(add("x", 1)), ln("x")), 1), (add(ln("x"), ln(over(1, "x"))), 1), (["sec", "x"], 0),
                            (power("x", over(-1, 3)), 0), (power(E, times("a", "x")), 0), (size("x"), -1),
                            (less(power(["sec", "x"], 2), power(["tan", "x"], 2)), 2),
                            (root("x", 3), root(add("x", 1), 3))):
            self.assertEqual(self.failure(left, right), "no-solution", (left, right))
        self.assertEqual(self.failure(power(E, "x"), -1), "no-real-solution")

    def test_an_answer_that_solve_gives_is_as_it_was(self):
        self.assertEqual(asked(["asin", "x"], "a")["forms"][0]["expression"], ["eq", "x", ["sin", "a"]])
        self.assertEqual(asked(ln("x"), "a")["forms"][0]["expression"], ["eq", "x", ["exp", "a"]])
