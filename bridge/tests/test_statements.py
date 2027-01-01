"""What a statement of an expression in names comes to, written the shortest (decide.asks), and what several
say together. Each is held to the statement itself at values on both sides of every bound and on it: they
hold at the same ones. The values of each side are SymPy's decimals, and none is the bridge's."""

import unittest

import sympy

from bridge import decide, limits, rows
from bridge.decide import GE, GT, LE, LT, NE, Asked
from bridge.tests import patch

A, B = sympy.Symbol("a"), sympy.Symbol("b")
PI, E, I = sympy.pi, sympy.E, sympy.I
HALF, THIRD, QUARTER = (sympy.Rational(1, count) for count in (2, 3, 4))


def sympify(part):
    return part if isinstance(part, str) else sympy.sympify(part)


def root(inside, power=HALF):
    return sympy.Pow(inside, power)


def comes_to(expression, at):
    """The decimals of an expression at numbers for its names, or None where it has no value."""
    found = sympy.N(sympy.sympify(expression).xreplace(at), 40, chop=True)
    return None if found.has(sympy.nan, sympy.zoo, sympy.oo, -sympy.oo) else found


def is_met(one, at):
    """Whether a statement holds at numbers for its names, or None where it has no value there."""
    if isinstance(one.value, Asked):
        return is_met(Asked(one.value.bound, decide.MIRRORED[one.value.relation], one.value.value), at) \
            and is_met(Asked(one.value.bound, one.relation, one.bound), at)
    value, bound = comes_to(one.value, at), comes_to(one.bound, at)
    if value is None or bound is None:
        return None
    apart = value - bound
    if abs(apart) < 1e-25:
        return one.relation in (GE, LE)
    if one.relation == NE:
        return True
    return bool(apart.is_real) and (apart > 0) == (one.relation in (GE, GT))


def beside(*edges):
    """Each edge, and a little to each side of it, with numbers far from any."""
    return [edge + by for edge in edges for by in (0, sympy.Rational(1, 1000), -sympy.Rational(1, 1000))] + \
        [sympy.Integer(value) for value in (-20, -3, 0, 3, 20)] + [HALF, -HALF]


