"""The other form of solutions, one or a list: each that is a number and not
rational with its decimal, every other as it was sent, and none for what has
no solution to round."""

import json
import unittest

import bridge
from bridge.tests import replies
from bridge.tests.test_forms import alone, forms

ROOT = ["sqrt", 2]
ROOT_2 = ["decimal", 141421356237309504880168872421, 29]
MINUS_ROOT_2 = ["decimal", -141421356237309504880168872421, 29]
I = ["constant", "i"]


def spelt(structure):
    return json.dumps(structure, separators=(",", ":"), ensure_ascii=False)


def given(*values):
    """The structure of the solutions `values` of x."""
    found = [["eq", "x", value] for value in values]
    return ["list"] + found if len(found) > 1 else found[0]


def solved(equation):
    """The first form of what solve gives for `equation` in x."""
    reply = replies.reply(('{"version":6,"operation":"solve","expression":%s,"arguments":["x"]}'
                          % spelt(equation)).encode("utf-8"))
    return json.loads(reply)["forms"][0]["expression"]


class SolutionsTests(unittest.TestCase):
    def assert_second(self, first, second):
        """That the forms of `first` are itself, as sent, and `second`."""
        self.assertEqual(json.loads(forms(spelt(first)))["forms"], [
            {"expression": first, "approximate": False}, {"expression": second, "approximate": True}])

    def assert_alone(self, first):
        self.assertEqual(forms(spelt(first)), alone(spelt(first)))

    def test_each_that_is_not_rational_has_its_decimal_and_the_others_stay_as_they_are(self):
        square = ["pow", "x", 2]
        for equation, first, second in (
                (["eq", square, 2], given(["mul", -1, ROOT], ROOT), given(MINUS_ROOT_2, ROOT_2)),
                (["eq", ["add", ["pow", "x", 3], ["mul", -2, "x"]], 0],
                 given(["mul", -1, ROOT], 0, ROOT), given(MINUS_ROOT_2, 0, ROOT_2)),
                (["eq", ["mul", ["add", square, -2], ["add", "x", ["mul", -1, "a"]]], 0],
                 given(["mul", -1, ROOT], ROOT, "a"), given(MINUS_ROOT_2, ROOT_2, "a")),
                (["eq", square, -2],
                 given(["mul", -1, ROOT, I], ["mul", ROOT, I]),
                 given(["mul", MINUS_ROOT_2, I], ["mul", ROOT_2, I])),
                (["eq", ["mul", 2, "x"], ["constant", "pi"]], given(["div", ["constant", "pi"], 2]),
                 given(["decimal", 157079632679489661923132169164, 29]))):
            with self.subTest(spelt(equation)):
                self.assertEqual(solved(equation), first)
                self.assert_second(first, second)

    def test_solutions_with_none_to_round_are_given_alone(self):
        for values in ((2,), (["div", 1, 2], -3), (["mul", -1, ["sqrt", "a"]], ["sqrt", "a"]), ("a",),
                       # No digit of a number whose two parts are rational is rounded.
                       (["mul", -1, I], I), (["add", 1, ["mul", 2, I]],), (["div", ["add", 1, I], 3],),
                       (["div", ["mul", ["add", 1, I], ["add", 2, I]], 5],),
                       (["div", ["add", 1, I], ["add", 2, ["mul", -1, I]]],),
                       (["mul", ["add", ROOT, I], ["add", ROOT, ["mul", -1, I]]],),
                       (["constant", "infinity"],), (["matrix", [ROOT, 1]],)):
            with self.subTest(values):
                self.assert_alone(given(*values))

    def test_a_solution_of_a_linear_equation_over_the_complex_numbers_stays_exact(self):
        def number(real, imaginary):
            return ["add", real, ["mul", imaginary, I]]
        for factor, right in ((number(2, -1), number(1, 1)), (number(1, 2), number(3, 1)), (["mul", 2, I], number(1, 1)),
                              (number(2, 1), I), (number(1, -3), number(2, 5))):
            with self.subTest(factor=factor, right=right):
                self.assert_alone(solved(["eq", ["mul", factor, "x"], right]))

    def test_a_decimal_as_typed_beside_one_that_is_rounded_is_written_as_the_fraction_it_is(self):
        typed = ["decimal", 25, 2]
        self.assert_second(given(typed, ROOT), given(["div", 1, 4], ROOT_2))
        self.assert_alone(given(typed))

    def test_a_family_and_a_solution_beside_one_are_given_alone(self):
        whole = ["whole-number", 1]
        family = ["mul", whole, ["constant", "pi"]]
        for first in (given(family), given(ROOT, family), ["where", given(family), ["ne", whole, 0]],
                      given(["mul", ["free", 1], ROOT])):
            with self.subTest(first):
                self.assertEqual(json.loads(bridge.reply(('{"version":6,"forms":%s}' % spelt(first)).encode())), {
                    "version": 6, "cases": [{"checked": "no", "forms": [{"expression": first, "approximate": False}]}]})
        # Past what an answer is there is none.
        self.assertEqual(forms(spelt(given(["mul", ["whole-number", 2], ROOT]))),
                         b'{"version":6,"failed":"could-not-do-this"}')

    def test_a_solution_that_building_would_write_another_way_stays_as_it_was_sent(self):
        first = solved(["eq", ["pow", "x", 5], 1])
        reply = json.loads(forms(spelt(first)))["forms"]
        self.assertEqual([form["approximate"] for form in reply], [False, True])
        self.assertEqual(reply[0]["expression"], first)
        self.assertEqual(reply[1]["expression"][1], ["eq", "x", 1])

    def test_a_huge_and_a_tiny_solution_have_their_digits(self):
        ten_to_40 = 10 ** 40
        self.assert_second(given(["mul", ten_to_40, ROOT]),
                           given(["decimal", 14142135623730950488016887242100000000000, 0]))
        self.assert_second(given(["div", ROOT, ten_to_40]), given(["decimal", ROOT_2[1], 69]))

    def test_a_solution_near_a_whole_number_is_a_decimal_and_never_that_number(self):
        # 2 + √2/10³⁰ is 2 to 30 digits, and is sent as a decimal, which is what marks it rounded.
        near = ["add", 2, ["div", ROOT, 10 ** 30]]
        self.assert_second(given(2, near), given(2, ["decimal", 2 * 10 ** 29, 29]))
        nearer = ["add", 2, ["div", ROOT, 10 ** 12]]
        self.assert_second(given(nearer), given(["decimal", 200000000000141421356237309505, 29]))

    def test_a_solution_whose_digits_are_not_shown_stays_exact_beside_one_whose_are(self):
        hidden = ["add", ["cosh", 4005], ["mul", -1, ["sinh", 4005]]]
        self.assert_alone(given(hidden))
        self.assert_second(given(hidden, ROOT), given(hidden, ROOT_2))

    def test_decimals_past_the_bounds_together_are_left_out(self):
        tiny = [["mul", ["div", 1, ["pow", 10, 60000]], ["sqrt", number]] for number in (2, 3)]
        self.assertEqual(len(json.loads(forms(spelt(given(tiny[0]))))["forms"]), 2)
        self.assert_alone(given(*tiny))

    def test_an_equation_that_is_no_solution_has_no_decimal(self):
        self.assert_alone(["eq", ["mul", 2, "x"], ROOT])
        self.assert_alone(["list", ["eq", "x", ROOT], ROOT])


if __name__ == "__main__":
    unittest.main()
