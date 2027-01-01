"""What solve's method shows of an equation, and what solve says by it (stands.py, operations.py): a root
that stands, no solution, or neither; a row that is wrong, seen both ways round; and a solution through a
function with a range of something with another name in it."""

import unittest

import sympy

from bridge import (
    build, decide, decimals, inner, limits, operations, reals, rewrites, roots, rows, sentences, stands, state)
from bridge.tests import patch
from bridge.tests.test_inner import E, ln, root, shown, size
from bridge.tests.test_operations import Draws
from bridge.tests.test_parameters import PI, UNIT, add, asked, less, listed, over, power, times, typed

X = sympy.Symbol("x")
HALF = sympy.pi / 2


def comes_to_zero(left, right, at):
    return stands.comes_to_zero(typed(["eq", left, right]), X, at)


def workings(at):
    """The two workings at a point drawn for the names."""
    return [stands.AtPoint(digits, at) for digits in decide.WORKINGS]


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
        # i² is −1, which its decimals do not show to be real, and it itself does.
        self.assertTrue(comes_to_zero(ln(power("x", 2)), times(UNIT, PI), sympy.I))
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
        self.assertEqual(asked(*equation), {"version": 6, "failed": "no-solution"})
        with patch.attribute(rows.RECORDS[sympy.acosh], "row", wide):
            self.assertEqual(asked(*equation), {"version": 6, "failed": "check-failed"})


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

    def test_a_case_that_every_number_solves_is_declined_but_where_no_number_is_in_it(self):
        # What is inside each absolute value is above 0, so the case with it below 0, which every number solves, is none.
        square = add(power(add("x", 3), 2), 1)
        for left, right in ((size(square), times(-1, add(power("x", 2), times(6, "x"), 10))),
                            (add(size(add(times(less("x", 1), add("x", 1)), 3)), power("x", 2), 2), 0),
                            (add(size(add(times("x", less("x", 4)), 5)), power(less("x", 2), 2), 1), 0)):
            self.assertEqual(shown(left, right, over_reals=True), (stands.NONE, True))
            self.assertEqual(asked(left, right).get("failed"), "no-real-solution", (left, right))
        self.assertEqual(shown(size("x"), "x", over_reals=True), (None, True))
        turned = add(ln(less(power("x", 2), 1)), times(4, PI, UNIT))
        self.assertEqual(shown(add(ln(less("x", 1)), ln(add("x", 1))), turned), (None, False))
        self.assertEqual(asked(add(ln(less("x", 1)), ln(add("x", 1))), turned).get("failed"), "cannot-solve")

    def test_roots_that_are_not_told_apart_are_declined(self):
        # (t − ln 6)²(t² + 1) multiplied out, with ln 2 + ln 3 for ln 6 in one place, which no factor shows.
        whole, piece = ln(6), ln("x")
        self.assertEqual(shown(add(power(piece, 4), times(-2, add(ln(2), ln(3)), power(piece, 3)),
                                   times(add(1, power(whole, 2)), power(piece, 2)), times(-2, whole, piece),
                                   power(whole, 2)), 0)[0], None)

    def test_twenty_roots_beside_each_other_are_told_apart(self):
        # Each is near one of −1, …, −20, and the real part of cosh⁻¹ is never below 0.
        product = times(*(add(["acosh", "x"], number) for number in range(1, 21)))
        self.assertEqual(shown(add(product, 1), 0), (stands.NONE, False))

    def test_what_sympy_shows_nothing_of_is_not_asked_of_it(self):
        # SymPy's own test of whether a number is 0 raises on this one, which is tanh 0.
        hidden = sympy.tanh(1 + sympy.root(-1, 5) * sympy.exp(4 * sympy.I * sympy.pi / 5))
        self.assertIsNone(decide.is_zero(hidden))
        self.assertEqual(shown(power(less(["atanh", "x"], 1), 5), -1, over_reals=True), (stands.ROOT, True))

    def test_e_to_a_power_too_large_to_work_out_is_declined(self):
        tower = ln(ln(ln("x")))
        self.assertEqual(shown(add(power(tower, 9), tower), power(10, 11))[0], None)

    def test_what_the_method_was_not_written_for_is_a_decline_and_is_counted(self):
        def raises(*_, **__):
            raise ZeroDivisionError

        with patch.attribute(stands, "_of_numbers", raises):
            self.assertEqual(shown(ln("x"), 2), (None, False))
            self.assertEqual(asked(power(add(ln("x"), 1), 7), 2), {"version": 6, "failed": "cannot-solve"})
        self.assertEqual(stands.UNFORESEEN, ["ZeroDivisionError"] * 2)
        del stands.UNFORESEEN[:]
        with patch.attribute(stands, "_of_numbers", lambda *_: (_ for _ in ()).throw(KeyboardInterrupt())), \
                self.assertRaises(KeyboardInterrupt):
            shown(ln("x"), 2)


class WorkTests(unittest.TestCase):
    """The time an asking takes, by counts of what takes it: a clock would say another thing on another Mac."""

    def test_the_roots_of_a_long_number_that_is_not_real_are_not_parted(self):
        # With each root parted the longest has 13,042 operations, the work is 796,437, and 150 s were too few.
        method = inner.Method(X, False)
        found = [candidate.value for candidate in
                 method.solutions(typed(["eq", power(add(ln(less(power("x", 2), 1)), 1), 15), 2]))]
        self.assertEqual(len(found), 30)
        self.assertLess(max(map(sympy.count_ops, found)), 100)
        self.assertLess(method.work, 10**4)

    def test_no_solution_is_written_another_way_where_each_is_shown_as_a_decimal(self):
        def refused(_):
            raise AssertionError

        long = [sympy.exp(sympy.root(2, 5) * sympy.exp(2 * sympy.pi * sympy.I * place / 5) + sympy.sqrt(1 + sum(
            sympy.sqrt(prime) for prime in sympy.primerange(200)))) for place in range(5)]
        with patch.attribute(stands, "plain", refused):
            self.assertEqual(stands._plainly(long), long)

    def test_the_decimals_of_a_solution_are_worked_out_once_to_tell_it_from_the_others(self):
        calls, near = [], decide.near

        def counted(number, *digits):
            calls.append(number)
            return near(number, *digits)

        found = [sympy.Integer(number) for number in range(50)]
        with patch.attribute(decide, "near", counted):
            self.assertEqual(stands._each_once(found), found)
        self.assertEqual(len(calls), 50)

    def test_the_decimals_of_an_isolated_root_are_worked_out_once(self):
        solution = solutions(add(power(ln("x"), 9), ln("x")), 1)[0][0]
        isolated = next(iter(solution.atoms(decimals.Isolated)))
        self.assertIs(decimals._root(isolated, 90), decimals._root(isolated, 90))

    def test_past_the_work_it_is_given_the_method_declines_and_the_refusal_stands(self):
        equation = (power(add(ln("x"), 1), 7), 2)
        with patch.attribute(limits, "MOST_WORK", 100):
            self.assertIsNone(solutions(*equation))
            # That there is a solution is still found, so "no solution" is not said.
            self.assertEqual(shown(*equation), (stands.ROOT, False))
            self.assertEqual(asked(*equation).get("failed"), "cannot-solve")
        self.assertEqual(len(solutions(power(add(ln("x"), 1), 100), 2)[0]), 100)


class NamesTests(unittest.TestCase):
    def test_no_solution_is_shown_where_the_method_ends_with_no_candidate(self):
        for left, right in ((power(E, times("a", "x")), 0), (add(ln("x"), power("a", 2), 1), ln("x")),
                            (add(power(["sin", "x"], 2), power(["cos", "x"], 2)), add(power("a", 2), 2))):
            self.assertEqual(shown(left, right), (stands.NONE, False))

    def test_nothing_is_shown_where_every_number_is_a_solution_at_a_value_of_the_names(self):
        for left, right in ((root(add("x", "a")), root("x")), (add(ln("x"), "a"), ln("x")), ("a", "b"),
                            (add(power(["sin", "x"], 2), power(["cos", "x"], 2)), "a")):
            self.assertIsNone(shown(left, right)[0], (left, right))

    def test_a_root_at_a_point_of_the_names_shows_that_there_is_a_solution(self):
        for left, right in ((power(add(ln("x"), "b"), 7), "c"), (power(add(ln(times("a", "x")), 1), 5), 2),
                            (add(power(["atan", "x"], 9), times("b", ["atan", "x"])), 1)):
            self.assertEqual(shown(left, right), (stands.ROOT, False))


