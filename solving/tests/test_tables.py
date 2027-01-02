"""The judge of equations with an unknown matrix (solving/tables.py) knows a right answer from the same with one fault put
in, and the draws (solving/matrices.py) are what they say."""

import unittest

import mpmath as mp

from solving import matrices, tables

X = "X"
A, B, ONE = ["matrix", [1, 2], [3, 4]], ["matrix", [5, 6], [7, 8]], ["matrix", [1, 0], [0, 1]]
SINGULAR = ["matrix", [1, 2], [2, 4]]
T, U = ["free", 1], ["free", 2]


def judged(left, right, *cases, size=(2, 2), others=False):
    """The verdict on cases, each what it holds under and the rows of an answer or the key of a sentence."""
    said = []
    for where, answer in cases:
        case = {"where": where} if where else {}
        case.update({"failed": answer} if isinstance(answer, str) else {
            "checked": "symbolically", "forms": [{"expression": ["eq", X, ["matrix", *answer]], "approximate": False}]})
        said.append(case)
    return tables.judged(["eq", left, right], ["matrix-of", X, *size],
                         {"version": 6, "cases": said, **({"others": "not-given"} if others else {})})


class TablesTests(unittest.TestCase):
    def right(self, *asked, **more):
        verdict = judged(*asked, **more)
        self.assertEqual((verdict.kind, verdict.why), ("right", ""))
        return verdict

    def false(self, why, *asked, **more):
        verdict = judged(*asked, **more)
        self.assertEqual(verdict.kind, "false", asked)
        self.assertIn(why, verdict.why)

    def test_an_answer_is_put_in_the_equation_in_the_order_typed(self):
        left, right = ([-3, -4], [4, 5]), ([-1, 2], [-2, 3])
        self.assertEqual(self.right(["mul", A, X], B, ((), left)).sizes, ("one",))
        self.right(["mul", X, A], B, ((), right))
        self.false("does not solve", ["mul", X, A], B, ((), left))
        self.false("does not solve", ["mul", A, X], B, ((), right))
        self.false("does not solve", ["mul", A, X], B, ((), ([-3, 4], [-4, 5])))
        self.false("another size", ["mul", A, X], B, ((), ([-3, -4, 0], [4, 5, 0])))
        self.false("are solutions", ["mul", A, X], B, ((), "no-solution"))

    def test_the_numbers_left_free_are_as_many_as_the_rank_leaves(self):
        minus = ["mul", -2, T], ["mul", -2, U]
        whole = [["add", 1, minus[0]], ["add", 2, minus[1]]], [T, U]
        self.assertEqual(self.right(["mul", SINGULAR, X], SINGULAR, ((), whole)).sizes, ("no end",))
        self.false("1 numbers are left free, and there are 2", ["mul", SINGULAR, X], SINGULAR, ((), (whole[0][:1] + [2], [T, 0])))
        self.false("there is none", ["mul", SINGULAR, X], ONE, ((), whole))
        self.right(["mul", SINGULAR, X], ONE, ((), "no-solution"))
        every = ([T, U], [["free", 3], ["free", 4]])
        self.right(["mul", 0, X], 0, ((), every))
        self.false("there are solutions", ["mul", 0, X], 0, ((), "every-number"))

    def test_where_a_letter_decides_is_looked_for(self):
        whole = (([["ne", "a", 0]], ([["div", 1, "a"], 0], [0, ["div", 1, "a"]])), ([["eq", "a", 0]], "no-solution"))
        self.right(["mul", "a", X], ONE, *whole)
        self.false("no case holds", ["mul", "a", X], ONE, whole[0])
        self.right(["mul", "a", X], ONE, whole[0], others=True)
        self.false("there is none", ["mul", "a", X], ONE, ((), whole[0][1]))
        # Where a matrix has no inverse nothing has a value, though the answer has one there.
        lettered = ["matrix", [["add", ["mul", 7, "a"], -22], 1], [0, 1]]
        given = [["add", ["mul", 7, "a"], -22], 1], [0, 1]
        at = ["div", 22, 7]
        self.right(["mul", ["pow", lettered, -1], X], ONE, ([["ne", "a", at]], given), ([["eq", "a", at]], "not-defined"))
        self.false("have no value", ["mul", ["pow", lettered, -1], X], ONE, ((), given))

    def test_what_rounding_leaves_of_terms_that_cancel_makes_nothing_false(self):
        # 2^(3a) is on both sides, and is 10⁴⁵ at some of the numbers tried.
        power = ["pow", ["matrix", [0, 1], [0, ["pow", 2, "a"]]], 3]
        side = ["add", ["mul", A, X], power]
        self.right(side, ["add", ONE, power], ((), ([-2, 1], [["div", 3, 2], ["div", -1, 2]])))
        self.false("does not solve", side, ["add", ONE, power], ((), ([-2, 1], [["div", 3, 2], ["div", 1, 2]])))
        # What X is times is 0 where a is 3b², which is no number of few digits at b = 13/3.
        times = ["add", ["mul", 3, ["pow", "b", 2]], ["mul", -1, "a"]]
        at = ["mul", 3, ["pow", "b", 2]]
        self.right(["mul", times, A, X], ["mul", times, A], ([["ne", "a", at]], ([1, 0], [0, 1])), ([["eq", "a", at]], ([T, U], [["free", 3], ["free", 4]])))

    def test_a_determinant_that_is_small_beside_its_matrix_is_not_taken_for_0(self):
        # The entries are Fibonacci numbers up to 6·10²⁰, and the determinant is 1; and past what is told, 10⁸³ and 1.
        power, given = ["pow", ["matrix", [1, 1], [1, 0]], 100], ([1, -1], [-1, 2])
        small, large, most = 218922995834555169026, 354224848179261915075, 573147844013817084101
        self.assertEqual(self.right(["mul", power, X], ONE, ((), ([small, -large], [-large, most]))).sizes, ("one",))
        self.false("no-solution is said", ["mul", power, X], ONE, ((), "no-solution"))
        self.false("numbers are left free", ["mul", power, X], 0, ((), ([T, U], [0, 0])))
        far = ["pow", ["matrix", [1, 1], [1, 0]], 400]
        self.assertEqual(judged(["mul", far, X], ONE, ((), given)).kind, "unjudged")
        self.assertEqual(judged(["mul", far, X], ONE, ((), "no-solution")).kind, "unjudged")

    def test_what_is_not_linear_and_sizes_that_do_not_fit_are_not_to_be_answered(self):
        self.false("not linear", ["mul", X, X], ONE, ((), ([1, 0], [0, 1])))
        self.false("sizes", ["mul", A, X], ["matrix", [1, 2]], ((), ([1, 0], [0, 1])))
        self.false("sizes", ["mul", A, X], 1, ((), ([1, 0], [0, 1])))
        self.assertEqual(tables.judged(["eq", X, A], ["matrix-of", X, 2, 2], {"version": 6, "failed": "too-large"}).kind, "refused")

    def test_a_matrix_with_unknowns_in_it_is_one_equation_for_each_entry(self):
        asked = ["eq", ["mul", A, ["matrix", ["x"], ["y"]]], ["matrix", [3], [7]]]
        for x, kind in ((1, "right"), (2, "false")):
            form = ["system", ["eq", "x", x], ["eq", "y", 1]]
            reply = {"version": 6, "cases": [{"checked": "symbolically", "forms": [{"expression": form, "approximate": False}]}]}
            self.assertEqual(tables.judged(asked, ["x", "y"], reply).kind, kind)

    def test_a_power_is_by_the_matrix_and_by_its_inverse(self):
        self.assertEqual(tables.comes_to(tables._with_rows(["pow", A, 2]), {}), [[7, 10], [15, 22]])
        found = tables.comes_to(tables._with_rows(["mul", ["pow", A, -2], ["pow", A, 2]]), {})
        self.assertLess(max(abs(entry - (row == column)) for row, line in enumerate(found) for column, entry in enumerate(line)),
                        mp.mpf(10) ** -40)
        with self.assertRaises(tables.NoValue):
            tables.comes_to(tables._with_rows(["pow", SINGULAR, -1]), {})

    def test_the_draws_are_one_for_a_seed_and_of_every_kind_and_shape(self):
        drawn = matrices.drawn(5, 400)
        self.assertEqual(drawn, matrices.drawn(5, 400))
        self.assertNotEqual(drawn, matrices.drawn(6, 400))
        self.assertEqual({kind for kind, _, _ in drawn}, set(dict(matrices.KINDS)))
        self.assertTrue(any(rows != columns for _, _, (_, _, rows, columns) in drawn))
        # The unknown is on both sides of some, and between two matrices.
        sides = [tuple("'X'" in str(side) for side in asked[1:]) for _, asked, _ in drawn]
        self.assertGreater(sides.count((True, True)), 40)
        self.assertGreater(sum("], 'X', [" in str(asked) for _, asked, _ in drawn), 100)


if __name__ == "__main__":
    unittest.main()
