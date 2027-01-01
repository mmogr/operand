"""An answer SymPy gives in pieces is the piece that holds for all but single
values of the names in it, with those left out as the condition it holds
under, or is refused: which piece, what is said of it, and that it is said
of a longer line with such an integral in it."""

import unittest

import sympy
from sympy import Eq, I, Ne, Piecewise, exp, log, oo

from bridge import coding, pieces, sample
from bridge.tests.test_areas import reply, summed
from bridge.tests.test_operations import value

A, B, N, X = sympy.symbols("a b n x")
POWER = ["exp", ["mul", "a", "x"]]
REFUSED = {"version": 6, "failed": "could-not-do-this"}
NOT_0 = [["ne", "a", 0]]


def shown(*parts, run_over=()):
    """The piece given of a Piecewise, and what is said beside it."""
    found = pieces.main(Piecewise(*parts))
    return None if found is None else (found[0], pieces.where(*found, set(run_over)))


class PieceTests(unittest.TestCase):
    def test_the_piece_is_the_one_for_all_but_single_values(self):
        squares = ["ne", ["add", ["pow", "a", 2], ["pow", "b", 2]], 0]
        for parts, piece, said in (
                (((X / A, Ne(A, 0)), (X, True)), X / A, NOT_0),
                (((X, Eq(A, 0)), (X / A, True)), X / A, NOT_0),
                (((X / A, (A > -oo) & (A < oo) & Ne(A, 0)), (X, True)), X / A, NOT_0),
                (((1 / (N + 1), Ne(N, -1)), (X, True)), 1 / (N + 1), [["ne", "n", -1]]),
                (((1 / (A * B), Ne(A * B, 0)), (X, True)), 1 / (A * B), [["ne", "a", 0], ["ne", "b", 0]]),
                (((1 / A ** 2, Ne(A ** 2, 0)), (X, True)), 1 / A ** 2, NOT_0),
                (((1 / log(A), Ne(log(A), 0)), (X, True)), 1 / log(A), [["ne", "a", 1]]),
                (((0, Eq(A, 0) & Eq(B, 0)), (1 / (A - B), True)), 1 / (A - B), [["ne", "a", "b"]]),
                # Of real names a is i·b where both are 0.
                (((0, Eq(A, I * B)), (1 / (A ** 2 + B ** 2), True)), 1 / (A ** 2 + B ** 2), [squares]),
                # What else it divides by is said as well.
                (((X / (A * (N + 1)), Ne(N, -1)), (0, True)), X / (A * (N + 1)), [["ne", "a", 0], ["ne", "n", -1]])):
            with self.subTest(parts):
                self.assertEqual(shown(*parts), (piece, said))

    def test_what_no_real_number_meets_is_neither_said_nor_a_piece(self):
        for value in (A ** 2 + A + 1, A ** 4 + A ** 3 + A ** 2 + A + 1, (A - B) ** 2 + 1, A ** 2 + A * B + B ** 2 + 1,
                      sympy.pi, A ** 2 + sympy.pi, exp(A) + 1):
            for one, way in ((value, 1), (-value, -1)):
                with self.subTest(one):
                    self.assertEqual(pieces.sign(sympy.expand(one)), way)
        # Each of these is 0 somewhere, or is not told.
        for value in (A, A ** 2, A ** 2 - 2, A * B + 1, A ** 2 + B ** 2, A ** 2 + A * B + B ** 2, sympy.sin(A) + 1, sympy.S.Zero):
            with self.subTest(value):
                self.assertIsNone(pieces.sign(value))
        cube = 1 / (A ** 3 - 1)
        self.assertEqual(shown((cube, Ne(A ** 3 - 1, 0)), (X, True)), (cube, [["ne", "a", 1]]))
        # That a is not i, and that a and a − 1 are not both 0, are so of every number.
        self.assertEqual(shown((X, Eq(A, I)), (A, True)), (A, []))
        self.assertEqual(shown((X, Ne(A + I * (A - 1), 0)), (A, True)), (X, []))
        self.assertEqual(shown((X, Eq(A, I) | (Eq(A, -I) & Eq(B, 0))), (A, True)), (A, []))
        self.assertEqual(shown((exp(X) / (A ** 2 + 1), Ne(A ** 2 + 1, 0)), (X, True)), (exp(X) / (A ** 2 + 1), []))

    def test_what_holds_for_a_stretch_of_values_or_cannot_be_said_is_not_given(self):
        for parts in (((1 / A, A > 0), (X, True)), ((X, Eq(A, 0)), (1 / A, A > 1), (3, True)),
                      ((1 / A, Ne(sympy.sin(A), 0)), (X, True)), ((1, Eq(A, 0)), (2, Eq(A, 1))),
                      ((1 / A, (A > 0) & Ne(A, 1)), (X, True)), ((X, Eq(A, 0) & (B > 0)), (1 / A, True))):
            with self.subTest(parts):
                self.assertIsNone(shown(*parts))
        # A value where it is left out, a name a template runs over, a power of 0, and more than three statements.
        self.assertIsNone(shown((exp(A), Ne(A, 0)), (X, True))[1])
        self.assertIsNone(shown((X / A, Ne(A, 0)), (X, True), run_over=[A])[1])
        self.assertIsNone(shown(((1 - sympy.S.Zero ** (A + 1)) / (A + 1), Ne(A, -1)), (X, True))[1])
        names = sympy.symbols("a b c d")
        self.assertIsNone(shown((1 / sympy.Mul(*names), Ne(sympy.Mul(*names), 0)), (X, True))[1])

    def test_an_integral_in_pieces_says_where_it_holds(self):
        for line, form, said in (
                (POWER, ["div", POWER, "a"], NOT_0),
                (["sin", ["mul", "n", "x"]], ["div", ["mul", -1, ["cos", ["mul", "n", "x"]]], "n"], [["ne", "n", 0]]),
                (["pow", "x", "n"], ["div", ["pow", "x", ["add", "n", 1]], ["add", "n", 1]], [["ne", "n", -1]])):
            for answer in (reply(line, "integrate", '"x"'), reply(["integral", line, "x"])):
                with self.subTest(line):
                    self.assertEqual(answer["forms"], [{"expression": form, "approximate": False}])
                    self.assertEqual(answer["only-where"], said)
                    self.assertNotEqual(answer["checked"], "no")

    def test_a_definite_one_is_the_lines_on_both_sides_of_what_is_left_out_and_has_no_value_there(self):
        for line, low, high, name, out in (
                (["mul", "x", ["cos", ["mul", "a", "x"]]], 0, 1, "a", 0), (["pow", ["sin", ["mul", "a", "x"]], 2], 0, 1, "a", 0),
                (["pow", "x", "a"], 1, 2, "a", -1), (["pow", ["add", "x", 1], ["mul", -1, "n"]], 0, 1, "n", 1)):
            answer = reply(["integral", line, "x", low, high])
            self.assertEqual(answer["only-where"], [["ne", name, out]])
            for at in (-2.5, -0.1, -0.01, 0.01, 0.1, 2.5):
                with self.subTest(line, at=out + at):
                    found = value(answer["forms"][0]["expression"], {name: out + at})
                    self.assertAlmostEqual(abs(found - summed(line, low, high, {name: out + at})), 0, 6)
            # Nor has its curve over the name a height there.
            curve = sample.function(coding.structure(answer["forms"][0]["expression"]), name, {})
            curve(out + 0.5)
            with self.assertRaises(sample.NO_VALUE):
                curve(float(out))

    def test_a_definite_one_of_a_power_is_given_only_where_what_it_is_of_is_shown_never_to_be_0(self):
        def given(base, exponent, low, high, beside=1):
            return "forms" in reply(["integral", ["mul", beside, ["pow", base, exponent]], "x", low, high])

        # That of xᵃ from 0 is 1/(a + 1) where a is above −1 alone, and each of the others has a pole between its ends
        # at some whole power, and an answer with a value there, which no numbers drawn for the names show.
        less = ["add", "n", ["mul", -1, "m"]]
        for base, exponent, low, high in (
                ("x", "a", 0, 1), ("x", ["mul", -1, "n"], 0, 1), ("x", "n", "a", "b"), ("x", "n", 1, "t"), ("x", less, 1, "t"),
                (["add", "x", -10], "n", "a", "b"), (["add", "x", "a"], ["add", "n", 3], 0, 1), ("x", less, "a", "b"),
                (["add", ["mul", "a", "x"], 1], "n", 0, 1), (["add", "x", 1], "n", "t", ["add", "t", 1])):
            with self.subTest(base, exponent=exponent, low=low):
                self.assertFalse(given(base, exponent, low, high))
        self.assertEqual(reply(["integral", ["add", ["pow", "x", "n"], ["mul", -1, ["pow", "x", "m"]]], "x", "a", "b"]),
                         REFUSED)
        square = ["pow", "t", 2]
        for base, exponent, low, high, beside in (
                ("x", "a", 1, 2, 1), ("x", less, 2, 1, 1), (["add", 3, ["mul", -1, "x"]], "n", 1, 2, 1),
                (["add", ["pow", "x", 2], 3], "n", 0, "b", "x"), ("x", "n", ["add", square, 1], ["add", square, 2], 1)):
            with self.subTest(base, exponent=exponent, low=low):
                self.assertTrue(given(base, exponent, low, high, beside))

    def test_one_with_another_form_at_no_real_number_has_no_condition(self):
        growth = ["mul", ["exp", "x"], ["sin", ["mul", "a", "x"]]]
        for line in (growth, ["exp", ["mul", ["add", ["pow", "a", 2], "a", 1], "x"]]):
            answer = reply(["integral", line, "x"])
            with self.subTest(line):
                self.assertNotIn("only-where", answer)
                self.assertNotEqual(answer["checked"], "no")

    def test_what_is_put_in_is_checked_only_where_the_piece_that_was_held_is_given(self):
        whole = ["integral", ["pow", "x", "n"], "x", 1, 2]
        for put, how in (("-1", "no"), ("3", "no"), ('"m"', "numerically")):
            with self.subTest(put):
                self.assertEqual(reply(whole, "substitute", '"n",' + put)["checked"], how)

    def test_the_condition_is_carried_through_a_longer_line_or_the_line_is_refused(self):
        whole, definite = ["integral", POWER, "x"], ["integral", POWER, "x", 0, 1]
        for line, operation, arguments in (
                (["add", 1, whole], "simplify", ""), (["pow", definite, 2], "expand", ""), (["div", definite, 2], "factor", ""),
                (["integral", whole, "x"], "simplify", ""), (whole, "integrate", '"x"'), (definite, "differentiate", '"a"'),
                (["add", definite, ["integral", "x", "x"]], "simplify", "")):
            with self.subTest(line, operation=operation):
                self.assertEqual(reply(line, operation, arguments).get("only-where"), NOT_0)
        both = reply(["add", whole, ["integral", ["pow", "x", "n"], "x"]])
        self.assertEqual(both["only-where"], NOT_0 + [["ne", "n", -1]])
        # SymPy takes over half a minute to simplify this one's pieces and then its piece.
        waves = ["mul", ["sin", ["mul", "a", "x"]], ["sin", ["mul", "b", "x"]]]
        self.assertEqual(reply(["add", 1, ["integral", waves, "x", 1, 2]])["only-where"],
                         [["ne", "a", "b"], ["ne", "a", ["mul", -1, "b"]]])
        # eᵃˣ is no answer where a is 0, and has a value there; and y runs over what is left out.
        inner = ["exp", ["mul", "x", "y"]]
        for line in (["mul", "a", whole], ["derivative", whole, "x"], ["integral", ["integral", inner, "x"], "y"],
                     ["integral", ["integral", inner, "x", 0, 1], "y", 1, 2]):
            with self.subTest(line):
                self.assertEqual(reply(line), REFUSED)
        self.assertEqual(reply(["eq", definite, "b"], "solve", '"b"'), {"version": 6, "failed": "cannot-solve"})

    def test_what_is_put_in_for_the_name_picks_the_piece(self):
        whole = ["integral", POWER, "x"]
        for put, form, said in (("0", "x", None), ("2", ["div", ["exp", ["mul", 2, "x"]], 2], None),
                                ('"b"', ["div", ["exp", ["mul", "b", "x"]], "b"], [["ne", "b", 0]])):
            answer = reply(whole, "substitute", '"a",' + put)
            with self.subTest(put):
                self.assertEqual((answer["forms"][0]["expression"], answer.get("only-where")), (form, said))

    def test_a_sum_in_pieces_is_said_the_same_way(self):
        answer = reply(["sum", ["pow", "r", "m"], "m", 0, "n"])
        self.assertEqual(answer["only-where"], [["ne", "r", 1]])
        # That r² + r + 1 is not 0 is not said.
        self.assertEqual(reply(["sum", ["pow", "r", ["mul", 3, "m"]], "m", 0, "n"])["only-where"], [["ne", "r", 1]])
        self.assertAlmostEqual(value(answer["forms"][0]["expression"], {"r": -1.5, "n": 4}), sum((-1.5) ** m for m in range(5)))
        # One that goes on for ever holds for a stretch of r.
        self.assertIn("failed", reply(["sum", ["pow", "r", "m"], "m", 0, ["constant", "infinity"]]))


if __name__ == "__main__":
    unittest.main()
