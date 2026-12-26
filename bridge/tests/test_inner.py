"""Solve's method (inner.py, rewrites.py): that it reads an equation as it was typed, that its candidates
hold every solution, and that each rewrite that can add settles a candidate by its own reason."""

import unittest

import sympy

from bridge import inner, limits, rewrites, rows, stands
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

    def test_what_the_method_has_no_way_with_is_declined(self):
        cubic = add(times(3, ln(less(["decimal", 25, 1], "x"))), ln(add(times(7, "x"), root(3))))
        for left, right in ((times("x", power(E, "x")), 1), (power("x", "x"), 2), (["gamma", "x"], 2),
                            (cubic, ln(root(3))), (power(add(ln("x"), 1), limits.MOST_CANDIDATES + 1), 2)):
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
        self.assertIsNone(step.keeps(At(1 + sympy.Rational(1, 10**15))))
        self.assertIsNone(step.keeps(At(sympy.I / 10**15)))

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