class StatementTests(unittest.TestCase):
    # A statement, what it comes to, and the values of a on its edges.
    ONE_NAME = (
        # Moved and divided, and turned round by what is below 0.
        ((A - 2, GE), [(A, GE, 2)], [2]), ((-2 * A, LE), [(A, GE, 0)], [0]), ((1 - 384 * A, GE), [(A, LE, sympy.Rational(1, 384))], None),
        ((A + 1, GT), [(A + 1, GT, 0)], [-1]), ((3 - A, NE), [(A, NE, 3)], [3]),
        # The number of a sum goes to the other side where the two there are one that is no longer.
        ((8 * A + 41, NE, sympy.Rational(64, 41)), [(A, NE, -sympy.Rational(1617, 328))], None),
        ((A - root(2) / 2, GT, root(2) / 2), [(A, GT, root(2))], [root(2)]), ((A - root(5), LT, PI), [(A - root(5), LT, PI)], None),
        # A root is where what is under it is not below 0, and a logarithm where that is above it.
        ((root(A), GE), [(A, GE, 0)], [0]), ((root(A), GT), [(A, GT, 0)], [0]), ((root(A), LE, 2), [(A, GE, 0), (A, LE, 4)], [0, 4]),
        ((root(A), GE, -1), [(A, GE, 0)], [0]), ((root(A), LT, -1), None, [0]), ((root(A), NE, -1), [], [0, 1]),
        ((1 / root(A), GT, 2), [(A, GT, 0), (A, LT, QUARTER)], [0, QUARTER]), ((1 / root(A), LT, 2), [(A, GT, QUARTER)], [QUARTER]),
        ((A ** sympy.Rational(3, 2), GT, 8), [(A, GT, 4)], [4]),
        ((sympy.log(A), GT, 1), [(A, GT, E)], [E]), ((sympy.log(A), LE, 1), [(A, GT, 0), (A, LE, E)], [0, E]),
        ((sympy.exp(A), GE, 3), [(A, GE, sympy.log(3))], [sympy.log(3)]), ((sympy.exp(A), GT, -1), [], [0]),
        # Even powers are never below 0, and odd ones rise.
        ((A ** 2, GT), [(A, NE, 0)], [0]), ((A ** 2, GE), [], [0]), ((A ** 2, LT), None, [0]),
        ((A ** 2, LE, 9), [(A, GE, -3), (A, LE, 3)], [-3, 3]), ((A ** 3, LT, -8), [(A, LT, -2)], [-2]),
        ((A ** 2 + 1, GT), [], [0]), ((A ** 2 - 2 * A + 1, GT), [(A, NE, 1)], [1]), ((A ** 2 - 1, NE), [(A ** 2, NE, 1)], [-1, 1]),
        ((A ** -2, GE, -3), [(A, NE, 0)], [0]), ((A ** 2, GT, -3), [], [0]), ((A ** 2, NE, -3), [], [0]), ((A ** -2, LE, -3), None, [0]),
        # A quotient of two sums, between the numbers at which each is 0.
        (((1 + A) / (1 - A), GT), [(A, GT, -1), (A, LT, 1)], [-1, 1]), ((-A / (A + 2), GT), [(A, GT, -2), (A, LT, 0)], None),
        ((1 / A, GT), [(A, GT, 0)], [0]),
        ((rows.odd_root((A - 2) ** 3, sympy.Integer(3)) - A, NE), [], [2]),
        ((rows.odd_root((A - 2) ** 3, sympy.Integer(3)), GT), [(A, GT, 2)], [2]), ((rows.OddRoot(A, sympy.Integer(3)), LT, 2), [(A, LT, 8)], [8]),
        # P + k·√Q, by P² − k²Q.
        ((A + root(A ** 2 + 1), GT), [], [0]), ((A - root(A ** 2 + 1), GT), None, [0]), ((A - root(A ** 2 - 1), GT), [(A, GE, 1)], [1, -1]),
        ((A + root(A ** 2 - 1), GT), [(A, GE, 1)], [1, -1]), ((1 - root(1 - A), GT), [(A, LE, 1), (A, GT, 0)], [0, 1]),
        ((1 - root(A), GE), [(A, GE, 0), (A, LE, 1)], [0, 1]), ((1 - root(A), NE), [(A, NE, 1)], [1]), ((1 + root(A), NE), [], [1, 0]),
        ((I + root(A), NE), [], [-1]), ((I - root(A), NE), [(A + 1, NE, 0)], [-1]),
        (((root(1 - A) - 1) / A, GT), None, [0, 1]),
        ((A + root(A ** 2 - 1), GE, 1), [(A, GE, 1)], [1, -1]),
        ((A - root(A ** 2 - 1), GE, 1), [(A, LE, 1), (A, GE, 1), (A ** 2, GE, 1)], [1, -1]),
        # Two roots, one always larger.
        ((root(A) - root(A - 1), GT), [(A, GE, 0), (A, GE, 1)], [0, 1]), ((root(A - 1) - root(A), GT), None, [0, 1]),
        # What rises throughout is undone, and is never past its own bound.
        ((sympy.sinh(A), GT, 3), [(A, GT, sympy.asinh(3))], [sympy.asinh(3)]), ((sympy.tanh(A), LT, 1), [], [0]),
        ((sympy.tanh(A), GT, 2), None, [0]), ((sympy.Abs(A), GT), [(A, NE, 0)], [0]),
        # A real name times i is real only where it is 0.
        ((I * A, GT), None, [0]), ((I * A, NE), [(A, NE, 0)], [0]),
        # Parts that are each on one side of 0, or 0, and one that is past it.
        ((A ** 2 + sympy.log((root(sympy.exp(2 * A) + 25) + sympy.exp(A)) / 5), GE), [], [0]),
        ((A ** 2 + sympy.log(sympy.exp(A) + 1), GT), [], [0]), ((A ** 2 + sympy.log(sympy.exp(A) + 1), LE), None, [0]),
        ((A ** 2 + sympy.log(A ** 2 + 1), LT), None, [0]), ((A ** 2 + sympy.log(A ** 2 + 1), GE), [], [0]),
        # What is 0 nowhere times the same sum with its root taken as less itself.
        ((A - 1 + 1 / A - root(A ** 4 - 2 * A ** 3 + 3 * A ** 2 - 6 * A + 1) / A, NE), [], [0, 1]),
        ((root(A) - root(36 * root(A) + A + 12), NE), [], [0, 1]),
        # The same of a function of the name, which is seen to be 0 with the one root and not with the other.
        ((sympy.sin(A) - root(sympy.sin(A) ** 2 + 36 * sympy.sin(A) + 12), NE), [], [0]),
        ((sympy.sin(A) + root(sympy.sin(A) ** 2 + 36 * sympy.sin(A) + 12), NE), [(sympy.sin(A), NE, -THIRD)], [-sympy.asin(THIRD)]),
        # e to what is real wherever it has a value is above 0 there.
        ((sympy.exp(2 / sympy.Abs(A)), GE), [], [1]), ((sympy.exp(2 / sympy.Abs(A)), NE), [], [1]),
        ((sympy.exp(2 / sympy.Abs(A)), LT), None, [1]), ((sympy.exp(2 / sympy.Abs(A)), LE, -1), None, [1]),
        # What is not to be a number that a function has at one place, or an absolute value at two.
        ((sympy.acosh(A), NE), [(A, NE, 1)], [1]), ((sympy.acosh(sympy.cosh(1 / A ** 3)), NE), [], [1]),
        ((sympy.cosh(A), NE, 1), [(A, NE, 0)], [0]), ((sympy.Abs(sympy.tanh(A)), NE, 1), [], [0]),
        ((sympy.Abs(A), NE, 2), [(A, NE, 2), (A, NE, -2)], [-2, 2]),
        # A quotient that is not to be a number, where that is less to say.
        (((A + 3) / (A - 3), NE, 1), [], [-3, 0]), (((A + 2) / (2 - A), NE, 1), [(A, NE, 0)], [0, -2]),
        # What is above 0 comes out of a logarithm.
        ((A + sympy.log(3 * sympy.exp(-3 * A)), NE), [(A, NE, sympy.log(3) / 2)], [sympy.log(3) / 2]),
        ((A + sympy.log(-A * sympy.exp(-A)), GT), [(A, LT, -1)], [-1, 0]),
        # Any number above 0 to a real power is above 0, and e to the power times its logarithm.
        ((2 ** (1 / A), NE), [], [1]), ((sympy.pi ** (-A), LT), None, [1]), ((THIRD ** A, GE, 9), [(A, LE, -sympy.log(9) / sympy.log(3))], [-2]),
        ((2 ** A, GT, 3), [(A, GT, sympy.log(3) / sympy.log(2))], [sympy.log(3) / sympy.log(2)]),
        ((3 * A + sympy.log(3 * 2 ** (-A)), NE), [(A, NE, -sympy.log(3) / (3 - sympy.log(2)))], [-sympy.log(3) / (3 - sympy.log(2))]),
        # A quotient beside a bound, by the sign of what it divides by: one of the two is never, or both are.
        (((1 + root(A ** 2 + 1)) / A, GE, 1), [(A, GT, 0)], [1, -1]), (((1 - root(A ** 2 + 1)) / A, GE, 1), None, [1, -1]),
        (((1 + root(A ** 2 + 1)) / A, LE, 1), [(A, LT, 0)], [1, -1]), (((1 + root(A ** 2 + 1)) / A, GE, -1), [(A, GT, 0)], [1, -1]),
        # The factors of a sum with numbers in it that are no fractions, and one that has none.
        (((A + sympy.pi) ** 2 - 6 * (A + sympy.pi), NE), [(A, NE, 6 - sympy.pi), (A + sympy.pi, NE, 0)], [-sympy.pi, 6 - sympy.pi]),
        ((sympy.expand((A - sympy.log(3)) * (A + sympy.pi)), NE), [(A, NE, sympy.log(3)), (A + sympy.pi, NE, 0)], [sympy.log(3), -sympy.pi]),
        ((A ** 2 + sympy.pi * A + 5, NE), [], [0]),
        # The factors of what is a polynomial in e to a power.
        ((A * sympy.exp(A) - A + sympy.exp(A) - 1, NE), [(A, NE, 0), (A + 1, NE, 0)], [-1, 0]),
        # A number that is not real times the name, and a number: it is 0 at a real value of the name or at none.
        ((sympy.expand((2 + I) * (A + 3)), NE), [(A + 3, NE, 0)], [-3]), ((A + I * A + 1, NE), [], [-1, -HALF]),
    )

    def test_a_statement_comes_to_shorter_ones_that_hold_at_the_same_values(self):
        for one, expected, edges in self.ONE_NAME:
            with self.subTest(one=one):
                found = decide.asks(*map(sympify, one))
                # Of a statement SymPy writes its own way what it says is held below, and not its form.
                if expected is None:
                    self.assertIsNone(found)
                else:
                    self.assertEqual(set(found), {Asked(value, relation, sympy.sympify(bound)) for value, relation, bound in expected})
                for value in beside(*(edges if edges is not None else [each[2] for each in expected])):
                    said = None if found is None else [is_met(each, {A: value}) for each in found]
                    whole = is_met(Asked(*map(sympify, one)), {A: value})
                    if whole is not None and None not in (said or []):
                        self.assertEqual(whole, said is not None and all(said), (one, value, found))

    def test_a_statement_of_two_names_holds_at_the_same_values_as_what_it_comes_to(self):
        values = [sympy.Integer(value) for value in (-7, -2, -1, 0, 1, 2, 7)] + [THIRD, -THIRD]
        for one in ((A / B, GT), (A * B, NE), (-A / B, GE), (B ** 2 - A, GT), (A * B ** 2, GT), (A * root(B), GT), (A * root(B), GE),
                    (A - root(A ** 2 + B ** 2), LE), (A + root(B), GT), (root(A + B) - 1, GE), (sympy.log(A / B), LE), (A ** 2 * B ** 3, LT),
                    (A + root(A ** 2 - B), GT), (-A - root(A ** 2 - 4 * B), GT), (sympy.exp(A) * B, GT), (A ** 2 / B, GE),
                    (sympy.exp(A) * sympy.exp(sympy.exp(B)), NE, 1), (sympy.exp(A) * sympy.exp(B), LE, 1),
                    # √(a² + 1) is a real name of its own in what is beside it.
                    (B - root(A ** 2 + 1) + root((B - root(A ** 2 + 1)) ** 2 + 1), GT),
                    (root(A + B) - root(A + B - 1), GT), (B - root(A), NE), (sympy.exp(A - B), GT, 1)):
            found = decide.asks(*map(sympify, one))
            for first in values:
                for second in values:
                    at = {A: first, B: second}
                    whole, said = is_met(Asked(*map(sympify, one)), at), [is_met(each, at) for each in found]
                    if whole is not None and None not in said:
                        self.assertEqual(whole, all(said), (one, at, found))

    def test_a_side_that_turns_on_a_number_that_is_not_decided_is_not_shown(self):
        value = root(A) + PI - 3
        self.assertTrue(decide.is_never_below_0(value))
        decide.forget()
        with patch.attribute(decide, "side", lambda number: None):
            with self.assertRaises(rows.Declined):
                decide.asks(value, LT)
            self.assertIsNone(decide.always(value, LT))
        decide.forget()

    def test_a_statement_that_no_rule_shortens_is_left_as_it_is(self):
        for one in (Asked(A ** 2, GT, sympy.Integer(4)), Asked(A + B, GT), Asked(sympy.sin(A), GT), Asked(A ** 2 - 3 * A + 1, GE)):
            self.assertEqual(decide.asks(*one), [one])

    def test_where_an_expression_is_real_is_said_of_its_names(self):
        for part, expected in ((root(A), [(A, GE)]), (sympy.log(A), [(A, GT)]), (root(A) + A, [(A, GE)]), (A / (B + 1), []),
                               (sympy.exp(A), []), (sympy.log(A ** 2 + 1), []), (sympy.asinh(A), []), (sympy.log(-A ** 2), None),
                               (sympy.asin(A), [(A, GE, -1), (A, LE, 1)])):
            found = decide.real_where(part)
            self.assertEqual(found, expected and [Asked(*each) for each in expected], part)
        self.assertEqual(decide.real_where(sympy.log(A), known={Asked(A, GT)}), [])
        # A sum of two that are each not real may be real, and a product too.
        for part in (sympy.log(A) + root(B), root(A) * root(B), sympy.gamma(A)):
            self.assertTrue(decide.is_unsaid(decide.real_where(part)), part)
        self.assertTrue(decide.is_real_valued(A * B + 1))
        self.assertFalse(decide.is_real_valued(root(A)))

    def test_which_side_of_0_a_value_is_always_on_is_so_at_every_value_of_its_names(self):
        wave = sympy.sin(A)
        shown = ((A ** 2 + A + 1, (True, True, False, False)), (-A ** 4 - A ** 2 - 1, (False, False, True, True)),
                 (A ** 2 + A * B + B ** 2 + 1, (True, True, False, False)), (A ** 2, (True, None, None, False)),
                 (-(A - B) ** 2 / (A ** 2 + 1), (None, False, None, None)), (root(A), (None, None, None, False)),
                 (A ** 4 + A + 1, (True, True, False, False)), (wave ** 2 - 2 * wave + 1, (None, None, None, False)),
                 (A ** 2 - B, (None,) * 4), (A ** 3 - 1, (None,) * 4), (sympy.cos(sympy.log(A)) - 1, (None,) * 4),
                 (wave * B, (None,) * 4), (PI - 3, (True, True, False, False)), (I, (False,) * 4))
        values = [sympy.Integer(value) for value in (-9, -2, -1, 0, 1, 2, 9)] + [THIRD, -THIRD, HALF]
        for value, expected in shown:
            found = tuple(decide.always(value, relation) for relation in (GE, GT, LE, LT))
            for one, relation in zip(found, (GE, GT, LE, LT), strict=True):
                with self.subTest(value, relation=relation):
                    held = [is_met(Asked(value, relation), {A: first, B: second}) for first in values for second in values]
                    self.assertTrue(one is None or all(each in (one, None) for each in held))
            with self.subTest(value):
                self.assertEqual([one for one, asked in zip(found, expected, strict=True) if asked is not None],
                                 [asked for asked in expected if asked is not None])
                self.assertEqual(decide.is_never_below_0(value), expected[3] is False)