class SolveTests(unittest.TestCase):
    def failure(self, left, right=0, variable="x"):
        return asked(left, right, variable).get("failed")

    def test_no_solution_is_not_said_of_an_equation_the_method_finds_a_solution_of(self):
        # With another name in it the equation is refused, and one of numbers has its solutions given.
        self.assertEqual(self.failure(power(add(ln("x"), "b"), 7), "c"), "cannot-solve")
        for left, right, count in ((power(add(ln("x"), 1), 7), 2, 7), (add(power(ln("x"), 9), ln("x")), 1, 9),
                                   (power(add(["asin", "x"], 1), 30), 2, 21), (power(add(ln("x"), 1), -7), 2, 7)):
            self.assertEqual(len(listed(asked(left, right))), count, (left, right))

    def test_no_solution_is_still_said_where_there_is_none(self):
        for left, right in ((add(ln("x"), 1), ln("x")), (power(E, "x"), 0), (ln("x"), ln(add("x", 1))),
                            (over(ln(add("x", 1)), ln("x")), 1), (add(ln("x"), ln(over(1, "x"))), 1), (["sec", "x"], 0),
                            (power("x", over(-1, 3)), 0), (power(E, times("a", "x")), 0), (size("x"), -1),
                            (less(power(["sec", "x"], 2), power(["tan", "x"], 2)), 2),
                            (root("x", 3), root(add("x", 1), 3))):
            self.assertEqual(self.failure(left, right), "no-solution", (left, right))
        self.assertEqual(self.failure(power(E, "x"), -1), "no-real-solution")

    def test_no_solution_is_said_only_where_something_shows_it(self):
        # SymPy lists none of any of these, and each has a real one: the first is 0 at 1 and past π at e².
        log = over(ln("x"), ln(10))
        for left, right, count in ((add(power(ln("x"), 5), ln("x")), PI, 5), (add(power(ln("x"), 7), ln("x")), E, 7),
                                   (add(power(log, 5), log), root(2), 5),
                                   (add(power(["asinh", "x"], 5), ["asinh", "x"]), root(2), 5),
                                   (add(power(ln("x"), 6), times(root(5), ln("x"))), 3, 6)):
            self.assertEqual(len(listed(asked(left, right))), count, (left, right))

    def test_a_list_that_lacks_some_of_the_solutions_is_not_given(self):
        # SymPy gives the two of t² − t + 1, a factor of t⁷ − t² − 1, as though they were the seven.
        for piece, count in ((ln("x"), 7), (["asin", "x"], 7)):
            reply = asked(less(power(piece, 7), power(piece, 2)), 1)
            self.assertEqual((len(listed(reply)), reply["checked"]), (count, "numerically"), piece)
        reply = asked(less(times("a", power(ln("x"), 7)), times("a", power(ln("x"), 2))), "a")
        self.assertEqual((len(listed(reply)), len(reply["only-where"])), (7, 1))
        self.assertEqual(self.failure(less(times("a", power(ln("x"), 7)), times("b", power(ln("x"), 2))), "a"), "cannot-solve")
        # With its formula for a quartic it does not end on these within the limit of time.
        for left, right, count in ((less(power(ln("x"), 5), times(2, power(ln("x"), 2))), -1, 5),
                                   (add(power(ln("x"), 4), times(PI, ln("x"))), -9, 4)):
            self.assertEqual(len(listed(asked(left, right))), count, (left, right))
        # Nor on these, past a quadratic and with coefficients that are not all fractions.
        inverse, log = ["atanh", "x"], over(ln(less(times(2, "x"), 1)), ln(10))
        for left, right, count in ((less(less(times(2, power(inverse, 3)), times(PI, power(inverse, 2))), times(5, inverse)), ln(3), 3),
                                   (add(times(root(3), power(log, 12)), times(root(2), power(log, 4))), -2, 12),
                                   (add(power("x", 3), times(25, power("x", 2))), root(3), 3),
                                   (add(times(root(5), power("x", 4)), times(-4, power("x", 3)), times(-3, "x")), -4, 4)):
            self.assertEqual(len(listed(asked(left, right))), count, (left, right))
        # A power of the variable, or of a piece, and a number multiplied out has exact roots.
        for piece in ("x", ln("x")):
            reply = asked(power(add(piece, PI), 5), -2)
            self.assertEqual((len(listed(reply)), reply["checked"]), (5, "symbolically"), piece)
        # Of these it lists every one, and of a function of an angle it has families.
        for left, right in ((add(power(ln("x"), 5), power(ln("x"), 3)), 0), (power(ln("x"), 7), 2)):
            equation = typed(["eq", left, right])
            self.assertFalse(reals.is_past_formulas(equation, X), (left, right))
        self.assertIn("any-whole-number", asked(power(add(["tan", "x"], 1), 7), 2)["remarks"])

    def is_near(self, one, other):
        """Whether two solutions, as an answer has them, are one to twenty places."""
        return bool(abs(sympy.N(build.build(one) - build.build(other), 30)) < sympy.Rational(1, 10**20))

    def test_a_polynomial_in_a_root_of_a_line_has_every_solution(self):
        # SymPy has the variable and its root for two letters, and does not end on these within the limit of time. What each
        # is to have comes of the polynomial's own roots: z is a value of the root where it is within π over the index of
        # the positive axis, or where it is real and the index is odd.
        times_asked = []

        def counted(*_):
            times_asked.append(1)
            raise NotImplementedError
        draw = Draws(581)
        for _ in range(12):
            index, moved, by = draw.choice((2, 2, 3, 4)), draw.choice((1, -1, 2)), draw.below(9) - 4
            degree, line = 4 + draw.below(3), add(times(moved, "x"), by)
            coefficients = [1] + [0] * degree
            for place in (1 + draw.below(degree - 1), degree - 1, degree):
                coefficients[place] = (1 + draw.below(9)) * draw.choice((1, -1))
            piece = root(line, index)
            polynomial = add(*(times(number, power(piece, degree - place)) if place < degree else number
                               for place, number in enumerate(coefficients) if number))
            other = draw.choice((None, 7, 8))
            with self.subTest(polynomial=polynomial, other=other):
                left = polynomial if other is None else times(less("x", other), polynomial)
                reached = [complex(one) for one in sympy.Poly(coefficients, X).nroots(n=30)
                           if abs(sympy.arg(one)) < sympy.pi / index or index % 2 == 1 and one.is_real]
                solutions = [(one ** index - by) / moved for one in reached] + ([] if other is None else [other])
                with patch.attribute(sympy, "solveset", counted):
                    found = [complex(sympy.N(build.build(one), 30)) for one in listed(asked(left))]
                self.assertEqual((len(times_asked), len(found)), (0, len(solutions)))
                self.assertTrue(all(any(abs(one - each) < 1e-9 * max(1, abs(one)) for each in found) for one in solutions))
        # Up to a formula's degree they are exact, as they were.
        for left, right in ((add("x", root("x")), 5), (add(power(root("x"), 3), root("x")), 5)):
            self.assertEqual(asked(left, right)["checked"], "symbolically", (left, right))

    def test_a_product_has_the_solutions_of_each_factor(self):
        # Beside a factor in x SymPy lists the solutions of that one alone, as though they were all.
        squared, log = add(power("x", 2), 1), over(ln("x"), ln(10))
        # How many the factor adds: 0 where the piece has no value there, as ln x has none at 0 and tan⁻¹ x none at i.
        for piece, degree, factor, more in (
                (ln("x"), 5, less("x", 1), 1), (ln("x"), 7, "x", 0), (log, 5, squared, 2), (log, 6, less(times(2, "x"), 3), 1),
                (["asinh", "x"], 7, "x", 1), (["asinh", "x"], 5, less("x", PI), 1), (["atan", "x"], 5, less("x", 1), 1),
                (["atan", "x"], 7, squared, 0), (["acosh", "x"], 5, times(less("x", 1), less("x", 2)), 2),
                (ln(add("x", 1)), 5, add("x", 1), 0), (ln(add("x", 1)), 7, "x", 1)):
            polynomial = less(add(power(piece, degree), piece), 3)
            with self.subTest(piece=piece, factor=factor):
                alone, whole = (listed(asked(each)) for each in (polynomial, times(factor, polynomial)))
                self.assertEqual(len(whole), len(alone) + more)
                self.assertTrue(all(any(self.is_near(one, other) for other in whole) for one in alone))
        reply = asked(times("x", power(ln("x"), 7)), add(times("x", power(ln("x"), 2)), "x"))
        self.assertEqual(len(listed(reply)), 7)
        # SymPy took a minute of this one.
        self.assertEqual(len(listed(asked(times(less("x", PI), less(power(["asinh", "x"], 5), 5))))), 6)
        # Of three factors in one part each is told from 0 at −1, where cosh⁻¹ x is far off it for what x is off −1.
        half_turn, inverse = times(PI, ["constant", "i"]), ["acosh", "x"]
        product = times(add(inverse, 1), add(inverse, half_turn), less(inverse, ["constant", "i"]))
        self.assertEqual(listed(asked(product)), [["cos", 1]])
        # A hundred roots in each of two factors are past what is worked out.
        long = times(less(power(add(ln("x"), 1), 100), 2), less(power(less(ln("x"), 1), 100), 2), less("x", 1))
        self.assertEqual(self.failure(long), "cannot-solve")

    def test_a_list_of_sympys_is_given_where_it_is_shown_to_be_whole(self):
        found = sympy.solveset

        def short(equation, variable, domain=sympy.S.Complexes):
            whole = found(equation, variable, domain)
            return sympy.FiniteSet(*list(whole)[1:]) if isinstance(whole, sympy.FiniteSet) else whole
        for left, right, count in ((power(ln("x"), 2), 3, 2), (add(root(ln("x")), ln("x")), 6, 1), (power(E, "x"), 5, 1),
                                   (times(less("x", 2), less(ln("x"), 3)), 0, 2)):
            self.assertEqual(len(listed(asked(left, right))), count, (left, right))
            with patch.attribute(sympy, "solveset", short):
                reply = asked(left, right)
                self.assertTrue("failed" in reply or len(listed(reply)) == count, (left, right))
                self.assertNotIn(reply.get("failed"), ("no-solution", "no-real-solution"), (left, right))
        # Two at the end of a cut, and one that is −8 as well as 8: ∛(x²) is 4 at both.
        half_turn = times(over(1, 2), PI, ["constant", "i"])
        self.assertEqual(listed(asked(["asinh", "x"], half_turn)), [["constant", "i"]])
        self.assertEqual(len(listed(asked(power(less(["asinh", "x"], half_turn), 4), 1))), 2)
        # On a cut, as x² + 1 is below 0 at each of these: the real cube root is taken there, and ln has π for its angle.
        squared = add(power("x", 2), 1)
        for left, right, count in ((root(squared, 3), -2, 2), (ln(squared), add(1, times(2, half_turn)), 2),
                                   (add(power(root(squared), 4), times(2, power(root(squared), 2))), 1000, 4)):
            self.assertEqual(len(listed(asked(left, right))), count, (left, right))
        self.assertEqual(self.failure(ln(squared), less(1, times(2, half_turn))), "no-solution")
        # ln(eˣ) is real at each real number, and is not x at the others.
        self.assertEqual(len(listed(asked(["cosh", less(ln(power(E, "x")), 1)], 3))), 2)
        # And ln|x| wherever it has a value.
        self.assertEqual(len(listed(asked(size(ln(size(less("x", 3)))), 8))), 4)
        self.assertEqual(listed(asked(root(power(root("x", 3), 2)), 2)), [-8, 8])
        # erf is each number between −1 and 1 once on the real line, and 0 at numbers that are not real.
        self.assertEqual(asked(["erf", "x"], 0)["remarks"], ["real-solutions-only"])
        # Two of ten, at any value of a from −1 to 1.
        self.assertEqual(self.failure(power(add(power(ln("x"), 2), "a"), 5), 1), "cannot-solve")

    def test_a_number_at_which_the_equation_has_no_value_as_typed_is_no_solution(self):
        for function, inverse, end in (("tanh", "atanh", 1), ("tanh", "atanh", -1), ("tan", "atan", ["constant", "i"])):
            self.assertIn(self.failure([function, [inverse, "x"]], end), ("no-solution", "cannot-solve"), (inverse, end))
            self.assertEqual(listed(asked([function, [inverse, "x"]], over(1, 2))), [over(1, 2)])

    def test_a_root_near_0_is_given_however_near_it_is(self):
        tiny = lambda count: over(1, power(10, count))
        for left, right, count in ((add(power("x", 3), times(root(2), "x")), tiny(25), 3), (add(power("x", 3), times(PI, "x")), tiny(34), 3),
                                   (add(times(PI, power("x", 3)), "x"), tiny(30), 3), (add(power("x", 4), times(PI, "x")), tiny(30), 4),
                                   (add(power(["asinh", "x"], 3), times(root(5), ["asinh", "x"])), tiny(25), 3)):
            found = [sympy.N(build.build(one), 40) for one in listed(asked(left, right))]
            self.assertEqual(len(found), count)
            self.assertEqual(sum(bool(abs(one) < sympy.Rational(1, 10**24)) for one in found), 1)

    def test_erf_is_undone_on_the_real_line(self):
        half = sympy.erfinv(sympy.Rational(1, 2))
        for left, right, wanted in ((["erf", "x"], over(1, 2), (half,)), (power(["erf", "x"], 2), over(1, 4), (-half, half)),
                                    (["erf", less(times(2, "x"), 1)], over(1, 2), ((1 + half) / 2,)),
                                    (times(less("x", 1), less(["erf", "x"], over(1, 2))), 0, (half, 1))):
            reply = asked(left, right)
            self.assertEqual(reply["remarks"], ["real-solutions-only"])
            for one, number in zip(listed(reply), wanted, strict=True):
                self.assertLess(abs(sympy.N(build.build(one) - number, 30)), sympy.Rational(1, 10**20))
        for number in (1, -1, 2):
            self.assertEqual(self.failure(["erf", "x"], number), "no-real-solution")

    def assert_solved(self, lines):
        """That each equation has the real solutions beside it, as decimals, and no others are listed."""
        for left, right, wanted in lines:
            with self.subTest(left=left, right=right):
                reply = asked(left, right)
                self.assertNotIn("failed", reply)
                found = [sympy.N(build.build(one), 40) for one in listed(reply)]
                self.assertEqual(len(found), len(wanted), found)
                for one, number in zip(found, sorted(sympy.N(sympy.sympify(number), 40) for number in wanted)):
                    self.assertLess(abs(one - number), sympy.Rational(1, 10**20) * abs(number), found)

    def test_a_solution_is_given_however_small_it_is(self):
        tiny = over(1, power(10, 30))
        planck = sympy.Rational(6626, 10**37)
        self.assert_solved((
            (size("x"), times(["decimal", 6626, 3], power(10, -34)), (planck, -planck)),
            (size("x"), tiny, (sympy.Rational(1, 10**30), -sympy.Rational(1, 10**30))),
            (ln(size("x")), -60, (sympy.exp(-60), -sympy.exp(-60))),
            (over(1, size("x")), power(10, 30), (sympy.Rational(1, 10**30), -sympy.Rational(1, 10**30))),
            (times("x", size("x")), over(1, power(10, 50)), (sympy.Rational(1, 10**25),)),
            (size(less(ln(size(less("x", 1))), -3)), 60,
             (1 - sympy.exp(57), 1 - sympy.exp(-63), 1 + sympy.exp(-63), 1 + sympy.exp(57))),
            (["sinh", size("x")], tiny, (sympy.asinh(sympy.Rational(1, 10**30)), -sympy.asinh(sympy.Rational(1, 10**30))))))
        # Two that are as near each other as that are two.
        found = listed(asked(size(less("x", 1)), tiny))
        self.assertEqual([build.build(one) - 1 for one in found], [-sympy.Rational(1, 10**30), sympy.Rational(1, 10**30)])

    def test_an_absolute_value_is_taken_by_its_signs_inside_another_function_too(self):
        power_of = lambda number, inside: power(number, inside)
        root_two = sympy.sqrt(2)
        self.assert_solved((
            (add(power_of(E, size("x")), power_of(E, "x")), 6, (sympy.log(3 - 2 * root_two), sympy.log(3))),
            (add(power_of(2, size("x")), power_of(2, size(add("x", 1)))), 12, (-3, 2)),
            (power_of(E, times(2, size("x"))), add(power_of(E, "x"), 2), (sympy.log((sympy.sqrt(5) - 1) / 2), sympy.log(2))),
            (add(["sinh", size("x")], ["cosh", "x"]), 4, (-sympy.log(4), sympy.log(4))),
            (add(size(less(power_of(E, "x"), 2)), power_of(E, size("x"))), 4, (sympy.log(root_two - 1), sympy.log(3))),
            (add(power_of(E, times(2, ln(size("x")))), size("x")), 6, (-2, 2)),
            (ln(power_of(E, "x")), less(size("x"), 1), (-sympy.Rational(1, 2),)),
            (less(ln(size(less(power("x", 2), 4))), ln(size(less("x", 2)))), 1, (-sympy.E - 2, sympy.E - 2))))
        # Seven absolute values of six different things, two of them of a number times x, which have one sign.
        third = size(over("x", 3))
        self.assert_solved(((add(times(5, size(times(-2, "x"))), third, times(-1, size(add("x", 2))), times(-1, size(less("x", 4))),
                                 size(less(1, times(2, "x"))), times(-1, size(less(times(4, "x"), 1))), third), 7,
                             (-sympy.Rational(3, 2), sympy.Rational(3, 2))),))
        for left, right in ((add(power_of(E, size("x")), power_of(E, "x")), 1), (add(["cosh", size("x")], ["cosh", "x"]), 1)):
            self.assertEqual(self.failure(left, right), "no-real-solution", (left, right))
        # The left side is 2ˣ⁺¹ from 0 up and between 2 and 5/2 or more below it, for each whole number drawn.
        for whole in range(3, 12):
            left = add(power_of(2, size("x")), power_of(2, "x"))
            bound = sympy.Rational(whole)
            self.assert_solved(((left, whole, (sympy.log(bound / 2, 2), sympy.log((bound - sympy.sqrt(bound**2 - 4)) / 2, 2))),))

    def test_a_case_that_comes_to_a_quadratic_in_a_power_or_a_quartic_is_solved(self):
        root_of = sympy.sqrt
        inner_root = root_of(1 + 4 * sympy.pi)
        self.assert_solved((
            (size(less(power("x", 4), times(2, power("x", 2)))), root(2),
             tuple(sign * root_of(1 + root_of(1 + root_of(2))) for sign in (1, -1))),
            (size(less(power("x", 4), PI)), power("x", 2),
             tuple(sign * root_of((inner_root + way) / 2) for sign in (1, -1) for way in (1, -1))),
            (size(less(power("x", 6), power("x", 3))), ln(2),
             (sympy.cbrt((1 + root_of(1 + 4 * sympy.log(2))) / 2), -sympy.cbrt((root_of(1 + 4 * sympy.log(2)) - 1) / 2)))))
        reply = asked(add(size(less(power("x", 4), 2)), times(PI, size("x"))), 3)
        self.assertEqual((len(listed(reply)), reply["checked"]), (2, "numerically"))
        # x² + x + √2 = x/|x − 1| has two, one each side of 1.
        reply = asked(add(power("x", 2), "x", root(2)), over("x", size(less("x", 1))))
        self.assertEqual((len(listed(reply)), reply["checked"]), (2, "symbolically"))

    def test_an_absolute_value_beside_erf_is_undone(self):
        half = "0.476936276204469873381418353643130559808969749059470644703882695919"
        self.assert_solved((
            (size(["erf", "x"]), over(1, 2), (half, "-" + half)), (["erf", size("x")], over(1, 2), (half, "-" + half)),
            (size(["erf", less("x", 1)]), over(1, 2), ("1-" + half, "1+" + half))))
        for number in (1, 2):
            self.assertEqual(self.failure(size(["erf", "x"]), number), "no-real-solution")
        self.assertEqual(self.failure(size(["erf", "x"]), "a"), "cannot-solve")

    def test_a_polynomial_past_its_formulas_shows_that_there_is_no_solution(self):
        ten = lambda count: power(10, times(count, "x"))
        for left, right in ((add(ten(2), times(8, ten(1)), times(PI, ten(-2))), 9),
                            (add(times(7, power(["cosh", "x"], 4)), times(root(3), ["cosh", "x"])), E)):
            self.assertEqual(self.failure(left, right), "no-real-solution", (left, right))

    def test_an_odd_power_and_itself_is_never_said_to_have_no_solution(self):
        # Of any odd power, any multiple of itself above 0 and any number, as the sum takes every value: twenty lines
        # taken from the 840 there are of these.
        numbers = (PI, E, root(2), root(3), ln(2), over(1, 3), 2, 7)
        lines = [(add(power(piece, degree), times(number, piece)), times(sign, right))
                 for piece in (ln("x"), ["asinh", "x"], ln(add("x", 2)), ["sinh", "x"], "x")
                 for degree in (3, 5, 7) for number in numbers for sign, right in zip((1, -1) * 4, numbers[1:])]
        self.assertEqual(len(lines), 840)
        for left, right in lines[::43]:
            self.assertNotIn(self.failure(left, right), ("no-solution", "no-real-solution"), (left, right))

    def test_the_sign_of_what_the_sides_differ_by_shows_that_there_is_no_solution(self):
        # An absolute value is never below 0 whatever number it is of, and cosh x is above 0 at each real one.
        for left, right, said in ((add(power(size("x"), 3), times(PI, size("x"))), -2, "no-solution"),
                                  (add(size(add("x", 7)), size(less("x", 6))), less(0, ln(2)), "no-solution"),
                                  (add(size("x"), size(add(times("b", "x"), "c"))), over(-1, 4), "no-solution"),
                                  (add(power(["cosh", "x"], 3), times(PI, ["cosh", "x"])), -2, "no-real-solution"),
                                  (size("x"), less(0, ["cosh", "x"]), "no-real-solution")):
            self.assertEqual(self.failure(left, right), said, (left, right))
            self.assertNotIn(self.failure(left, 20), ("no-solution", "no-real-solution"), left)

    def test_powers_of_e_to_i_times_a_real_number_are_of_size_1(self):
        sine, cosine, tangent = (["%s" % name, "x"] for name in ("sin", "cos", "tan"))
        for left, right in ((["sec", "x"], over(1, 2)), (times(sine, cosine), 1), (times(tangent, cosine), 2),
                            (add(sine, cosine), 2), (sine, add(times(2, cosine), 3))):
            self.assertEqual(self.failure(left, right), "no-real-solution", (left, right))
        # √2 is the most sin x + cos x is, and 1/2 the most sin x · cos x is.
        for left, right in ((add(sine, cosine), root(2)), (times(sine, cosine), over(1, 2)), (["sec", "x"], 2)):
            self.assertNotIn(self.failure(left, right), ("no-solution", "no-real-solution"), (left, right))

    def test_an_equation_in_sin_and_cos_with_i_in_its_polynomial_is_shown_to_have_no_solution(self):
        # As a polynomial in e^(ix) each has i among its coefficients, though it is typed with none.
        sine, cosine, twice = ["sin", "x"], ["cos", "x"], ["cos", times(2, "x")]
        for left, right in ((add(power(cosine, 2), sine), 2), (add(twice, sine), 2), (add(sine, ["csc", "x"]), 1),
                            (add(sine, cosine, times(sine, cosine)), 3), (over(sine, ["tan", "x"]), 2)):
            self.assertEqual(self.failure(left, right), "no-real-solution", (left, right))
        # a·cos² x + b·sin x is a + b²/4a at most where that is at a sine, and otherwise the size of b.
        lines = [(a, b, a + sympy.Rational(b * b, 4 * a) if abs(b) <= 2 * a else sympy.Integer(abs(b)))
                 for a in range(1, 6) for b in range(-6, 7) if b]
        for a, b, most in lines[::15]:
            for way in (1, -1):
                right = most + way * sympy.Rational(1, 7)
                said = self.failure(add(times(a, power(cosine, 2)), times(b, sine)), over(int(right.p), int(right.q)))
                (self.assertEqual if way == 1 else self.assertNotEqual)(said, "no-real-solution", (a, b, right))

    def test_a_function_of_the_inverse_of_another_is_written_with_roots(self):
        for left, right in ((["cos", ["asin", "x"]], -1), (["sin", ["acos", "x"]], over(-1, 2)),
                            (["cosh", ["asinh", "x"]], -1)):
            self.assertEqual(self.failure(left, right), "no-solution", (left, right))
            self.assertIsNone(self.failure(left, over(3, 2)), left)
        # At a number on a cut of the inverse too: cos(sin⁻¹ 2) is i√3.
        self.assertEqual(set(solutions(["cos", ["asin", "x"]], times(UNIT, root(3)))[0]), {2, -2})

    def test_a_function_of_an_inverse_that_is_not_solved_with_roots_is_solved_by_its_row(self):
        found = asked(["tanh", ["asinh", "x"]], "a")
        self.assertEqual(len(listed(found)), 1)
        self.assertIn("only-where", found)
        for left, right in ((["tanh", ["asinh", power(E, "x")]], over(5, 2)),
                            (power(["sin", ["atan", root("x", 3)]], 2), ln(3))):
            self.assertEqual(self.failure(left, right), "no-real-solution", (left, right))

    def test_what_divides_is_never_0_and_neither_is_what_cancels_to_a_number(self):
        # sec x · cos x is 1 and sec x · cot x is csc x, a number over what is under it.
        for left in (over(1, ["gamma", "x"]), times(["tan", "x"], ["cot", "x"]), times(["sec", "x"], ["cos", "x"]),
                     times(["sec", "x"], ["cot", "x"]), times(["tan", "x"], ["csc", "x"]), over(["tan", "x"], ["sin", "x"]),
                     times(["cos", "x"], ["tan", "x"], ["csc", "x"])):
            self.assertEqual(self.failure(left), "no-solution", left)
        self.assertEqual(self.failure(["gamma", "x"], 2), "cannot-solve")
        # sec x over tan x is csc x, which is 1 only where neither has a value.
        self.assertEqual(self.failure(over(["sec", "x"], ["tan", "x"]), 1), "no-solution")
        # tan x · cos x is sin x, and is 0 where that is.
        self.assertNotIn(self.failure(times(["tan", "x"], ["cos", "x"])), ("no-solution", "no-real-solution"))

    def test_with_names_no_solution_is_said_where_each_candidate_is_none_whatever_they_are(self):
        # Each is solved by 0 alone but where a is 0, and has no value there. Where the name is typed as a factor, as in
        # the last three, every number at which it has a value is a solution where that is 0, which is a case of its own.
        for left, right in ((ln(times("a", "x")), ln(times(2, "a", "x"))), (over(1, times("a", "x")), over(2, times("a", "x"))),
                            (over(times("b", root("x")), "x"), 0), (times("a", power(E, "x")), 0), (over("a", "x"), 0)):
            self.assertEqual(self.failure(left, right), "no-solution", (left, right))
        self.assertEqual(asked(times(add("a", 1), root("x")), less(times(-2, "a"), 2)),
                         {"version": 6, "failed": "no-solution", "only-where": [["ne", "a", -1]]})

    def test_with_names_no_solution_is_said_only_where_the_sides_differ_by_what_is_not_0(self):
        # At b = 0 every number at which both sides have a value is a solution, and at every other b none is.
        self.assert_differ_by((
            (less(size(times(2, "x")), times(2, size("x"))), "b"),
            (less(size(times(-2, "x")), times(over(2, 3), size(times(3, "x")))), power("b", 2)),
            (less(power(E, size("x")), power(E, size(times(-1, "x")))), "b"),
            (less(power(E, times(2, ln("x"))), power("x", 2)), "b"),
            (less(size(less(power("x", 2), 1)), size(less(1, power("x", 2)))), "b"),
            (less(["sinh", times(2, "x")], times(2, ["sinh", "x"], ["cosh", "x"])), "b"),
            (over(add(times("b", ln("x")), "b"), add(ln("x"), 1)), times(2, "b")),
            (less(["tanh", size("x")], ["tanh", size(times(-1, "x"))]), "b"),
            (less("x", "x"), "b"), (less(ln("x"), ln("x")), "b")))
        draw = Draws(500)

        def drawn():
            number, other = 2 + draw.below(4), 1 + draw.below(5)
            line = add(times(number, "x"), other)
            one, same = draw.choice((
                (size(line), times(number, size(add("x", over(other, number))))), (size(line), size(less(0, line))),
                (power(E, size(line)), power(E, size(less(0, line)))), (ln(power(E, size("x"))), size("x")),
                (power(line, 2), add(times(number**2, power("x", 2)), times(2 * number * other, "x"), other**2)),
                (add(power(["cosh", "x"], 2), other), add(power(["sinh", "x"], 2), other + 1))))
            return less(one, same), draw.choice(("b", power("b", 2), times(number, "b"), less(0, "b")))
        self.assert_differ_by([drawn() for _ in range(10)])
        # Nor where they differ by one times what is 0 at no number the equation has a value at: a is b, or is less b, or
        # b is 0 or 1/3.
        for left, right in ((ln(times("a", "x")), ln(times("b", "x"))), (add(times("a", power(E, "x")), times("b", power(E, "x"))), 0),
                            (over(add(times("b", "x"), "b"), add("x", 1)), 0), (over(power("x", 2), times(3, "b", "x")), "x")):
            reply = asked(left, right)
            self.assertEqual((reply["failed"], [one[0] for one in reply["only-where"]]), ("no-solution", ["ne"]), (left, right))
        # What is left is 0 at no value of the name.
        for left, right in ((less(size(times(2, "x")), times(2, size("x"))), add(power("b", 2), 1)),
                            (less(ln("x"), ln("x")), power(E, "b"))):
            self.assertEqual(self.failure(left, right), "no-solution", (left, right))

    def assert_differ_by(self, equations):
        name = sympy.Symbol("b")
        for left, right in equations:
            reply, equation = asked(left, right), typed(["eq", left, right])
            self.assertIn(reply.get("failed"), ("no-solution", "no-real-solution"), (left, right))
            for value in (0, 1, -2, sympy.Rational(7, 3)):
                apart = [abs(sympy.N((equation.lhs - equation.rhs).subs({X: at, name: value}), 30))
                         for at in (sympy.Rational(-17, 5), sympy.Rational(3, 7), sympy.Rational(9, 2))]
                self.assertEqual([bool(one < 1e-20) for one in apart], [value == 0] * 3, (left, right, value))
                self.assertEqual(all(is_met(one, {name: value}) for one in reply["only-where"]), value != 0, (left, right, value))

    def test_an_answer_that_solve_gives_is_as_it_was(self):
        self.assertEqual(asked(["asin", "x"], "a")["forms"][0]["expression"], ["eq", "x", ["sin", "a"]])
        self.assertEqual(asked(ln("x"), "a")["forms"][0]["expression"], ["eq", "x", ["exp", "a"]])


