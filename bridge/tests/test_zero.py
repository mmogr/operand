"""Whether a sum of roots is 0: that those that are, are shown to be, that none
that is only near 0 is, and that none is given to SymPy to search for."""

import json
import unittest

import sympy

from bridge import searches, zero
from bridge.tests import replies

from . import patch, test_meets
from .test_bounds import Chance
from .test_points import marks, request, root


def under(whole, index):
    return sympy.root(sympy.sympify(whole), index)


def drawn(chance, depth=2):
    """A number of roots, sums, products and quotients, above 0."""
    if depth == 0:
        return sympy.Rational(chance.randint(1, 40), chance.choice([1, 1, 2, 7]))
    first, second = drawn(chance, depth - 1), drawn(chance, depth - 1)
    return chance.choice([
        lambda: first + second, lambda: first * second, lambda: first / second,
        lambda: under(first, chance.choice([2, 3, 5])) + second])()


def searched(number, *_, **__):
    raise AssertionError("SymPy searched for the polynomial of %s" % number)


class ZeroTests(unittest.TestCase):
    def test_sums_of_roots_that_are_0_are_shown_to_be(self):
        part = under(7, 2) + under(3, 3)
        for number in (
            under(5 + 2 * under(6, 2), 2) - under(2, 2) - under(3, 2),
            under(7 + 5 * under(2, 2), 3) - 1 - under(2, 2),
            under(under(5, 2) + 2, 3) - under(under(5, 2) - 2, 3) - 1,
            1 / (under(2, 3) - 1) - 1 - under(2, 3) - under(4, 3),
            under(sympy.expand(part ** 7), 7) - part,
            under(3, 2) / 3 - 1 / sympy.sqrt(3, evaluate=False),
        ):
            self.assertTrue(zero.is_shown(sympy.sympify(number)), number)

    def test_one_that_is_only_near_0_is_not(self):
        least = under(5 + 2 * under(6, 2), 2) - under(2, 2) - under(3, 2)
        for number in (
            least + sympy.Rational(1, 10 ** 200), least - sympy.Rational(1, 10 ** 30),
            under(2, 2) - sympy.floor(under(2, 2) * 10 ** 200) / sympy.Integer(10) ** 200,
            under(10 ** 60 + 1, 2) - 10 ** 30, sympy.Integer(1), under(2, 7),
        ):
            self.assertFalse(zero.is_shown(number), number)

    def test_no_number_drawn_at_random_is_nearer_to_0_than_is_said(self):
        chance, held = Chance(292), 0
        for _ in range(300):
            first, second = drawn(chance), drawn(chance)
            near = sympy.Rational(str(sympy.N(first / second, chance.choice([3, 8, 20]))))
            for number in (first - second, first - second * near):
                size = abs(sympy.N(number, 10, maxn=1_300))
                if size < sympy.Rational(1, 10 ** 1_250):
                    continue
                self.assertFalse(zero.is_shown(number), number)
                if zero.bits(number) <= zero.MOST_BITS:
                    self.assertGreater(size, sympy.Rational(1, 2 ** int(zero.bits(number) + 1)), number)
                    held += 1
            # (a + b)(a − b) as it is written and taken out of its brackets.
            same = sympy.expand((first + second) * (first - second)) - first ** 2 + second ** 2
            if zero.bits(same) <= zero.MOST_BITS:
                self.assertTrue(zero.is_shown(same), same)
        self.assertGreater(held, 400)

    def test_what_is_not_of_roots_alone_or_takes_too_many_digits_is_not_shown(self):
        whole = under(2, 2) + under(3, 3) + under(5, 5) + under(7, 7) + under(11, 11)
        for number in (sympy.sin(1) ** 2 + sympy.cos(1) ** 2 - 1, (sympy.pi + 1) ** 2 - sympy.pi ** 2 - 2 * sympy.pi - 1,
                       sympy.expand(whole ** 2) - whole ** 2):
            self.assertFalse(zero.is_shown(number), number)

    def test_a_function_of_a_number_not_told_from_1_is_still_worked_out(self):
        # At 0 it is e^(−1), and that what is with the −1 is 0 takes more
        # digits than there may be.
        sixth, fifteenth = ["root", 6, 5], ["root", 15, 5]
        over = ["add", *[["mul", ["pow", sixth, 4 - power], ["pow", fifteenth, power]] for power in range(5)]]
        curve = ["exp", ["add", 1, ["div", 1, ["add", sixth, ["mul", -1, fifteenth]]], ["div", over, 9],
                         ["pow", "x", 2], -2]]
        self.assertEqual([mark[:2] for mark in marks(curve, [[-0.4, 0.6]])], [("minimum", "0")])

    def test_a_number_not_told_from_1_is_not_taken_for_it(self):
        # 1 and √5 in 10^110 of 1, written so that rounding does not tell it
        # from 1: its logarithm is not 0.
        nothing = [["sqrt", ["add", 5, ["mul", 2, ["sqrt", 6]]]], ["mul", -1, ["sqrt", 2]], ["mul", -1, ["sqrt", 3]]]
        over = ["div", ["sqrt", 5], ["pow", 10, 110]]
        self.assertEqual([mark[:2] for mark in marks(["add", ["pow", "x", 2], ["ln", ["add", 1, *nothing]]], [[-0.4, 0.6]])],
                         [("root+minimum", "0")])
        self.assertEqual(marks(["add", ["pow", "x", 2], ["ln", ["add", 1, over, *nothing]]], [[-0.4, 0.6]]), [])

    def test_a_plain_request_never_searches_whatever_order_sympy_asks_in(self):
        part = ["add", "x", ["mul", -1, ["sqrt", 7]]]
        first, second = ["root", ["div", 1, part], 7], ["mul", -1, ["div", 1, ["root", part, 7]]]
        one, pi = ["add", 1, first, second], ["constant", "pi"]
        with patch.attribute(searches, "SYMPYS", searched):
            for seed in range(6):
                # SymPy shuffles what it asks first, once for each process.
                sympy.core.random._assumptions_rng.seed(seed)
                sympy.core.cache.clear_cache()
                for structure in (
                    ["add", first, second], ["add", ["pow", one, 2], -1], ["add", ["div", 1, one], -1],
                    ["add", ["sqrt", one], -1], ["sin", ["mul", pi, one]], ["ln", one], ["atan", ["add", -3, one, one]],
                    ["sin", ["add", pi, ["mul", pi, first], ["mul", pi, second]]], ["pow", one, one],
                ):
                    reply = json.loads(replies.reply(request(structure, [[-5.0, 5.0]])))
                    self.assertEqual(reply["looked"], 1, (structure, seed))

    def test_a_plain_request_for_where_two_curves_meet_never_searches(self):
        part = ["add", "x", ["mul", -1, ["sqrt", 7]]]
        first, second = ["root", ["div", 1, part], 7], ["mul", -1, ["div", 1, ["root", part, 7]]]
        one, pi = ["add", 1, first, second], ["constant", "pi"]
        with patch.attribute(searches, "SYMPYS", searched):
            for seed in range(6):
                sympy.core.random._assumptions_rng.seed(seed)
                sympy.core.cache.clear_cache()
                for curve, other in (
                    (["sin", ["mul", pi, one]], ["add", 1, "x"]), (["ln", one], ["add", 1, "x"]),
                    (["cos", ["mul", pi, one]], "x"), (["tan", ["mul", pi, one]], ["pow", one, 2]),
                ):
                    reply = json.loads(replies.reply(test_meets.request(curve, other, [[-5.0, 5.0]])))
                    self.assertEqual(reply["looked"], 1, (curve, other, seed))

    def test_a_sign_that_was_not_looked_for_is_looked_for_by_the_next_request_that_may(self):
        number = 1 + under(5 + 2 * under(6, 2), 2) - under(2, 2) - under(3, 2)
        self.assertTrue(number.is_odd)
        sympy.core.cache.clear_cache()
        searches.refuse()
        number = 1 + under(5 + 2 * under(6, 2), 2) - under(2, 2) - under(3, 2)
        self.assertIsNone(number.is_odd)
        # The request was stopped here, and never let the search run again.
        replies.reply(b"")
        again = 1 + under(5 + 2 * under(6, 2), 2) - under(2, 2) - under(3, 2)
        self.assertTrue(again.is_odd)

    def test_a_point_that_rests_on_a_sum_of_roots_being_0_is_marked(self):
        # √(x + 2√6) is √2 + √3 at 5, and ∛(x + 5√2) is 1 + √2 at 7.
        half = ["add", ["sqrt", ["add", "x", ["mul", 2, ["sqrt", 6]]]], ["mul", -1, ["sqrt", 2]], ["mul", -1, ["sqrt", 3]]]
        third = ["add", ["root", ["add", "x", ["mul", 5, ["sqrt", 2]]], 3], -1, ["mul", -1, ["sqrt", 2]]]
        for structure, across in ((half, "5"), (third, "7")):
            places = [[float(across) - 0.7, float(across) + 0.6]]
            self.assertEqual(marks(structure, places), [root(across)])
            for touching in (["pow", structure, 2], ["abs", structure]):
                self.assertEqual(marks(touching, places), [("root+minimum", across, "0")])

    def test_random_requests_never_search(self):
        chance, x = Chance(293), "x"
        numbers = [2, -3, ["div", 5, 3], ["sqrt", 2], ["root", 3, 3], ["sqrt", ["add", 2, ["sqrt", 3]]]]
        with patch.attribute(searches, "SYMPYS", searched):
            with self.assertRaises(AssertionError):
                (under(5 + 2 * under(6, 2), 2) - under(2, 2) - under(3, 2)).is_zero
            for _ in range(50):
                part = ["add", ["mul", chance.choice([1, 2, ["sqrt", 3]]), x], chance.choice(numbers)]
                other, index = ["add", x, chance.choice(numbers)], chance.choice([2, 3, 5])
                none = chance.choice([
                    ["add", ["root", ["div", 1, part], index], ["mul", -1, ["div", 1, ["root", part, index]]]],
                    ["add", ["root", ["pow", part, index], index], ["mul", -1, part]],
                    ["add", ["mul", ["root", part, index], ["root", other, index]],
                     ["mul", -1, ["root", ["mul", part, other], index]]]])
                one = ["add", 1, none]
                whole = chance.choice([
                    none, ["sqrt", none], ["root", none, 3], ["abs", none], ["asin", one], ["acos", one], ["acosh", one],
                    ["ln", one], ["atanh", one], ["pow", one, x], ["div", 1, none], ["exp", none], ["mul", other, none]])
                self.assertIn("looked", json.loads(replies.reply(request(whole, [[-5.0, 5.0]]))), whole)


if __name__ == "__main__":
    unittest.main()
