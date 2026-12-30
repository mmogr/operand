"""Solve's method (inner.py, rewrites.py): that it reads an equation as it was typed, that its candidates
hold every solution, and that each rewrite that can add settles a candidate by its own reason."""

import unittest

import sympy

from bridge import build, check, decimals, inner, limits, rewrites, rows, stands
from bridge import roots as roots_of
from bridge.tests import patch
from bridge.tests.test_parameters import PI, UNIT, add, less, over, power, times, typed

E = ["constant", "e"]
SMALL = sympy.Rational(1, 10**20)


def ln(inside):
    return ["ln", inside]


def root(inside, index=2):
    return ["sqrt", inside] if index == 2 else ["root", inside, index]


def size(inside):
    return ["abs", inside]


def roots(left, right=0, variable="x", real=False):
    """The candidates of left = right that stand, a row's range having left none of them out."""
    equation, name = typed(["eq", left, right]), sympy.Symbol(variable)
    return [candidate.value for candidate in inner.Method(name, real).solutions(equation)
            if inner.LEFT_OUT not in candidate.path and stands.is_root(equation, name, candidate, real)]


def shown(left, right=0, variable="x", over_reals=False):
    return stands.verdict(typed(["eq", left, right]), sympy.Symbol(variable), over_reals)


class Case(unittest.TestCase):
    def assert_roots(self, found, wanted):
        """That the numbers found are those wanted, each once."""
        self.assertEqual(len(found), len(wanted), found)
        for number in wanted:
            near = [one for one in found if abs(sympy.N(one - number, 40)) < SMALL]
            self.assertEqual(len(near), 1, (number, found))