def solutions(left, right=0):
    """The solutions of an equation of numbers, and whether they are the real ones alone; or None."""
    shown = stands.solutions(typed(["eq", left, right]), X)
    return None if shown is None else (shown[0], shown[2])


class AnswerTests(unittest.TestCase):
    """What solve gives of an equation of numbers that its routes refuse: every solution, each shown."""

    def test_the_solutions_are_given_exact_and_in_order(self):
        reply = asked(add(ln("x"), ln(add("x", 3))), ln(10))
        self.assertEqual((listed(reply), reply["checked"], reply.get("remarks")), ([2], "symbolically", None))
        # ⁴√(3^(x − 6))⁴ = 9 is solved on the real line, as e to a power is undone only there.
        real = asked(power(root(power(3, less("x", 6)), 4), 4), 9)
        self.assertEqual((listed(real), real.get("remarks")), ([8], ["real-solutions-only"]))
        self.assertEqual(listed(asked(power(ln("x"), 2), power(ln(add("x", 1)), 2))),
                         [["add", ["div", -1, 2], ["div", ["sqrt", 5], 2]]])
        seven = listed(asked(power(add(ln("x"), 1), 7), 2))
        self.assertEqual(seven[0], ["exp", ["add", -1, ["root", 2, 7]]])
        self.assertEqual(len(seven), 7)

    def test_a_solution_of_an_isolated_root_is_a_decimal_whose_digits_are_shown(self):
        reply = asked(add(power(ln("x"), 9), ln("x")), 1)
        nine = listed(reply)
        self.assertEqual((len(nine), reply["checked"], reply["forms"][0]["approximate"]), (9, "numerically", True))
        # e to the real root of t⁹ + t = 1, as mpmath has it by itself.
        self.assertEqual(nine[0], ["decimal", 228028529204794564633242980070, 29])

    def test_a_root_of_a_polynomial_in_the_variable_is_as_exact_as_of_the_polynomial_alone(self):
        # e^(2u) + e^u = 6 where u is x³ + x, which is ln 2: the real root of x³ + x = ln 2, written by the formula
        # for a cubic, and past the length of a solution that is the method's own.
        inside = add(power("x", 3), "x")
        reply = asked(add(power(E, times(2, inside)), power(E, inside)), 6)
        self.assertEqual((reply["checked"], reply["forms"][0]["approximate"], reply.get("remarks")),
                         ("symbolically", False, ["real-solutions-only"]))
        (found,) = map(build.build, listed(reply))
        self.assertLess(abs(sympy.N(found - sympy.nsolve(X**3 + X - sympy.log(2), X, 1, prec=50), 40)), 10**-30)
        self.assertLessEqual(sympy.count_ops(found), roots.MAXIMUM_EXACT)
        # The same polynomial of fractions: x³ + x = 1, where e^(2u) + e^u = 2 and u is x³ + x − 1.
        inside = add(power("x", 3), "x", -1)
        reply = asked(add(power(E, times(2, inside)), power(E, inside)), 2)
        self.assertEqual(listed(reply), listed(asked(add(power("x", 3), "x"), 1))[:1])
        # In a piece the roots of t³ + t = π are SymPy's own, and x is ln of the real one.
        reply = asked(add(power(E, times(3, "x")), power(E, "x")), PI)
        self.assertEqual((reply["checked"], reply["forms"][0]["approximate"]), ("symbolically", False))
        (found,) = map(build.build, listed(reply))
        self.assertEqual(str(sympy.N(found, 30)), "0.214387780092674803144087440592")

    def test_the_roots_of_a_power_are_written_as_those_of_a_number_are(self):
        found, said = solutions(power(less(root(add("x", 1)), 2), 3), 1)
        half = sympy.Rational(1, 2)
        self.assertEqual((set(found), said), ({sympy.Integer(8), half + 3 * sympy.sqrt(3) * sympy.I / 2,
                                               half - 3 * sympy.sqrt(3) * sympy.I / 2}, False))

    def test_a_solution_counts_once_and_one_a_range_leaves_out_may_be_one_that_is_given(self):
        # 1 is a root of two cases of the absolute values; e^(−iπ), which ln never undoes to, is −1.
        self.assertEqual(solutions(less(power(size("x"), 2), size(less("x", 1))), 1), ([1, -2], True))
        self.assertEqual(solutions(power(ln("x"), 2), less(0, power(PI, 2))), ([-1], False))

    def test_no_solution_is_said_in_place_of_a_refusal_and_the_real_line_is_named(self):
        self.assertEqual(solutions(add(root("x"), root(add("x", 1))), -1), ([], False))
        self.assertEqual(solutions(add(size(less("x", 1)), size(add("x", 1))), 1), ([], True))
        self.assertEqual(solutions(["sinh", "x"], 3), ([sympy.asinh(3)], True))

    def test_a_candidate_that_is_not_decided_refuses_the_whole(self):
        both = times(less(ln("x"), 1), less(ln("x"), 2))
        self.assertEqual(len(solutions(both)[0]), 2)
        first = stands.is_root

        def undecided(equation, variable, candidate, real):
            return None if candidate.value == sympy.E else first(equation, variable, candidate, real)

        with patch.attribute(stands, "is_root", undecided):
            self.assertIsNone(solutions(both))
            self.assertEqual(shown(both), (stands.ROOT, False))

    def test_a_rewrite_that_declines_part_of_the_way_leaves_no_candidate(self):
        def half(method, upper, letters, kinds, path):
            yield from method.zeros(method.variable, sympy.Integer(1), path)
            raise rows.Declined("half way")

        equation = (power(ln("x"), 2), power(ln(add("x", 1)), 2))
        with patch.attribute(rewrites, "REWRITES", (half,) + rewrites.REWRITES):
            self.assertEqual(solutions(*equation), ([(sympy.sqrt(5) - 1) / 2], False))
        with patch.attribute(rewrites, "REWRITES", (half,)):
            self.assertIsNone(solutions(*equation))

    def test_a_list_with_a_solution_that_is_long_to_read_is_of_decimals_and_a_fraction_in_it_is_exact(self):
        # Two of the three that solve (ln x)³ + ln x = 1 are past the length of an exact root, wherever one comes from.
        for left, right, checked in ((power(less(root("x", 3), 1), 5), 2, "symbolically"),
                                     (add(power(ln("x"), 3), ln("x")), 1, "numerically"),
                                     (add(power("x", 3), "x"), ln(2), "numerically")):
            reply = asked(left, right)
            self.assertEqual((reply["checked"], reply["forms"][0]["approximate"]), (checked, checked == "numerically"),
                             (left, right))
        # 4ˣ is 8 at ln 8/ln 4, which is 3/2.
        two = power(2, "x")
        reply = asked(times(less(power(4, "x"), 8), add(power(two, 5), two, -3)))
        self.assertEqual(listed(reply)[1], ["div", 3, 2])

    def test_a_solution_that_no_decimal_is_shown_of_and_that_is_not_exact_is_refused(self):
        def refused(*_):
            raise sentences.Failed("could-not-do-this")

        with patch.attribute(decimals, "decimal", refused):
            reply = asked(less(ln(add("x", UNIT)), ln(less("x", UNIT))), UNIT)
            self.assertEqual((reply["checked"], reply["forms"][0]["approximate"]), ("symbolically", False))
            self.assertEqual(asked(add(power(ln("x"), 9), ln("x")), 1).get("failed"), "cannot-solve")

    def test_an_exception_of_sympys_own_is_a_refusal_the_method_is_asked_after(self):
        restored = []
        with patch.attribute(state, "restore", lambda: restored.append(True)):
            reply = asked(["cosh", ln("x")], -10)
        self.assertEqual((len(listed(reply)), reply["checked"], restored), (2, "symbolically", [True]))
        for value in (add(-10, times(3, root(11))), add(-10, times(-3, root(11)))):
            self.assertEqual(comes_to_zero(["cosh", ln("x")], -10, typed(["eq", value, 0]).lhs.doit()), True)

        def raises(error):
            def route(*_):
                raise error
            return route

        equation = (add(ln("x"), ln(add("x", 3))), ln(10))
        for error, failed in ((AttributeError(), None), (NotImplementedError(), None), (RecursionError(), "too-large"),
                              (ZeroDivisionError(), "not-defined"), (sentences.Failed("no-solution"), "no-solution")):
            with patch.attribute(operations, "_by_a_route", raises(error)):
                self.assertEqual(asked(*equation).get("failed"), failed, error)
        with patch.attribute(operations, "_by_a_route", raises(KeyboardInterrupt())), \
                patch.attribute(stands, "solutions", raises(AssertionError())), self.assertRaises(KeyboardInterrupt):
            asked(*equation)

    def test_an_answer_that_a_route_gives_is_not_asked_of_the_method(self):
        def refused(_, __, is_in_one=False):
            # Of an equation with other names it is asked first whether they are one root or power.
            if not is_in_one:
                raise AssertionError

        with patch.attribute(stands, "solutions", refused):
            self.assertEqual(listed(asked(less(power("x", 2), 4))), [-2, 2])
            self.assertEqual(listed(asked(add(power("x", 2), times("a", "x")))), [0, times(-1, "a")])


