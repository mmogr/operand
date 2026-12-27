"""What solve's method shows of an equation, and what solve says by it (stands.py, operations.py): a root
that stands, no solution, or neither; a row that is wrong, seen both ways round; and a solution through a
function with a range of something with another name in it."""

import unittest

import sympy

from bridge import decide, decimals, inner, limits, operations, rewrites, roots, rows, sentences, stands, state
from bridge.tests import patch
from bridge.tests.test_inner import E, ln, root, shown, size
from bridge.tests.test_parameters import PI, UNIT, add, asked, less, listed, over, power, times, typed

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
        self.assertEqual(asked(*equation), {"version": 4, "failed": "no-solution"})
        with patch.attribute(rows.RECORDS[sympy.acosh], "row", wide):
            self.assertEqual(asked(*equation), {"version": 4, "failed": "check-failed"})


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
        # SymPy's own test of whether a number is 0 raises on this one, which is tanh 0.
        hidden = sympy.tanh(1 + sympy.root(-1, 5) * sympy.exp(4 * sympy.I * sympy.pi / 5))
        self.assertIsNone(decide.is_zero(hidden))
        self.assertEqual(shown(power(less(["atanh", "x"], 1), 5), -1, over_reals=True), (stands.ROOT, True))

    def test_e_to_a_power_too_large_to_work_out_is_declined(self):
        tower = ln(ln(ln("x")))
        self.assertEqual(shown(add(power(tower, 9), tower), power(10, 11))[0], None)

    def test_what_the_method_was_not_written_for_is_a_decline_and_is_counted(self):
        def raises(*_):
            raise ZeroDivisionError

        with patch.attribute(stands, "_of_numbers", raises):
            self.assertEqual(shown(ln("x"), 2), (None, False))
            self.assertEqual(asked(power(add(ln("x"), 1), 7), 2), {"version": 4, "failed": "no-solution"})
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
        solution = solutions(add(power(ln("x"), 5), ln("x")), 1)[0][0]
        isolated = next(iter(solution.atoms(decimals.Isolated)))
        self.assertIs(decimals._root(isolated, 90), decimals._root(isolated, 90))

    def test_past_the_work_it_is_given_the_method_declines_and_the_refusal_stands(self):
        equation = (power(add(ln("x"), 1), 7), 2)
        with patch.attribute(limits, "MOST_WORK", 100):
            self.assertEqual(solutions(*equation), (None, False))
            # That there is a solution is still found, so "no solution" is not said.
            self.assertEqual(shown(*equation), (stands.ROOT, False))
            self.assertEqual(asked(*equation).get("failed"), "cannot-solve")
        self.assertEqual(len(solutions(power(add(ln("x"), 1), 100), 2)[0]), 100)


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

    def test_an_answer_that_solve_gives_is_as_it_was(self):
        self.assertEqual(asked(["asin", "x"], "a")["forms"][0]["expression"], ["eq", "x", ["sin", "a"]])
        self.assertEqual(asked(ln("x"), "a")["forms"][0]["expression"], ["eq", "x", ["exp", "a"]])


def solutions(left, right=0):
    return stands.solutions(typed(["eq", left, right]), X)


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

    def test_the_roots_of_a_power_are_written_as_those_of_a_number_are(self):
        found, real = solutions(power(less(root(add("x", 1)), 2), 3), 1)
        half = sympy.Rational(1, 2)
        self.assertEqual((set(found), real), ({sympy.Integer(8), half + 3 * sympy.sqrt(3) * sympy.I / 2,
                                               half - 3 * sympy.sqrt(3) * sympy.I / 2}, False))

    def test_a_solution_counts_once_and_one_a_range_leaves_out_may_be_one_that_is_given(self):
        # 1 is a root of two cases of the absolute values; e^(−iπ), which ln never undoes to, is −1.
        self.assertEqual(solutions(less(power(size("x"), 2), size(less("x", 1))), 1), ([1, -2], True))
        self.assertEqual(solutions(power(ln("x"), 2), less(0, power(PI, 2))), ([-1], False))

    def test_no_solution_is_said_in_place_of_a_refusal_and_the_real_line_is_named(self):
        self.assertEqual(solutions(add(root("x"), root(add("x", 1))), -1), ([], False))
        self.assertEqual(solutions(add(size(less("x", 1)), size(add("x", 1))), 1), ([], True))
        self.assertEqual(solutions(["sinh", "x"], 3), ([sympy.log(3 + sympy.sqrt(10))], True))

    def test_a_candidate_that_is_not_decided_refuses_the_whole(self):
        both = times(less(ln("x"), 1), less(ln("x"), 2))
        self.assertEqual(len(solutions(both)[0]), 2)
        first = stands.is_root

        def undecided(equation, variable, candidate, real):
            return None if candidate.value == sympy.E else first(equation, variable, candidate, real)

        with patch.attribute(stands, "is_root", undecided):
            self.assertEqual(solutions(both), (None, False))
            self.assertEqual(shown(both), (stands.ROOT, False))

    def test_a_rewrite_that_declines_part_of_the_way_leaves_no_candidate(self):
        def half(method, upper, letters, kinds, path):
            yield from method.zeros(method.variable, sympy.Integer(1), path)
            raise rows.Declined("half way")

        equation = (power(ln("x"), 2), power(ln(add("x", 1)), 2))
        with patch.attribute(rewrites, "REWRITES", (half,) + rewrites.REWRITES):
            self.assertEqual(solutions(*equation), ([(sympy.sqrt(5) - 1) / 2], False))
        with patch.attribute(rewrites, "REWRITES", (half,)):
            self.assertEqual(solutions(*equation), (None, False))

    def test_a_list_with_a_solution_that_is_long_to_read_is_of_decimals_and_a_fraction_in_it_is_exact(self):
        self.assertEqual(roots.is_short(sympy.exp(sympy.root(2, 7) - 1)), True)
        for left, right in ((power(less(root("x", 3), 1), 5), 2), (power(less("x", 1), over(5, 3)), -2)):
            reply = asked(left, right)
            self.assertEqual((reply["checked"], reply["forms"][0]["approximate"]), ("numerically", True), (left, right))
        # 4ˣ is 8 at ln 8/ln 4, which is 3/2.
        two = power(2, "x")
        reply = asked(times(less(power(4, "x"), 8), add(power(two, 5), two, -3)))
        self.assertEqual(listed(reply)[1], ["div", 3, 2])

    def test_a_solution_that_no_decimal_is_shown_of_is_given_exactly_though_it_is_long(self):
        equation = (less(ln(add("x", UNIT)), ln(less("x", UNIT))), UNIT)
        # x is cot ½, which SymPy writes with cos² 1 + sin² 1 − 1 times i in it.
        self.assertEqual(listed(asked(*equation))[0][:2], ["decimal", 183048772171245191926801943897])

        def refused(*_):
            raise sentences.Failed("could-not-do-this")

        with patch.attribute(decimals, "decimal", refused):
            reply = asked(*equation)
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
        def refused(*_):
            raise AssertionError

        with patch.attribute(stands, "solutions", refused):
            self.assertEqual(listed(asked(less(power("x", 2), 4))), [-2, 2])
            self.assertEqual(asked(power(add(ln("x"), "b"), 7), "c").get("failed"), "cannot-solve")
