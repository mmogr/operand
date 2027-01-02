"""Equations with an unknown matrix, asked as the app asks them (bridge/systems.py)."""

import json
import unittest

import bridge
from bridge import coding, linear, state
from bridge.tests import patch
from bridge.tests.test_state import stopped
from bridge.tests.test_systems import SAID, text

X, ONE = "X", ["matrix", [1, 0], [0, 1]]
A, B = ["matrix", [1, 2], [3, 4]], ["matrix", [5, 6], [7, 8]]
SINGULAR = ["matrix", [1, 2], [2, 4]]


def request(left, right, argument):
    return json.dumps({"version": coding.VERSION, "operation": "solve", "expression": ["eq", left, right], "arguments": [argument]},
                      separators=(",", ":"), ensure_ascii=False).encode("utf-8")


def asked(left, right, rows=2, columns=2):
    """What is said of an equation for X: the key of a sentence, or each case in short, `others` last where some are left
    out. A matrix has its rows apart by semicolons."""
    return said(bridge.reply(request(left, right, ["matrix-of", X, rows, columns])))


def said(reply):
    reply = json.loads(reply)
    if "failed" in reply:
        return reply["failed"]
    found = []
    for case in reply["cases"]:
        where = " and ".join("%s %s %s" % (text(one[1]), SAID[one[0]], text(one[2])) for one in case.get("where", []))
        found.append((where, case.get("failed") or "; ".join(
            ", ".join(map(text, row)) for row in case["forms"][0]["expression"][2][1:])))
    return found + ["others"] * ("others" in reply)


def times(*parts):
    return ["mul", *parts]


def inverse(matrix):
    return ["pow", matrix, -1]