class TogetherTests(unittest.TestCase):
    def joined(self, *those):
        found = decide.joined([Asked(value, relation, sympy.sympify(bound)) for value, relation, bound in those])
        return found and [((tuple(one.value)[:2] + (one.value.bound,)) if isinstance(one.value, Asked) else one.value, one.relation, one.bound)
                          for one in found]

    def test_two_bounds_of_one_thing_are_one_statement(self):
        self.assertEqual(self.joined((A, GE, 0), (A, LT, 1)), [((0, LE, A), LT, 1)])
        self.assertEqual(self.joined((A, LE, PI / 2), (A, GE, -PI / 2)), [((-PI / 2, LE, A), LE, PI / 2)])
        # Of a number less the thing, and of the thing with a number beside it.
        self.assertEqual(self.joined((3 - A - B, GT, 0), (A + B, GT, 1)), [((1, LT, A + B), LT, 3)])
        self.assertEqual(self.joined((A + B, GT, 0), (A + B, LE, 1)), [((0, LT, A + B), LE, 1)])

    def test_a_statement_that_follows_from_the_others_goes(self):
        self.assertEqual(self.joined((A, GE, 0), (A, GE, 1)), [(A, GE, 1)])
        self.assertEqual(self.joined((A, GT, 0), (B, GT, 0), (A + B, GT, 0)), [(A, GT, 0), (B, GT, 0)])
        self.assertEqual(self.joined((A, GT, 0), (A, NE, 0)), [(A, GT, 0)])
        self.assertEqual(self.joined((A / B, GT, 0), (A, NE, 0)), [(A / B, GT, 0)])
        # Not to be 0 is the same of a − b and of b − a, and not of a + b.
        self.assertEqual(self.joined((B - A, NE, 0), (A - B, NE, 0)), [(B - A, NE, 0)])
        self.assertEqual(self.joined((A, NE, 1), (-A, NE, -1)), [(A, NE, 1)])
        self.assertEqual(self.joined((B - A, NE, 0), (A + B, NE, 0)), [(B - A, NE, 0), (A + B, NE, 0)])
        self.assertEqual(self.joined((A, NE, 1), (-A, NE, 1)), [(A, NE, 1), (-A, NE, 1)])
        # Not to be 0 and not below it is to be above it.
        self.assertEqual(self.joined((A, GE, 0), (A, NE, 0)), [(A, GT, 0)])
        # What a bound is not met at is ruled out by it, and what it is met at is not.
        self.assertEqual(self.joined((A ** 2, GE, 1), (A, NE, 0)), [(A ** 2, GE, 1)])
        self.assertEqual(self.joined((A ** 2, GE, 1), (A, NE, 1)), [(A ** 2, GE, 1), (A, NE, 1)])
        # a ≥ 0 does not show a > 0, nor that a is not 1.
        self.assertEqual(self.joined((A, GE, 0), (A, NE, 1)), [(A, GE, 0), (A, NE, 1)])

    def test_what_never_holds_together_is_not_joined(self):
        for those in (((A, GT, 1), (A, LT, 1)), ((A, GE, 2), (A, LE, 1)), ((A, GT, 1), (A, LE, 1)),
                      ((A + root(A ** 2 + B ** 2), GT, 0), (A - root(A ** 2 + B ** 2), GT, 0))):
            self.assertTrue(decide.is_never([Asked(value, relation, sympy.sympify(bound)) for value, relation, bound in those]), those)
            self.assertIsNone(self.joined(*those), those)
        self.assertFalse(decide.is_never([Asked(A, GE, sympy.S.One), Asked(A, LE, sympy.S.One)]))
        # At the one value 1 is no chain.
        self.assertIsNone(self.joined((A, GE, 1), (A, LE, 1)))

    def test_one_of_two_lists_holds_whatever_the_names_are_where_they_are_both_sides_of_a_bound(self):
        above, below = [Asked(A, GE)], [Asked(A, LE)]
        self.assertTrue(decide.is_one_shown(above, below))
        self.assertTrue(decide.is_one_shown(above, [Asked(A, LT)]))
        self.assertFalse(decide.is_one_shown([Asked(A, GT)], [Asked(A, LT)]))
        self.assertFalse(decide.is_one_shown(above, [Asked(A, LE, -sympy.S.One)]))
        self.assertFalse(decide.is_one_shown(above + [Asked(B, GE)], below))

    def test_a_part_that_another_statement_shows_to_be_real_is_taken_as_a_name(self):
        # Where a is above 0, ln a is any real number, and ln a − √((ln a)² + 1) is below 0.
        less = sympy.log(A) - root(sympy.log(A) ** 2 + 1)
        self.assertIsNone(decide.settled([Asked(A, GT), Asked(less, GT)]))
        self.assertEqual(decide.settled([Asked(A, GT), Asked(-less, GT)]), [Asked(A, GT)])
        self.assertEqual(decide.settled([Asked(less, GT)]), [Asked(less, GT)])
        # √((a + b)²) is a + b where that is not below 0, and is left where nothing says so.
        whole = Asked(root(sympy.Pow(A + B, 2, evaluate=False)) - A, NE)
        self.assertEqual(decide.settled([Asked(A + B, GE), whole]), [Asked(A + B, GE), Asked(B, NE)])
        self.assertEqual(decide.settled([Asked(A + B, GT, sympy.S.NegativeOne), whole])[1:], [whole])

    def test_what_is_past_a_bound_is_real_and_is_shown_so_by_itself(self):
        # Where √a is real it is not below 0, and so (√a + a)/a is not either.
        self.assertIsNone(decide.settled([Asked((root(A) + A) / A, LT)]))
        found = decide.settled([Asked((root(A) - A) / A, GT)])
        for value in beside(0, 1):
            whole = is_met(Asked((root(A) - A) / A, GT), {A: value})
            if whole is not None:
                self.assertEqual(whole, all(is_met(one, {A: value}) for one in found), (value, found))

    def test_a_function_of_what_is_long_and_not_shown_to_be_real_is_not_built(self):
        long = (B - root(A) - A ** 2 * B + 3 * A * B ** 3) ** 2
        for part, is_long in ((sympy.sinh(long, evaluate=False), True), (sympy.exp(long), False), (sympy.sinh(root(A)), False),
                              (sympy.tanh(2 * sympy.log(long, evaluate=False), evaluate=False), False), (sympy.sinh(long.xreplace({root(A): sympy.S.One})), False)):
            self.assertEqual(decide.is_long_to_build(part), is_long, part)
        self.assertTrue(decide.is_long_to_build(sympy.sinh(long.xreplace({root(A): sympy.S.One})), True))
        self.assertIsNone(decide.holds(Asked(sympy.sinh(long, evaluate=False) ** 2 + 1, NE)))

    def test_the_degree_is_that_multiplied_out_and_of_a_root_that_of_the_root(self):
        for part, count in ((A ** 3 * B, 4), ((A ** 2 + B) ** 5, 10), (root(A ** 12 + B), 6), (root(A ** 40 + B), 40), (sympy.sin(A ** 7), 7), (sympy.S.One, 0)):
            self.assertEqual(decide.degree(part), count, part)

    def test_too_many_to_compare_are_not_joined(self):
        many = [Asked(sympy.Symbol("a%d" % place), GT) for place in range(limits.MOST_JOINED + 1)]
        self.assertIsNone(decide.joined(many))
        self.assertEqual(decide.joined(many[:3]), many[:3])