class ReadingTests(Case):
    def test_a_root_of_a_power_is_not_made_one_power(self):
        # SymPy builds each as ∛x, which is 2 at 8 alone.
        for left in (root(power("x", over(2, 3))), root(root(power("x", 2), 3))):
            self.assert_roots(roots(left, 2), [8, -8])
        self.assertEqual(len(roots(add(times(7, root(power(add(times(9, "x"), ["decimal", 5, 1]), over(2, 3)))),
                                       ["decimal", 25, 1]), PI)), 2)

    def test_a_power_is_each_of_its_roots_and_is_not_multiplied_out(self):
        self.assertEqual(len(roots(power(add(ln("x"), 1), 7), 2)), 7)
        self.assertEqual(len(roots(power(add(ln("x"), 1), 50), 2)), 50)
        self.assert_roots(roots(power(add(ln("x"), 1), -2), 4),
                          [sympy.exp(sympy.Rational(-1, 2)), sympy.exp(sympy.Rational(-3, 2))])

    def test_a_polynomial_in_a_piece_has_its_roots_isolated(self):
        found = roots(add(power(ln("x"), 9), ln("x")), 1)
        self.assertEqual(len(found), 9)
        self.assertEqual(shown(add(power(ln("x"), 9), ln("x")), 1), (stands.ROOT, False))

    def test_a_polynomial_with_i_among_its_coefficients_has_its_own_roots_and_not_their_conjugates(self):
        # (t − i)(t² + t + 1) = 0, for ln x.
        found = roots(add(power(ln("x"), 3), times(less(1, UNIT), add(power(ln("x"), 2), ln("x")))), UNIT)
        third = sympy.sqrt(3) * sympy.I / 2
        self.assert_roots(found, [sympy.exp(at) for at in (sympy.I, third - sympy.S.Half, -third - sympy.S.Half)])
        letter = sympy.Symbol("t")
        whole = letter ** 5 + (2 - 3 * sympy.I) * letter ** 2 + sympy.I / 7
        found = list(inner.Method(letter, False).roots(whole, letter))
        self.assertEqual(len(found), 5)
        self.assertTrue(all(abs(sympy.N(whole.subs(letter, one), 30)) < SMALL for one in found), found)

    def test_a_polynomial_in_a_power_of_a_piece_is_solved_for_that_power(self):
        # ln x is each square root of what solves u² + √2·u = 1, and each cube root of what solves u² − πu = 1.
        for power_of, middle, count in ((2, root(2), 4), (3, less(0, PI), 6)):
            found = roots(add(power(ln("x"), 2 * power_of), times(middle, power(ln("x"), power_of))), 1)
            self.assertEqual(len(found), count)
        self.assertEqual(shown(add(power(ln("x"), 5), times(root(2), ln("x"))), 1), (None, False))

    def test_a_function_with_no_record_is_a_piece_that_nothing_undoes(self):
        self.assertEqual(shown(over(1, ["gamma", "x"]), 0), (stands.NONE, False))
        self.assertEqual(shown(["gamma", "x"], 2), (None, False))

    def test_a_polynomial_in_the_variable_itself_has_its_roots_as_they_are_written_of_it_alone(self):
        x = sympy.Symbol("x")

        def candidates(inside, real=False):
            method = inner.Method(x, real)
            return [candidate.value for candidate in method.solutions(typed(["eq", ln(inside), 0]))], method.own
        # x³ + x = 1 is written by the formula for a cubic, and so it is under a logarithm.
        cubic = x**3 + x - 1
        found, own = candidates(add(power("x", 3), "x"))
        self.assertEqual(found, roots_of.given(check.Checks(check.Points(check.SEED)), cubic, x, roots_of.written(cubic, x)))
        self.assertEqual(own, set(found))
        # The three of x³ − 3x + 1 are real, and the formula writes them with roots of numbers that are not: they are isolated.
        found, own = candidates(add(power("x", 3), times(-3, "x"), 2))
        self.assertEqual([type(root) for root in found], [decimals.Isolated] * 3)
        self.assertEqual(own, set())
        # With a number that is no fraction they are SymPy's own, and the one of them that is real is a root.
        found, own = candidates(add(power("x", 3), "x", less(1, PI)), real=True)
        self.assertEqual(len(found), 3)
        self.assertEqual(own, set(found))
        self.assert_roots(roots(ln(add(power("x", 3), "x", less(0, PI))), 1, real=True),
                          [sympy.nsolve(x**3 + x - sympy.pi - sympy.E, x, 1, prec=50)])

    def test_a_cubic_in_a_piece_is_not_declined_for_coefficients_that_are_no_fractions(self):
        x, power_of_e = sympy.Symbol("x"), power(E, "x")
        found = roots(add(power(power_of_e, 3), power_of_e), PI, real=True)
        self.assert_roots(found, [sympy.log(sympy.nsolve(x**3 + x - sympy.pi, x, 1, prec=50))])
        self.assertEqual(len(roots(add(power(ln("x"), 3), times(root(2), ln("x"))), 1)), 3)
        # The three of t³ − 3t + ln 2 are real and are written with roots of numbers that are not: none is decided.
        self.assertEqual(shown(add(power(power_of_e, 3), times(-3, power_of_e), ln(2)), 0, over_reals=True), (None, True))
        # Past the third degree, with a coefficient that is √2·i, and with another name, it is declined as it was.
        for left, right in ((add(power(ln("x"), 4), times(root(2), ln("x"))), 1),
                            (add(power(ln("x"), 3), times(root(2), ["constant", "i"], ln("x"))), 1),
                            (add(power(ln("x"), 3), times("a", ln("x"))), 1)):
            with self.assertRaises(rows.Declined) as declined:
                list(inner.Method(x, False).solutions(typed(["eq", left, right])))
            self.assertEqual(str(declined.exception), "a polynomial past the second degree whose roots are not isolated")

    def test_a_piece_is_undone_only_to_what_its_function_is_somewhere(self):
        # sin⁻¹ x is never −√2 − 1, which is below −π/2.
        self.assert_roots(roots(power(add(["asin", "x"], 1), 2), 2), [sympy.sin(sympy.sqrt(2) - 1)])
        self.assert_roots(roots(power(["acos", "x"], 2), 4), [sympy.cos(2)])
        self.assert_roots(roots(power(ln("x"), 2), less(0, power(PI, 2))), [-1])
        self.assertEqual(shown(add(times(5, ["acosh", "x"]), 9), 8), (stands.NONE, False))
        self.assertEqual(shown(["asin", "x"], 2), (stands.NONE, False))
        self.assert_roots(roots(["asin", "x"], over(PI, 2)), [1])

    def test_a_function_of_its_own_inverse_is_what_is_inside(self):
        self.assert_roots(roots(["sinh", ["asinh", less("x", 1)]], 3), [4])
        self.assert_roots(roots(["sin", ["asin", "x"]], 2), [2])
        self.assert_roots(roots(power(E, ln("x")), -3), [-3])
        # e^(ln x) is x only where ln x has a value.
        self.assertEqual(shown(power(E, ln("x")), 0), (stands.NONE, False))
        self.assertEqual(shown(["tanh", ["atanh", "x"]], 1), (stands.NONE, False))

    def test_one_piece_inside_another_is_the_same_again(self):
        self.assert_roots(roots(ln(add(root("x"), 2)), 1), [(sympy.E - 2) ** 2])
        self.assertEqual(len(roots(power(add(ln(["acos", "x"]), 1), 5), times(2, UNIT))), 5)
        self.assertEqual(shown(root(ln("x")), -2), (stands.NONE, False))

    def test_where_the_variable_drops_out_and_a_number_is_left_there_is_no_solution(self):
        for left, right in ((add(ln("x"), 1), ln("x")), (times(0, "x"), 1), (over(ln("x"), ln("x")), 2),
                            (add(ln("x"), "a"), ln("x"))):
            self.assertEqual(shown(left, right), (stands.NONE, False))
        # Every number solves it where it has a value, which is not this method's to say.
        self.assertEqual(shown(ln("x"), ln("x"))[0], None)

    def test_what_is_never_a_value_has_no_solution(self):
        for left, right in ((power(E, "x"), 0), (power(E, times("a", "x")), 0), (power("x", over(-1, 3)), 0),
                            (size("x"), -1), (size("x"), UNIT), (root("x"), -2)):
            self.assertEqual(shown(left, right), (stands.NONE, False))

    def test_a_row_with_no_end_is_read_on_the_real_line(self):
        self.assertEqual(shown(power(E, "x"), -1), (stands.NONE, True))
        self.assert_roots(roots(power(E, "x"), 5, real=True), [sympy.log(5)])
        self.assert_roots(roots(size(less("x", 1)), 2, real=True), [3, -1])
        self.assertEqual(shown(["sin", "x"], 2), (stands.NONE, True))
        self.assertEqual(shown(["cosh", "x"], 0), (stands.NONE, True))
        self.assert_roots(roots(["sinh", "x"], 3, real=True), [sympy.asinh(3)])
        with self.assertRaises(rows.NeedsReal):
            roots(power(E, "x"), 5)
        # e to what may not be real is not read there: e^(2·ln x) is 4 at −2 as well.
        self.assertEqual(shown(power(E, times(2, ln("x"))), 4)[0], None)

    def test_a_function_is_added_by_its_record_alone(self):
        coth, sech = (lambda inside: ["coth", inside]), (lambda inside: ["sech", inside])
        with self.assertRaises(rows.Declined):
            roots(coth("x"), 2, real=True)
        records = {
            sympy.coth: rows.Record(of_e=lambda one: (one + 1 / one) / (one - 1 / one), real=True, divides=sympy.sinh),
            sympy.sech: rows.Record(of_e=lambda one: 2 / (one + 1 / one), real=True, divides=sympy.cosh)}
        with patch.entry(rows.RECORDS, sympy.coth, records[sympy.coth]), \
                patch.entry(rows.RECORDS, sympy.sech, records[sympy.sech]), \
                patch.entry(build.FUNCTIONS, "coth", sympy.coth), patch.entry(build.FUNCTIONS, "sech", sympy.sech):
            self.assert_roots(roots(coth(less("x", 1)), 2, real=True), [1 + sympy.atanh(sympy.Rational(1, 2))])
            self.assert_roots(roots(power(sech("x"), 2), over(1, 4), real=True), [sympy.acosh(2), -sympy.acosh(2)])
            # coth is never 1, and sech never 0, as e to a power is never 0.
            self.assertEqual(shown(coth("x"), 1), (stands.NONE, False))
            self.assertEqual(shown(sech(ln("x")), 0), (stands.NONE, False))
            self.assert_roots(roots(power(E, ["asinh", coth("x")]), 3, real=True), [sympy.atanh(sympy.Rational(3, 4))])

    def test_each_function_is_real_of_what_is_real_as_its_record_says(self):
        # sinh⁻¹ and tan⁻¹ are, so e to one of them and the absolute value of one are read on the real line.
        self.assert_roots(roots(power(E, ["asinh", "x"]), 2, real=True), [sympy.Rational(3, 4)])
        self.assert_roots(roots(size(["atan", "x"]), 1, real=True), [sympy.tan(1), -sympy.tan(1)])
        inside = add(["asinh", ["tanh", less("x", over(9, 4))]], 6)
        self.assertEqual(shown(power(size(inside), 6), 3), (stands.NONE, True))

    def test_a_decline_says_what_is_missing(self):
        angle = "no row on the real line yet for a function of an angle"
        for left, right, why in ((["tan", "x"], 2, angle), (add(["tan", "x"], ["sec", "x"]), 1, angle),
                                 (["sin", "x"], over(1, 2), "solutions with no end"),
                                 (times("x", power(E, "x")), 1, "pieces of several kinds")):
            with self.assertRaises(rows.Declined) as declined:
                roots(left, right, real=True)
            self.assertEqual(str(declined.exception), why)

    def test_a_polynomial_whose_coefficient_is_an_isolated_root_is_one(self):
        # cosh is a root of t³ + 7t = 3, which is isolated, and e^|x| then a root of a quadratic with it.
        inside = ["cosh", size("x")]
        self.assertEqual(shown(add(power(inside, 3), times(7, inside)), 3), (stands.NONE, True))
        self.assertEqual(len(roots(add(power(inside, 3), times(7, inside)), 30, real=True)), 2)

    def test_what_the_method_has_no_way_with_is_declined(self):
        quartic = add(times(3, ln(less(["decimal", 25, 1], "x"))), ln(add(times(7, "x"), root(3))))
        for left, right in ((times("x", power(E, "x")), 1), (power("x", "x"), 2), (["gamma", "x"], 2),
                            (quartic, ln(root(3))), (power(add(ln("x"), 1), limits.MOST_CANDIDATES + 1), 2)):
            self.assertEqual(shown(left, right)[0], None)