def named(left, right=0, variable="x"):
    """The solutions of an equation with other names, what they ask of them, and whether they are the real ones
    alone; or None where the method declines."""
    shown = stands.solutions(typed(["eq", left, right]), sympy.Symbol(variable))
    return shown and (shown[0], list(shown[1]), shown[2])


def where(left, right=0, variable="x"):
    """What a reply says that its result asks of the names, or the reason it is refused."""
    reply = asked(left, right, variable)
    return reply.get("failed") or reply.get("only-where", [])


def is_met(statement, at):
    """Whether a statement of two sides holds at values of the names, by the decimals the sides come to."""
    sides = typed(["eq", *statement[1:]])
    return bool(decide.RELATIONS[statement[0]](*(stands.at_point(side, at)[0] for side in (sides.lhs, sides.rhs))))


def e_to(inside):
    return power(E, inside)


A, B = sympy.Symbol("a"), sympy.Symbol("b")
GROWTH = ("A", times("P", e_to(times("r", "t"))))
# A quarter turn, and one the other way.
QUARTER, MINUS_QUARTER = over(PI, 2), over(times(-1, PI), 2)


class NamedTests(unittest.TestCase):
    """What solve gives of an equation with other names that its routes refuse: every solution, and what
    they all ask of the names."""

    def test_a_formula_is_solved_for_one_of_its_names_and_written_as_a_person_writes_it(self):
        reply = asked(*GROWTH, "t")
        self.assertEqual(reply["forms"][0]["expression"], ["eq", "t", ["div", ["ln", ["div", "A", "P"]], "r"]])
        self.assertEqual((reply["checked"], reply["remarks"], reply["only-where"]),
                         ("symbolically", ["real-solutions-only"], [["gt", over("A", "P"), 0], ["ne", "r", 0]]))
        self.assertEqual(listed(asked(*GROWTH, "r")), [["div", ["ln", ["div", "A", "P"]], "t"]])
        self.assertEqual(named(e_to("x"), "a"), ([sympy.log(A)], [["gt", "a", 0]], True))
        # N = M·2^(t/d) divides by d, and d·ln(N/M)/ln 2 has a value where d is 0.
        doubling = asked("N", times("M", power(2, over("t", "d"))), "t")
        self.assertEqual(listed(doubling), [["div", ["mul", "d", ["ln", ["div", "N", "M"]]], ["ln", 2]]])
        self.assertEqual((doubling["remarks"], doubling["only-where"]),
                         (["real-solutions-only"], [["gt", over("N", "M"), 0], ["ne", "d", 0]]))

    def test_a_power_with_names_in_its_base_is_asked_to_be_of_what_is_above_0(self):
        reply = asked("A", times("P", power(add(1, "r"), "t")), "t")
        self.assertEqual(listed(reply), [over(ln(over("A", "P")), ln(add("r", 1)))])
        # 1 + r is asked to be above 0, and not to be 1, as ln 1 is divided by.
        self.assertEqual(reply["only-where"], [["gt", add("r", 1), 0], ["gt", over("A", "P"), 0], ["ne", "r", 0]])
        self.assertEqual(where(power("a", "x"), "b"), [["gt", "a", 0], ["gt", "b", 0], ["ne", "a", 1]])
        # 0 solves aˣ = 1 where a is below 0 too, and no statement is given that leaves that out.
        self.assertEqual(where(power("a", "x"), 1), "cannot-solve")

    def test_a_bound_is_one_of_the_values_exactly_where_the_solutions_hold_there(self):
        for left, right, said in (
                (size(less("x", "a")), "b", [["ge", "b", 0]]), (root("x", 4), "a", [["ge", "a", 0]]),
                (["asin", "x"], "a", [["le", ["le", MINUS_QUARTER, "a"], QUARTER]]),
                (["acos", "x"], "a", [["le", ["le", 0, "a"], PI]]),
                (["atan", "x"], "a", [["lt", ["lt", MINUS_QUARTER, "a"], QUARTER]]),
                (["cosh", "x"], "a", [["ge", "a", 1]]), (["tanh", "x"], "a", [["lt", ["lt", -1, "a"], 1]]),
                (["sinh", "x"], "a", []), (ln("x"), "a", []), (root("x", 3), "a", []),
                (add(e_to("x"), over("a", e_to("x"))), 2, [["le", ["lt", 0, "a"], 1]]),
                # Beside e^√a, e^(−√a) is a solution where a is −π² as well, where the two are one number.
                (power(ln("x"), 2), "a", [["ge", "a", times(-1, power(PI, 2))]]),
                (less(power(["atanh", "x"], 2), times(2, ["atanh", "x"])), "a", [["ge", add("a", 1), ["div", times(-1, power(PI, 2)), 4]]]),
                (power(ln("x"), 2), less(-1, over(1, power("a", 2))),
                 [["le", add(1, over(1, power("a", 2))), power(PI, 2)]]),
                # sinh(2 + iπ/2) and sinh(2 − iπ/2) are two numbers, and sinh⁻¹ gives 2 − iπ/2 of neither.
                (less(power(["asinh", "x"], 2), times(4, ["asinh", "x"])), "a", [["gt", add("a", 4), ["div", times(-1, power(PI, 2)), 4]]])):
            self.assertEqual(where(left, right), said, (left, right))
        # Each side of a bound, and the bound, as the equation itself has it at a number.
        for left, at, count in ((size(less("x", 2)), over(1, 9), 2), (size(less("x", 2)), 0, 1), (["cosh", "x"], 1, 1),
                                (add(e_to("x"), over(1, e_to("x"))), 2, 1), (power(ln("x"), 2), times(-1, power(PI, 2)), 1)):
            self.assertEqual(len(listed(asked(left, at))), count, (left, at))
        for left, at in ((size(less("x", 2)), over(-1, 9)), (["asin", "x"], 2), (["atan", "x"], QUARTER), (["tanh", "x"], 1),
                         (["cosh", "x"], over(1, 2)), (add(e_to("x"), over(over(10, 9), e_to("x"))), 2)):
            self.assertIn(asked(left, at).get("failed"), ("no-solution", "no-real-solution"), (left, at))

    def test_nothing_is_said_of_a_power_that_is_never_0_and_a_pair_that_is_never_real_is_left_out(self):
        self.assertEqual(asked(over(less(["atan", times("m", "x")], 1), power(2, "x")), 0)["only-where"], [["ne", "m", 0]])
        reply = asked(times("a", ["sinh", power("x", 2)]), 1)
        self.assertEqual((len(listed(reply)), reply["only-where"]), (2, [["gt", "a", 0]]))

    def test_a_name_that_is_divided_by_is_asked_not_to_be_0_where_a_solution_has_a_value(self):
        # Every number solves e^(bx) = 1 where b is 0, and 0 has a value there.
        self.assertEqual(named(e_to(times("b", "x")), 1), ([0], [["ne", "b", 0]], True))
        self.assertEqual(where(times(less("x", "b"), add(times("a", e_to("x")), "a"))), [["ne", "a", 0]])
        self.assertEqual(where(over("a", "x"), 3), [["ne", "a", 0]])
        # No number solves a·(eˣ + 1) = 0, but where a is 0.
        self.assertEqual(named(times("a", add(e_to("x"), 1))), ([], [["ne", "a", 0]], True))
        # b/a and 1/b have no value where a and b are 0, so that is said of the equation and not among what the solutions ask.
        self.assertEqual(named(times("a", e_to("x")), "b"), ([sympy.log(B / A)], [["gt", over("b", "a"), 0]], True))
        self.assertEqual(named(over(1, less(e_to("x"), "a")), "b"),
                         ([sympy.log(A + 1 / B)], [["gt", add("a", over(1, "b")), 0]], True))
        # sinh(a/∛a) is written sinh(a^(2/3)), which has a value where a is 0, and there every number solves it.
        self.assertEqual(where(times(["asinh", "x"], ["root", "a", 3]), "a"), [["ne", "a", 0]])
        self.assertEqual(where(times(["asinh", "x"], ["root", "a", 3]), "b"), [["ne", "a", 0]])
        # What is divided by on the way to a candidate that a range leaves out is asked of nothing.
        self.assertEqual(named(root(add(times("p", ["sinh", less(9, "x")]), 7)), -2, "p"), ([], [], False))
        # a·sin⁻¹ x = a·sin⁻¹(x + 3) has no solution, but where a is 0, and there every number solves it.
        self.assertEqual(named(times("a", ["asin", "x"]), times("a", ["asin", add("x", 3)])), ([], [["ne", "a", 0]], False))
        for left, right, said in ((times("a", ["asinh", add("x", 1)]), times("a", ["asinh", times(2, "x")]), "a"),
                                  (times("c", ln("x")), times("c", ln(power("x", 2))), "c"),
                                  (times(less("b", "c"), ["root", add("x", "b"), 3]),
                                   times(less("b", "c"), ["root", times(2, "x"), 3]), "b")):
            self.assertEqual(where(left, right), [["ne", said, "c" if said == "b" else 0]], (left, right))
        self.assertEqual(named(["asinh", add("x", "a")], ["asinh", times(2, "x")]), ([A], [], False))

    def test_a_power_to_a_name_that_a_solution_divides_by_is_asked_not_to_be_0(self):
        grown, other = power(add(1, "r"), "t"), power("b", "t")
        for left in (times("x", grown), times("x", grown, other), times("m", "x", grown), add(times("x", grown), "c"),
                     times(power("x", 2), grown), times(less("x", "c"), grown)):
            self.assertIn(["ne", power(add("r", 1), "t"), 0], asked(left, "a")["only-where"], left)
        self.assertEqual(asked(times(e_to("x"), other), "a")["only-where"], [["gt", over("a", other), 0]])
        # a·(1 + r)ᵗ has a value where that power is 0, and the equation has none there.
        self.assertEqual(asked(over("x", grown), "a")["only-where"], [["ne", power(add("r", 1), "t"), 0]])
        # b/a has one where the power is 0, and there every number solves the equation.
        self.assertEqual(asked(times(less(times("a", "x"), "b"), other), 0)["only-where"], [["ne", "a", 0], ["ne", other, 0]])

    def test_where_the_equation_as_typed_divides_by_0_at_a_solution_is_asked(self):
        # Each piece as it is at the solution, and not worked out again: sin⁻¹x is w at sin w, where w is in its range,
        # and a power of a root is that power of what the root is.
        for piece, said in ((["asin", "x"], [["le", ["le", MINUS_QUARTER, less(over(1, 2), "p")], QUARTER]]), (ln("x"), []), (power("x", ["div", 2, 3]), [["le", "p", over(1, 2)]]),
                            (root("x", 4), [["le", "p", over(1, 2)]]), (["asinh", "x"], [])):
            self.assertEqual(where(over(1, add(piece, "p")), 2), said, piece)
        self.assertEqual(where(over(add(times(over(1, 2), ln("x")), over(1, 3)), add(ln("x"), "p")), over(9, 4)), [["ne", "p", over(2, 3)]])
        # The c of (9s + 3)/(s + c) = c, s being sin⁻¹(x + 9): the two are −3 and −s where s is −1/3.
        inside = ["asin", add("x", 9)]
        self.assertEqual(where(over(add(times(9, inside), 3), add(inside, "c")), "c", "c"), [["ne", inside, ["div", -1, 3]]])
        quotient = over(ln("x"), less(ln("x"), "a"))
        self.assertEqual(named(quotient, 2), ([sympy.exp(2 * A)], [["ne", "a", 0]], False))
        # ln(e^(1/a)) is 1/a, which is never 0.
        self.assertEqual(named(over(1, ln("x")), "a"), ([sympy.exp(1 / A)], [], False))
        # ln x has no value at 0, which ln b is where b is 1.
        self.assertEqual(where(times(less(ln("x"), "a"), less(e_to("x"), "b")), 0), [["gt", "b", 0], ["ne", "b", 1]])
        self.assertEqual(named(times(less("x", "a"), less(e_to("x"), "b"))), ([A, sympy.log(B)], [["gt", "b", 0]], True))
        # k = A·e^(−e/(R·x)) divides by R·x, which is −e/ln(k/A) at the solution and never 0, and has none where A is k.
        self.assertEqual(where("k", times("A", e_to(over(times(-1, E), times("R", "x"))))),
                         [["gt", over("k", "A"), 0], ["ne", "A", "k"], ["ne", "R", 0]])

    def test_a_solution_is_written_shorter_only_where_that_is_the_same_whatever_the_names_are(self):
        self.assertEqual(stands._written(sympy.sqrt(4 * A ** 2 + 4) / 2), sympy.sqrt(A ** 2 + 1))
        self.assertEqual(stands._written(sympy.log(A) / (sympy.log(3) - sympy.log(2))),
                         sympy.log(A) / sympy.log(sympy.Rational(3, 2)))
        # The app reads ∛a as the real root where a is below 0, and its logarithm is then no third of ln a.
        third = sympy.log(A ** sympy.Rational(1, 3)) + B
        self.assertEqual(stands._written(third), third)

    def test_what_a_row_asks_goes_with_the_candidate_as_a_whole_statement(self):
        equation = typed(["eq", root(add(e_to("x"), "a")), "b"])
        (candidate,) = inner.Method(X, True).solutions(equation)
        self.assertEqual(list(candidate.asks), [decide.Asked(B, decide.GE), decide.Asked(B ** 2 - A, decide.GT)])
        self.assertEqual(where(root(add(e_to("x"), "a")), "b"),
                         [["ge", "b", 0], ["gt", add(times(-1, "a"), power("b", 2)), 0]])

    def test_a_statement_that_two_rules_write_as_each_other_stands(self):
        inside = ["asin", add(e_to(over(1, "x")), "c")]
        self.assertEqual(where(less(power(inside, 2), times("c", inside)), over(1, 5)), ["c"])

    def test_a_statement_goes_by_a_proof_and_never_for_the_values_tried(self):
        # a + 100 is above 0 at every point drawn for a, which shows nothing.
        self.assertEqual(named(root(ln("x")), add("a", 100)),
                         ([sympy.exp((A + 100) ** 2)], [["ge", add("a", 100), 0]], False))
        self.assertEqual(named(root(ln("x")), add(power("a", 2), 1)), ([sympy.exp((A ** 2 + 1) ** 2)], [], False))
        self.assertEqual(named(e_to("x"), less(-1, power("a", 2))), ([], [], True))
        self.assertEqual(where(e_to("x"), less(-1, power("a", 2))), "no-real-solution")
        # a − √(a² + 1) is below 0 whatever a is, so its logarithm is no real solution of sinh x = a.
        self.assertEqual(named(["sinh", "x"], "a"), ([sympy.log(A + sympy.sqrt(A ** 2 + 1))], [], True))
        self.assertEqual(named(["asinh", less(root(less("x", 3)), "a")], -3),
                         ([(A - sympy.sinh(3)) ** 2 + 3], [["ge", "a", ["sinh", 3]]], False))

    def test_statements_are_said_only_where_the_solutions_are_seen_to_meet_them(self):
        # a − 10⁶ is below 0 at each point drawn, and is above it at the one a little past the end of the bound.
        self.assertEqual(named(root(ln("x")), less("a", 10 ** 6)),
                         ([sympy.exp((A - 10 ** 6) ** 2)], [["ge", "a", 10 ** 6]], False))
        # A bound with a slope that another name changes: (6πb − 1)/(k − b) is above 3·10⁶ in a narrow band alone.
        inside = power(10, add(e_to("x"), 6))
        found, said, _ = named(over(add(times("k", inside), over(1, 3)), add(inside, times(2, ["constant", "pi"]))), "b")
        self.assertEqual((len(found), len(said)), (1, 2))
        # e to the power (a − 10¹²)² is too long to hold a little past the end, so nothing shows that it ever is one.
        self.assertEqual(where(root(ln("x")), less("a", 10 ** 12)), "cannot-solve")

    def test_a_solution_that_is_one_only_where_another_is_the_same_number_is_left_out(self):
        # x·|x| = a: √(−a) is one only where a is 0, and is √a there.
        self.assertEqual(named(times(size("x"), "x"), "a"), ([sympy.sqrt(A), -sympy.sqrt(-A)], ["a"], True))
        # Two of the five of ⁵√x³ = a are ones only where a is 0, and are 0 there.
        found, said, _ = named(power("x", ["div", 5, 3]), "a")
        self.assertEqual((len(found), said), (3, [["le", "a", 0]]))
        # |x| = −a² has 0 where a is 0: each of a² and −a² is the other there, and one of them stays, which is
        # one at no point drawn. That there is none is not said.
        self.assertEqual(where(size("x"), less(0, power("a", 2))), "cannot-solve")
        # The two of cosh x² = b − c with the lower sign are ones only where b − c is 1, and are 0 there as the others are.
        found, said, _ = named(["cosh", power("x", 2)], less("b", "c"))
        self.assertEqual((len(found), said), (2, [["ge", add("b", times(-1, "c")), 1]]))
        # A bound at which a solution has no value is not said to be one of the values. 1/b has none where b is 0,
        # and ln a has one there, so that b is not 0 is said.
        self.assertEqual(where(power(add(times("b", e_to("x")), "b"), 2), "b"), [["lt", ["lt", 0, "b"], 1]])
        self.assertEqual(where(times(less("x", over(1, "b")), less(e_to("x"), "a")), 0), [["gt", "a", 0], ["ne", "b", 0]])
        # e to a power and e to less that are one name and 1 over it: P has no value where what is under K is 0.
        grown = over("K", add(1, times(over(less("K", "M"), "M"), e_to(times(-1, "r", "t")))))
        self.assertEqual(where("P", grown, "P"), [["ne", "K", add(times(-1, "M", ["exp", times("r", "t")]), "M")], ["ne", "M", 0]])
        # tanh⁻¹(tanh w) is w, and leaves the cube root of a cube.
        cubed = ["root", add(times("b", ["atanh", less(times(-1, "a"), "x")]), times("a", "c")), 3]
        self.assertEqual(where(["ln", add(cubed, "a")], "a"), [["ne", "b", 0]])
        # The two of cosh x = 1 are one number, and nothing leaves one of them out where a is another.
        self.assertEqual(named(power(["cosh", "x"], 4), "a")[1], [["ge", "a", 1]])
        self.assertEqual(len(named(power(["cosh", "x"], 4), "a")[0]), 2)

    def test_a_condition_with_a_fifth_power_of_a_cube_root_is_said_as_it_is(self):
        self.assertEqual(where(power(add(size(power("x", 2)), power("c", 2)), over(3, 5)), "c"),
                         [["ge", add(power("c", over(5, 3)), times(-1, power("c", 2))), 0]])
        # (b + 3)^(4/3) + 1 is above 0 at every b.
        self.assertEqual(where(["sinh", less(2, "x")], power(add("b", 3), over(2, 3))), [])

    def test_a_solution_with_no_value_where_a_divisor_is_0_does_not_show_that_the_names_are_to_be_said(self):
        # At a = c one of the two of |ax + b| = |cx + d| has no value, and the other is a solution.
        sides = [size(add(times(one, "x"), other)) for one, other in (("a", "b"), ("c", "d"))]
        self.assertEqual(where(*sides), "cannot-solve")
        # Nothing shows what is asked of b and c here, and it is seen that something is.
        self.assertEqual(where(add(times("b", ["ln", add(["cosh", "x"], -1)]), "c"), 0), ["b", "c"])

    def test_the_names_are_given_where_only_a_point_with_a_name_0_shows_that_the_solutions_are_none(self):
        # sinh⁻¹(−c((x + b/c)/x)²) = c − a gives 0 where b is 0, and there the equation has no value. No point drawn
        # has b be 0, and what is not to be 0 is no sum of a number times b.
        inside = ["div", add("x", ["div", "b", "c"]), "x"]
        found, said, _ = named(["asinh", less(0, times("c", power(inside, 2)))], less("c", "a"))
        self.assertEqual((len(found), said), (2, ["a", "b", "c"]))

    def test_what_a_real_function_is_to_be_asks_to_be_real(self):
        self.assertEqual(where(power(["sinh", "x"], 4), "a"), [["ge", "a", 0]])
        self.assertEqual(where(power(["tanh", "x"], 4), "a"), [["lt", ["le", 0, "a"], 1]])
        self.assertEqual(where(["sinh", "x"], ln("a")), [["gt", "a", 0]])
        self.assertEqual(where(power(["sinh", "x"], 3), "a"), [])

    def test_the_names_alone_are_given_where_nothing_writes_what_is_asked(self):
        self.assertEqual(where(add(root("x"), root(add("x", "a"))), 3), ["a"])
        self.assertEqual(where(add(root("x"), root("a")), "b"), ["a", "b"])
        # √x is ∛b times one of three: one of them where b is above 0, and the other two where it is below.
        self.assertEqual((len(listed(asked(power(root("x"), 3), "b"))), where(power(root("x"), 3), "b")), (3, ["b"]))
        # ln(−a) is real where a is below 0 and ln a where it is above, and there is no a at which both are.
        self.assertEqual(where(times(less(e_to("x"), "a"), add(e_to("x"), "a"))), ["a"])
        self.assertEqual(where(["sinh", "x"], over("a", "b")), ["a", "b"])
        self.assertEqual(where(add(size("x"), size(less("x", "a"))), "b"), [["gt", add("a", "b"), 0], ["gt", add(times(-1, "a"), "b"), 0]])
        # More statements than are said of one result, though each could be.
        self.assertGreater(len(where(times(less(root("x"), "a"), less(root("x"), "b"), less(root("x"), "c"),
                                           less(root("x"), "k")), 0)), 3)

    def test_two_logarithms_added_ask_that_what_each_is_of_is_above_0(self):
        # Of the two roots of x² + ax = eᵇ one is above 0 whatever a and b are, and x + a is too there.
        reply = asked(add(ln("x"), ln(add("x", "a"))), "b")
        self.assertEqual((len(listed(reply)), reply.get("only-where"), reply.get("remarks")), (1, None, None))

    def test_an_odd_root_is_given_where_what_is_written_is_read_as_the_root_that_was_found(self):
        def cube(under):
            return ["root", under, 3]
        third, minus = sympy.Rational(1, 3), times(-1, "a")
        self.assertEqual(named(over(1, add(cube(add(times("a", "x"), 7)), "k")), 7, "k"),
                         ([sympy.Rational(1, 7) - (A * X + 7) ** third], [], False))
        # Each is a root wherever ∛b is the real one, as the app reads it, and what is asked is met.
        for left, right, count in ((power(add("x", "a"), 3), "b", 3), (times("a", power(add(e_to("x"), 1), 3)), -2, 1),
                                   (power(add(e_to("x"), "a"), 3), "b", 1), (times(cube("a"), e_to("x")), "b", 1),
                                   (times(cube("a"), e_to("x")), "a", 1), (e_to("x"), power("a", over(-4, 3)), 1),
                                   (e_to("x"), times(cube(times(4, "a")), "b"), 1),
                                   (power("x", 2), times(8, "a"), 2)):
            found, said, _ = named(left, right)
            self.assertEqual(len(found), count, (left, right))
            for at in ({A: sympy.Rational(-8, 3), B: sympy.Rational(7, 5)}, {A: sympy.Rational(8, 3), B: sympy.Rational(-7, 5)},
                       {A: sympy.Rational(-8, 3), B: sympy.Rational(-90, 7)}, {A: sympy.Rational(8, 3), B: sympy.Rational(90, 7)}):
                if all(is_met(one, at) for one in said):
                    for one in found:
                        self.assertTrue(stands.comes_to_zero(typed(["eq", left, right]), X, one, workings=workings(at)), (left, right, one))
        # Of the seven seventh roots of 2 one is real, and the others beside a are never real.
        self.assertEqual(named(power(add(e_to("x"), "a"), 7), 2),
                         ([sympy.log(sympy.root(2, 7) - A)], [["lt", "a", ["root", 2, 7]]], True))

    def test_powers_of_names_that_sympy_joins_to_one_that_is_read_otherwise_are_declined(self):
        def to(under, *power_):
            return power(under, over(*power_))
        a, u, v = "a", less(1, "a"), add("a", 5)
        joined = over(1, add(power(root(add(times("a", "x"), 7)), over(2, 3)), "k"))
        self.assertIsNone(named(joined, 7, "k"))
        self.assertEqual(asked(power(["sinh", less("x", "a")], 6), "b").get("failed"), "cannot-solve")
        for left, right in ((times(["sinh", "x"], to(a, -1, 3)), times(-1, to(a, 1, 6))),
                            (times(power("x", 4), to(over("a", "b"), -1, 2)), to(over("a", "b"), 1, 3)),
                            (times(power(add("x", 1), 6), to(v, 2, 5)), times(-1, to(v, 1, 4))),
                            (times(over(["cosh", "x"], less("b", 2)), to(a, 1, 6)), times(less("b", 2), to(a, -2, 3))),
                            # Of an even root of an odd one, and of one that a rewrite makes.
                            (power("x", 2), to(u, 1, 3)), (ln("x"), root(to(u, 2, 3))), (power(["sinh", less("x", "a")], 6), to(a, 1, 3)),
                            (ln("x"), e_to(over(ln("a"), 3))),
                            # Two even roots joined to an odd one, and an odd and two even ones joined to a itself.
                            (e_to("x"), times(root("a"), to(a, 1, 6))), (e_to("x"), times(to(a, 1, 3), to(a, 1, 6), root("a"))),
                            # What is under one is written otherwise, and SymPy joins the two still.
                            (e_to("x"), times(to(times(4, "a"), 1, 3), root("a"))),
                            (e_to("x"), times(to(v, 1, 3), root(add(5, "a"))))):
            self.assertIsNone(named(left, right), (left, right))
        # A number that SymPy takes out of a root, and a root of what is never above 0, are no joining.
        self.assertEqual(len(named(power(less("x", 3), 3), times(over(2, 5), power("a", 4)))[0]), 3)
        self.assertEqual(len(named(power(add("x", 1), 5), times(-1, size("a")))[0]), 5)
        # Of what is shown not to be below 0 the real root is the principal one, and all may be joined.
        square = add(power("a", 2), 1)
        self.assertEqual(named(e_to("x"), times(to(square, 1, 3), root(square))),
                         ([sympy.log((A ** 2 + 1) ** sympy.Rational(5, 6))], [], True))
        self.assertEqual(len(named(power("x", 2), to(square, 1, 3))[0]), 2)
        self.assertEqual(named(over(1, add(power(root(add(power("a", 2), 7)), over(2, 3)), "k")), 7, "k"),
                         ([sympy.Rational(1, 7) - (A ** 2 + 7) ** sympy.Rational(1, 3)], [], False))

    def test_a_row_says_never_on_the_real_line_only_of_what_is_shown_to_be_real_inside_it(self):
        never = less(-1, power("a", 2))
        # e^(2·tanh⁻¹ x) is below 0 where x is past 1, and e^(√x) where x is below 0.
        for inside in (times(2, ["atanh", "x"]), ["acosh", "x"], root("x")):
            self.assertIsNone(named(e_to(inside), never), inside)
        self.assertIsNone(named(times(add(e_to(times(2, ["atanh", "x"])), power("b", 2), 1), less(e_to("x"), 3))))
        self.assertEqual(named(e_to(add(power("x", 2), "b")), never), ([], [], True))

    def test_at_a_point_only_decimals_are_worked_out_and_a_long_expression_is_not_given_to_simplify(self):
        # A fraction to the power 10⁷ has millions of digits, and its decimals are had at once.
        self.assertIs(decide.is_zero(A ** 10**7 + 1), False)

        def refused(_):
            raise AssertionError

        hidden = sum(sympy.sin(place * A) ** 2 + sympy.cos(place * A) ** 2 - 1 for place in range(1, 5))
        self.assertGreater(sympy.count_ops(hidden), limits.MOST_SIMPLIFIED)
        with patch.attribute(decide.check, "simplified_to_zero", refused):
            self.assertIsNone(decide.is_zero(hidden))

    def test_a_solution_is_held_to_the_equation_at_a_point_by_decimals_and_no_exact_number(self):
        equation = typed(["eq", add(power(["tanh", over(-3, "x")], 5), "b"), -1])
        found = stands.solutions(equation, X)[0]
        self.assertEqual(len(found), 1)

        def refused(*_):
            raise AssertionError

        # Nothing exact is asked: not whether a number is real, nor its sign, nor whether it is 0.
        with patch.attribute(decide, "side", refused), patch.attribute(decide, "is_zero", refused), \
                patch.attribute(inner.sympy.Expr, "_eval_is_extended_positive_negative", refused):
            for at in ({B: sympy.Rational(-3, 7)}, {B: sympy.Rational(-20, 7)}):
                self.assertTrue(all(stands.comes_to_zero(equation, X, one, workings=workings(at)) for one in found))
            self.assertFalse(stands.comes_to_zero(equation, X, 2 * found[0], workings=workings({B: sympy.Rational(-3, 7)})))
        # A number as small as e^(-700) is no end of the cut of ln, and 0 is one at which ln has no value.
        logarithm = typed(["eq", ln("x"), "b"])
        self.assertTrue(stands.comes_to_zero(logarithm, X, sympy.exp(B), workings=workings({B: sympy.Integer(-700)})))
        with self.assertRaises(stands.NoValue):
            stands.comes_to_zero(logarithm, X, B - B * sympy.cos(B) ** 2 - B * sympy.sin(B) ** 2, workings=workings({B: sympy.Integer(2)}))
        # The solution less 1/2 is e^(−700/9), which 120 digits tell from 0 beside 1/2 and 60 do not: neither is taken.
        with self.assertRaises(stands.Undecided):
            stands.comes_to_zero(typed(["eq", ln(less("x", over(1, 2))), "b"]), X, sympy.exp(B) + sympy.Rational(1, 2),
                                 workings=workings({B: -sympy.Rational(700, 9)}))
        # The common logarithm is ln over ln 10, and is told from 0 as that is.
        self.assertEqual(len(named(power(times("a", add(["log", "x"], 2)), over(1, 3)), 1)[0]), 1)
        # What is 0 at a solution is told from 0 by no rounding of what it is of: ln 1, its power, and (sinh x + a)³.
        self.assertEqual(named(power(add(ln("x"), "b"), 5), 0), ([sympy.exp(-B)], [], False))
        self.assertEqual(named(ln(add(ln("x"), "a")), 0), ([sympy.exp(1 - A)], [], False))
        self.assertEqual(len(named(power(add(["sinh", "x"], "a"), 3), 0)[0]), 1)
        # e^(e^(e^1000)) has no decimals that are worked out.
        with self.assertRaises(stands.Undecided):
            stands.comes_to_zero(equation, X, sympy.exp(sympy.exp(sympy.exp(B))), workings=workings({B: sympy.Integer(1000)}))

    def test_an_expression_that_is_long_once_multiplied_out_is_not_factored(self):
        long = 3 * A / (B + (A ** 3 - B ** 2 - 1) ** 5) ** 3
        self.assertLess(sympy.count_ops(long), limits.MOST_SIMPLIFIED)
        self.assertEqual((decide.degree(long), decide.degree(sympy.log(A * B) + A)), (46, 2))

        def refused(*_):
            raise AssertionError

        with patch.attribute(sympy, "factor_list", refused), patch.attribute(sympy, "factor_terms", refused):
            self.assertIs(stands.is_none_at([A], long), False)
            self.assertIs(stands.is_none_at([long + 1], long), False)
            # What is a factor of the other as it stands is seen without that.
            self.assertIs(stands.is_none_at([(A + B) * long], long), True)
            self.assertEqual(stands._written(long), long)

    def test_more_candidates_with_names_than_are_held_are_declined(self):
        self.assertEqual(len(named(power(add("x", "a"), 29), "b")[0]), 29)
        self.assertIsNone(named(power(add("x", "a"), 31), "b"))

    def test_a_row_that_asks_too_little_is_seen_at_the_points_drawn_for_the_names(self):
        with patch.attribute(rows.Root, "fits", lambda *_: True), self.assertRaises(stands.WrongRow):
            named(root(ln("x")), "a")
        self.assertEqual(named(root(ln("x")), "a"), ([sympy.exp(A ** 2)], [["ge", "a", 0]], False))