class UnknownMatrixTests(unittest.TestCase):
    def test_a_product_is_multiplied_in_the_order_typed(self):
        self.assertEqual(asked(times(A, X), B), [("", "-3, -4; 4, 5")])
        self.assertEqual(asked(times(X, A), B), [("", "-1, 2; -2, 3")])
        self.assertEqual(asked(["add", times(["matrix", [2, 0], [0, 3]], X, ["matrix", [1, 1], [0, 1]]), A], ONE),
                         [("", "0, -1; -1, 0")])
        self.assertEqual(asked(["add", times(["matrix", [1, 0], [0, 2]], X), times(X, ["matrix", [3, 1], [0, 4]])], A),
                         [("", "(1/4), (7/20); (3/5), (17/30)")])
        self.assertEqual(asked(["add", times(3, X), times(-1, A)], ["add", X, B]), [("", "3, 4; 5, 6")])
        self.assertEqual(asked(["add", ["div", X, 2], A], times(3, X)), [("", "(2/5), (4/5); (6/5), (8/5)")])

    def test_what_has_no_inverse_has_no_solution_or_no_end_of_them(self):
        self.assertEqual(asked(times(SINGULAR, X), ONE), [("", "no-solution")])
        # Row by row, as the numbers left free are counted.
        self.assertEqual(asked(times(SINGULAR, X), SINGULAR), [("", "(1 + (-2·t1)), (2 + (-2·t2)); t1, t2")])
        self.assertEqual(asked(times(A, X), times(X, A)), [("", "(t1 + (-1·t2)), ((2·t2)/3); t2, t1")])

    def test_where_every_matrix_is_a_solution_it_is_given_with_each_entry_free(self):
        every = "t1, t2; t3, t4"
        self.assertEqual(asked(times(0, X), 0), [("", every)])
        self.assertEqual(asked(times(ONE, X), times(X, ONE)), [("", every)])
        self.assertEqual(asked(times("a", X), 0), [("a ≠ 0", "0, 0; 0, 0"), ("a = 0", every)])
        self.assertEqual(asked(["div", X, "a"], ["div", X, "a"]), [("a ≠ 0", every), ("a = 0", "not-defined")])

    def test_a_letter_beside_matrices_is_solved_for_as_a_number_where_that_is_asked(self):
        def number(left, right):
            cases = json.loads(bridge.reply(request(left, right, "K")))["cases"]
            return [case.get("failed") or case["forms"][0]["expression"] for case in cases]
        column = ["matrix", [1], [2]]
        self.assertEqual(number(times("K", column), ["matrix", [3], [6]]), [["eq", "K", 3]])
        self.assertEqual(number(times("K", column), ["matrix", [3], [7]]), ["no-solution"])
        self.assertEqual(number(times(column, "K"), ["matrix", ["a"], ["b"]]), ["no-solution", ["eq", "K", ["div", "b", 2]]])

    def test_the_matrices_need_not_be_square(self):
        self.assertEqual(asked(times(["matrix", [1, 2, 3], [4, 5, 6]], X), ONE, 3, 2),
                         [("", "(t1 + (-5/3)), (t2 + (2/3)); ((4/3) + (-2·t1)), ((-2·t2) + (-1/3)); t1, t2")])
        tall = ["matrix", [1, 2], [3, 4], [5, 6]]
        self.assertEqual(asked(times(tall, X), ["matrix", [1], [2], [3]], 2, 1), [("", "0; (1/2)")])
        self.assertEqual(asked(times(tall, X), ["matrix", [1], [2], [4]], 2, 1), [("", "no-solution")])

    def test_where_a_letter_decides_each_case_is_worked_out(self):
        self.assertEqual(asked(times("a", X), ONE), [("a ≠ 0", "(1/a), 0; 0, (1/a)"), ("a = 0", "no-solution")])
        less = ["add", 2, times(-1, "a")]
        self.assertEqual(asked(times(["matrix", [less, 1], [1, less]], X), ["matrix", [0], [0]], 2, 1),
                         [("a ≠ 1 and a ≠ 3", "0; 0"), ("a = 3", "t1; t1"), ("a = 1", "(-1·t1); t1")])
        # Each column is worked apart, and each has a determinant of its own.
        self.assertEqual(asked(times(X, ["matrix", ["a", 0], [0, "b"]]), 0, 1, 2),
                         [("a ≠ 0 and b ≠ 0", "0, 0"), ("a = 0 and b ≠ 0", "t1, 0"), ("a = 0 and b = 0", "t1, t2"),
                          ("b = 0 and a ≠ 0", "0, t1")])

    def test_a_power_of_a_matrix_is_worked_out_and_what_an_inverse_asks_is_said(self):
        self.assertEqual(asked(X, times(inverse(A), ["matrix", [5], [6]]), 2, 1), [("", "-4; (9/2)")])
        shear = ["matrix", [1, 1], [0, 1]]
        self.assertEqual(asked(times(shear, X, inverse(shear)), ["matrix", [2, 0], [0, 3]]), [("", "2, -1; 0, 3")])
        self.assertEqual(asked(times(["pow", shear, 3], X), ["pow", shear, 0]), [("", "1, -3; 0, 1")])
        self.assertEqual(asked(times(["pow", shear, -2], X), ONE), [("", "1, 2; 0, 1")])
        lettered = ["matrix", ["a", 1], [1, 1]]
        self.assertEqual(asked(times(inverse(lettered), X), ONE), [("a ≠ 1", "a, 1; 1, 1"), ("a = 1", "not-defined")])
        self.assertEqual(asked(times(inverse(SINGULAR), X), ONE), "no-inverse")
        self.assertEqual(asked(times(["pow", ["matrix", [1, 2]], 2], X), ONE), "not-square")

    def test_the_number_0_is_nothing_beside_a_matrix_and_no_other_is(self):
        self.assertEqual(asked(times(SINGULAR, X), 0, 2, 1), [("", "(-2·t1); t1")])
        self.assertEqual(asked(times(A, X), 1), "shapes-do-not-fit")
        self.assertEqual(asked(times(A, X), "b"), "shapes-do-not-fit")

    def test_what_does_not_fit_and_what_is_not_linear_are_each_said(self):
        self.assertEqual(asked(times(["matrix", [1, 2, 3], [4, 5, 6]], X), ONE), "shapes-do-not-fit")
        self.assertEqual(asked(["add", X, ["matrix", [1, 2]]], ONE), "shapes-do-not-fit")
        for left in (times(X, X), ["pow", X, 2], inverse(X), times(X, A, X), ["pow", X, "a"], ["sin", X], ["div", A, X],
                     ["div", X, A], ["abs", X]):
            with self.subTest(left):
                self.assertEqual(asked(left, A), "cannot-solve")
        # With no matrix typed, X is none the less no number, and nor is one of numbers beside a matrix.
        self.assertEqual(asked(["pow", X, 2], 0), "cannot-solve")
        self.assertEqual(said(bridge.reply(request(times(["pow", "k", 2], A), B, "k"))), "cannot-solve")
        self.assertEqual(said(bridge.reply(request(times("h", "k", A), B, ["list", "h", "k"]))), "cannot-solve")
        # What cancels is linear: (X + 1)² − X² is 2X + 1.
        self.assertEqual(asked(["add", ["pow", ["add", X, ONE], 2], times(-1, ["pow", X, 2])], A), [("", "0, 1; (3/2), (3/2)")])

    def test_unknowns_that_are_numbers_may_be_entries_of_a_matrix(self):
        column = ["matrix", [3], [7]]
        found = json.loads(bridge.reply(request(times(A, ["matrix", ["x"], ["y"]]), column, ["list", "x", "y"])))
        self.assertEqual(found["cases"][0]["forms"][0]["expression"], ["system", ["eq", "x", 1], ["eq", "y", 1]])
        found = json.loads(bridge.reply(request(times(A, ["matrix", ["x"], [1]]), column, "x")))
        self.assertEqual(found["cases"][0]["forms"][0]["expression"], ["eq", "x", 1])

    def test_a_power_or_an_equation_too_large_is_said_to_be_before_it_is_worked(self):
        letters = iter("abcdefghijklmnopqrstuvwyzABCDEFGHIJKLMNOPQRSTUVWYZ" * 4)
        large = ["matrix", *([next(letters) for _ in range(10)] for _ in range(10))]
        with patch.attribute(linear.Worked, "_step", lambda *_: self.fail("a step is taken")):
            self.assertEqual(asked(times(large, X), ONE, 10, 2), "shapes-do-not-fit")
            self.assertEqual(asked(times(large, X), large, 10, 10), "too-large")
            self.assertEqual(asked(times(["pow", large, 5], X), large, 10, 10), "too-large")

    def test_the_largest_that_is_all_of_one_part_is_stopped_and_leaves_the_next_as_it_was(self):
        number = iter(pow(7 * place + 3, 5, 101) % 19 - 9 for place in range(100))
        whole = ["matrix", *([next(number) for _ in range(10)] for _ in range(10))]
        self.assertTrue(stopped(request(times(whole, X), times(X, whole), ["matrix-of", X, 10, 10]), 1_000_000))
        state.restore()
        self.assertEqual(asked(times(A, X), B), [("", "-3, -4; 4, 5")])


if __name__ == "__main__":
    unittest.main()