class RewriteTests(Case):
    def test_one_function_of_two_things_is_the_two_things_equal(self):
        for left, right in ((ln("x"), ln(add("x", 1))), (root("x", 3), root(add("x", 1), 3)),
                            (root(add("x", "a")), root("x")), (["asin", "x"], ["asin", add("x", 1)])):
            self.assertEqual(shown(left, right), (stands.NONE, False))
        # √(x² − 9) and √(x − 3) are both √(−5) at −2.
        self.assert_roots(roots(root(less(power("x", 2), 9)), root(less("x", 3))), [3, -2])

    def test_a_sum_of_logarithms_is_a_product_and_a_turn_too_many_is_dropped(self):
        # x³ − 3x = 1 has three real roots. At two of them both logarithms are of numbers below 0: their sum
        # is a turn past 0, and their difference is 0.
        three = [2 * sympy.cos(turn * sympy.pi / 9) for turn in (1, 5, 7)]
        self.assert_roots(roots(add(ln("x"), ln(less(power("x", 2), 3)))), three[:1])
        self.assert_roots(roots(less(ln("x"), ln(over(1, less(power("x", 2), 3))))), three)
        self.assert_roots(roots(add(ln("x"), ln(add("x", 3))), ln(10)), [2])
        self.assert_roots(roots(times(2, ln("x")), ln(4)), [2])
        self.assert_roots(roots(add(ln("x"), ln(less("x", 1))), times(UNIT, PI)), [(1 + sympy.sqrt(3) * sympy.I) / 2])
        self.assert_roots(roots(add(["log", "x"], ["log", add("x", 3)]), 1), [2])
        for left, right in ((over(ln(add("x", 1)), ln("x")), 1), (add(ln("x"), ln(over(1, "x"))), 1)):
            self.assertEqual(shown(left, right), (stands.NONE, False))

    def test_a_candidate_at_which_a_logarithm_is_of_0_is_dropped(self):
        self.assert_roots(roots(less(ln(less(power("x", 2), "x")), ln("x"))), [2])

    def test_where_one_rewrite_declines_the_next_is_tried(self):
        # No sum of logarithms, and a product of two that are.
        self.assert_roots(roots(power(ln("x"), 2), power(ln(add("x", 1)), 2)), [(sympy.sqrt(5) - 1) / 2])

    def test_a_count_of_turns_that_is_no_whole_number_is_not_decided(self):
        class At:
            digits = 60

            def __init__(self, turns):
                self.turns = turns

            def value(self, _):
                return 2 * sympy.pi * sympy.I * self.turns, False

            @staticmethod
            def number(value):
                return sympy.N(value, 60)

        step = rewrites.Logs([(1, None)], sympy.S.Zero)
        self.assertIs(step.keeps(At(sympy.S.Zero)), True)
        self.assertIs(step.keeps(At(sympy.Integer(-1))), False)
        self.assertIsNone(step.keeps(At(sympy.Rational(1, 2))))
        self.assertIsNone(step.keeps(At(1 + sympy.Rational(1, 10**9))))
        self.assertIsNone(step.keeps(At(sympy.I / 10**9)))

    def test_powers_of_e_are_powers_of_one(self):
        e_to = lambda inside: power(E, inside)  # noqa: E731 - a name for a shape
        self.assert_roots(roots(add(e_to(times(2, "x")), times(-3, e_to("x")), 2), real=True), [0, sympy.log(2)])
        self.assert_roots(roots(add(power(4, "x"), times(-3, power(2, "x")), 2), real=True), [0, 1])
        self.assert_roots(roots(power(2, add("x", 1)), power(3, "x"), real=True),
                          [sympy.log(2) / sympy.log(sympy.Rational(3, 2))])
        self.assert_roots(roots(times(power(2, "x"), power(3, "x")), 36, real=True), [2])
        self.assertEqual(shown(add(e_to(times(2, "x")), e_to("x")), 0), (stands.NONE, True))

    def test_roots_of_one_thing_are_powers_of_one_root(self):
        self.assert_roots(roots(add("x", times(-5, root("x")), 6)), [4, 9])
        self.assert_roots(roots(add(root("x"), root("x", 4)), 2), [1])
        self.assert_roots(roots(add(power("x", over(2, 3)), power("x", over(1, 3))), 2), [1, -8])

    def test_roots_taken_out_by_a_resultant_are_held_to_the_choice_that_is_typed(self):
        self.assert_roots(roots(less(root(add(times(2, "x"), 3)), root(add("x", 1))), 1), [-1, 3])
        self.assert_roots(roots(root(add("x", 4)), add("x", 4)), [-4, -3])
        self.assert_roots(roots(times("x", root(add("x", 1)))), [0, -1])
        # 3 solves x + 1 = (x − 5)², and is the root with the other square root.
        self.assert_roots(roots(root(add("x", 1)), less("x", 5)), [8])
        self.assertEqual(shown(add(root("x"), root(add("x", 1))), -1), (stands.NONE, False))
        self.assert_roots(roots(add(root("x", 3), root(add("x", 7), 3)), 3), [1])

    def test_choices_of_the_roots_that_give_one_polynomial_count_once(self):
        # x³ − 3x = 1 and x³ − 3x = −1 have three real roots each, which no formula writes: each is held
        # to the product of the roots as it is typed, which is the same with both roots the other way.
        one, other = ([2 * sympy.cos(turn * sympy.pi / 9) for turn in turns] for turns in ((1, 5, 7), (2, 4, 8)))
        less_3, from_3 = less(power("x", 2), 3), less(3, power("x", 2))
        self.assert_roots(roots(times(root("x"), root(less_3)), 1), one[:1])
        self.assert_roots(roots(times(root("x"), root(less_3)), -1), one[1:])
        self.assert_roots(roots(times(root("x"), root(from_3)), 1), other[:2])
        self.assert_roots(roots(root("x"), over(1, root(less_3))), one[:1])
        self.assert_roots(roots(times(root("x", 3), root(less_3, 3)), 1), one)

    def test_absolute_values_are_taken_by_cases_on_the_real_line(self):
        both = add(size(less("x", 1)), size(add("x", 1)))
        self.assert_roots(roots(size(less("x", 1)), times(2, "x"), real=True), [sympy.Rational(1, 3)])
        self.assert_roots(roots(both, 4, real=True), [2, -2])
        self.assertEqual(shown(both, 1), (stands.NONE, True))
        # 1, where x − 1 is 0, is a root of two cases, and is one by each.
        found = roots(less(power(size("x"), 2), size(less("x", 1))), 1, real=True)
        self.assertEqual(sorted(found), [-2, 1, 1])

    def test_functions_of_an_angle_are_powers_of_e_and_never_what_those_never_make(self):
        for left, right in ((["sec", "x"], 0), (less(power(["sec", "x"], 2), power(["tan", "x"], 2)), 2),
                            (["tan", "x"], UNIT), (over(["sin", "x"], ["cos", "x"]), UNIT), (["tanh", "x"], 1)):
            self.assertEqual(shown(left, right), (stands.NONE, False))
        self.assertEqual(shown(["tanh", "x"], 2), (stands.NONE, True))

    def test_what_factors_is_solved_factor_by_factor(self):
        self.assert_roots(roots(times("x", ln("x")), times(2, "x")), [sympy.exp(2)])
        self.assert_roots(roots(times(less(ln("x"), 1), less(root("x"), 3))), [sympy.E, 9])

    def test_a_quotient_is_0_only_where_it_has_a_value(self):
        for left, right in ((over(less("x", 4), less(root("x"), 2)), 4),
                            (over(less(root("x"), 2), less("x", 4)), over(1, 4))):
            self.assertEqual(shown(left, right), (stands.NONE, False))
