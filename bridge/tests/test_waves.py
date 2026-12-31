"""An integral of a quotient of polynomials in a sine and a cosine with a letter for an end, or beside them, is what it
is wherever the letter is, and says where the line has a pole that would be between its ends."""

import unittest

import sympy

from bridge import areas, decide, pieces, waves
from bridge.tests import patch
from bridge.tests.test_areas import reply, summed
from bridge.tests.test_operations import Draws, value

A, B, X, Y = sympy.symbols("a b x y")
SINE, COSINE = ["sin", "x"], ["cos", "x"]
PI = ["constant", "pi"]
FAR = (1, 4, 7, -4, -10, 13.5)
FAILED = {"version": 5, "failed": "check-failed"}


def said(statements):
    """Statements (decide.Asked) as pairs of each and what it is to stand to."""
    return None if statements is None else [(one.value, one.relation, one.bound) for one in decide.joined(statements)]


class JumpTests(unittest.TestCase):
    def held(self, line, low, high, at):
        """Asks for an integral, and holds it to the line's area at each of the numbers for the names in `at`."""
        answer = reply(["integral", line, "x", low, high])
        self.assertIn("forms", answer, line)
        for names in at:
            ends = [value(end, names).real for end in (low, high)]
            found, wanted = value(answer["forms"][0]["expression"], names), summed(line, *ends, names)
            with self.subTest(line, low=low, high=high, at=names):
                self.assertLess(abs(found - wanted), 1e-4 * max(1, abs(wanted)))
        return answer

    def test_one_to_a_letter_is_the_lines_more_than_a_turn_away_on_both_sides(self):
        squares = ["pow", "a", 2]
        for line in (["div", 1, ["add", ["pow", SINE, 2], squares]], ["div", 1, ["add", 2, COSINE]],
                     ["div", 1, ["add", squares, 1, SINE]]):
            answer = self.held(line, 0, "a", [{"a": a} for a in FAR])
            self.assertEqual(answer["checked"], "numerically")
            # That of 1/(sin²x + a²) and of 1/(a² + 1 + sin x) has a pole where a is 0, and that of 1/(2 + cos x) none.
            self.assertEqual(answer.get("only-where"), [["ne", "a", 0]] if line[2] != ["add", 2, COSINE] else None)

    def test_one_between_two_letters_is(self):
        at = [{"a": a, "b": b} for a, b in ((1, 9), (9, -8), (-3, -12.5))]
        for line in (["div", 1, ["add", 3, SINE, COSINE]], ["div", SINE, ["add", 3, SINE]],
                     ["div", 1, ["pow", ["add", 2, ["sin", ["mul", 2, "x"]]], 2]],
                     ["div", ["pow", COSINE, 2], ["add", 1, ["pow", SINE, 2]]], ["div", 1, ["add", 2, ["pow", ["tan", "x"], 2]]]):
            self.assertNotIn("only-where", self.held(line, "b", "a", at))

    def test_one_with_letters_beside_the_waves_between_numbers_is(self):
        line = ["div", 1, ["add", ["mul", ["pow", "a", 2], ["pow", COSINE, 2]], ["mul", ["pow", "b", 2], ["pow", SINE, 2]]]]
        answer = self.held(line, 0, PI, [{"a": 2, "b": 3}, {"a": -2, "b": 3}, {"a": -1, "b": -2}])
        self.assertEqual(answer["forms"][0]["expression"], ["div", PI, ["abs", ["mul", "a", "b"]]])
        self.assertEqual(answer["only-where"], [["ne", "a", 0], ["ne", "b", 0]])
        answer = self.held(["div", 1, ["add", "b", COSINE]], 0, "a", [{"a": 9, "b": 2}, {"a": -9, "b": -2}])
        self.assertEqual(answer["only-where"], [["gt", ["pow", "b", 2], 1]])

    def test_drawn_ones_are(self):
        draw = Draws(587)
        for _ in range(12):
            wave, other = draw.choice([(SINE, COSINE), (COSINE, SINE)])
            times, more = draw.choice((1, 2, 3)), draw.choice((1, 2, 3))
            under = ["add", times + more, ["mul", draw.choice([times, -times]), wave]]
            line = ["div", draw.choice([1, wave, ["add", 1, other], ["pow", other, 2]]), under]
            self.held(line, draw.choice([0, -1, "b"]), "a", [{"a": a, "b": 2} for a in (8, -11)])

    def test_a_pole_that_may_be_between_the_ends_is_said(self):
        half = ["div", PI, 2]
        for line, low, asked in ((["tan", "x"], 0, [["lt", ["lt", ["div", ["mul", -1, PI], 2], "a"], half]]),
                                 (["div", 1, ["add", 1, COSINE]], 0, [["lt", ["lt", ["mul", -1, PI], "a"], PI]]),
                                 (["div", 1, SINE], 1, [["lt", ["lt", 0, "a"], PI]])):
            with self.subTest(line):
                self.assertEqual(self.held(line, low, "a", [{"a": 0.5}, {"a": 1.25}])["only-where"], asked)
        # Within half a turn of each other, and on the same side of the pole between.
        self.assertEqual(self.held(["div", 1, COSINE], "b", "a", [{"a": 1, "b": -1}, {"a": 4, "b": 2}])["only-where"],
                         [["lt", ["lt", ["mul", -1, PI], ["add", "a", ["mul", -1, "b"]]], PI],
                          ["gt", ["mul", ["cos", "a"], ["cos", "b"]], 0]])
        for line, low, high in ((["tan", ["add", 5, ["mul", -1, "x"]]], 0, half), (["div", 1, COSINE], "a", ["add", "a", 4])):
            with self.subTest(line):
                self.assertEqual(reply(["integral", line, "x", low, high]), {"version": 5, "failed": "does-not-converge"})

    def test_one_that_is_its_own_inverse_half_a_turn_on_has_the_poles_of_the_line_alone(self):
        def over(wave):
            return ["div", ["add", 1, wave], ["add", 1, ["mul", -1, wave]]]

        # Its pole is at π/2, where that of its inverse is at −π/2.
        self.assertNotIn("only-where", self.held(over(SINE), 0, 1, [{}]))
        self.assertEqual(self.held(over(SINE), 0, "a", [{"a": 1.5}, {"a": -4}])["only-where"],
                         [["lt", ["lt", ["div", ["mul", -3, PI], 2], "a"], ["div", PI, 2]]])
        self.assertEqual(self.held(over(["mul", -1, COSINE]), 0, "a", [{"a": 2}, {"a": -3}])["only-where"],
                         [["lt", ["lt", ["mul", -1, PI], "a"], PI]])
        answer = self.held(over(["sin", ["add", "x", "b"]]), 0, 1, [{"b": 0}, {"b": -3}])
        for b, holds in ((0, True), (-3, True), (0.5, True), (0.6, False), (1.5, False), (1.6, True)):
            with self.subTest(b=b):
                self.assertIs(value(answer["only-where"][0][1], {"b": b}).real > 0, holds)
        self.assertEqual(reply(["integral", over(SINE), "x", 0, 2]), {"version": 5, "failed": "does-not-converge"})

    def test_a_condition_that_never_holds_is_not_said(self):
        # That cos²a is past 1 is what the line having no pole at all would ask.
        under = ["add", COSINE, ["mul", -1, ["cos", "a"]]]
        self.assertEqual(reply(["integral", ["div", 1, under], "x", 0, 1]), FAILED)
        # sin²x + cos²a − 1 is the line below times sin x + sin a, and is written with nothing in common with it.
        above, under = ["add", ["pow", SINE, 2], ["pow", ["cos", "a"], 2], -1], ["add", SINE, ["mul", -1, ["sin", "a"]]]
        self.assertNotIn("only-where", self.held(["div", above, under], 1, 2, [{"a": 0.4}, {"a": 2.5}]))

    def test_what_is_asked_goes_with_the_answer(self):
        area = ["integral", ["tan", "x"], "x", 0, "a"]
        self.assertEqual(reply(["add", 1, area])["only-where"], reply(area)["only-where"])
        self.assertNotIn("only-where", reply(area, "substitute", '"a",1'))
        self.assertEqual(reply(area, "substitute", '"a",4'), {"version": 5, "failed": "does-not-converge"})
        self.assertEqual(reply(area, "substitute", '"a","b"')["only-where"][0][1][2], "b")
        # Its area is 1 at π/4, and at that and a half turn more there is a pole on the way.
        self.assertEqual(reply(["eq", ["integral", ["pow", COSINE, -2], "x", 0, "a"], 1], "solve", '"a"'), FAILED)

    def test_a_name_a_template_runs_over_is_asked_nothing_or_the_line_is_refused(self):
        inner = ["integral", ["pow", COSINE, -2], "x", 0, "y"]
        self.assertNotIn("only-where", reply(["integral", inner, "y", 0, 1]))
        self.assertEqual(reply(["integral", inner, "y", 0, 2]), FAILED)
        self.assertEqual(reply(["integral", inner, "y", 0, "b"])["only-where"],
                         [["lt", ["lt", ["div", ["mul", -1, PI], 2], "b"], ["div", PI, 2]]])

    def test_one_with_a_jump_in_its_floors_is_not_given_where_there_is_no_other(self):
        with patch.attribute(waves.Quotient, "between", lambda *_: None):
            self.assertEqual(reply(["integral", ["div", 1, ["add", 2, COSINE]], "x", 0, "a"]),
                             {"version": 5, "failed": "could-not-do-this"})


class QuotientTests(unittest.TestCase):
    def test_what_is_read_as_one_and_what_is_not(self):
        for line in (1 / (2 + sympy.cos(X)), sympy.tan(2 * X + 1), sympy.sin(X) ** 2, 1 / (sympy.cos(2 * X) + sympy.sin(X) + A)):
            with self.subTest(line):
                self.assertIsNotNone(waves.read(line, X))
        for line in (X / sympy.cos(X), sympy.cos(A * X), sympy.cos(X) + sympy.cos(sympy.pi * X), sympy.sqrt(sympy.cos(X)),
                     sympy.cos(X ** 2), sympy.exp(sympy.sin(X)), sympy.sin(A), 1 / (sympy.I + sympy.cos(X)), sympy.cos(X) + sympy.cos(7 * X)):
            with self.subTest(line):
                self.assertIsNone(waves.read(line, X))

    def test_what_it_asks(self):
        for line, low, high, asked in (
                (1 / (2 + sympy.cos(X)), 0, A, []), (1 / (1 - 2 * sympy.cos(X) ** 2), 0, A, [((-sympy.pi / 4, "lt", A), "lt", sympy.pi / 4)]),
                (1 / (B * sympy.sin(X) + sympy.cos(X)), 0, 1, [(B, "gt", -sympy.cos(1) / sympy.sin(1))]),
                (1 / (2 + sympy.cos(X) ** 3 + A * sympy.cos(X)), 0, 1, None), (1 / (sympy.sin(X) - sympy.sin(A)), 0, 1, None),
                ((sympy.cos(X) ** 2 - A ** 2) / (sympy.cos(X) - sympy.sqrt(A ** 2)), 0, 1, None)):
            with self.subTest(line):
                self.assertEqual(said(waves.read(line, X).asks(sympy.S(low), sympy.S(high))), asked)
        for line, low, high in ((1 / sympy.cos(X), 0, 2), (sympy.tan(X), 0, sympy.pi / 2), (1 / sympy.sin(X), 0, A), (1 / sympy.sin(X), A, A + 4)):
            with self.subTest(line):
                self.assertRaises(waves.Diverges, waves.read(line, X).asks, sympy.S(low), sympy.S(high))

    def test_an_antiderivative_has_the_line_for_its_slope_and_no_jump(self):
        for line in (1 / (2 + sympy.cos(X)), 1 / (3 + sympy.sin(X)) ** 2, sympy.cos(X) / (3 + sympy.sin(X) + sympy.cos(X)),
                     (1 + sympy.sin(X)) / (sympy.cos(X) - 5), 1 / (2 + sympy.sin(3 * X) ** 2) ** 2, 1 / (1 + 3 * sympy.cos(X) ** 2)):
            found, _ = waves.read(line, X).between(A, B)
            for place in range(-20, 21):
                ends = {A: sympy.Float(place * 0.37), B: sympy.Float(place * 0.37 + 1e-4)}
                with self.subTest(line, place=place):
                    self.assertAlmostEqual(float(sympy.N(found.subs(ends)) / 1e-4), float(line.subs(X, place * 0.37 + 5e-5)), 5)


class RunsTests(unittest.TestCase):
    def test_what_is_asked_of_a_name_that_a_template_runs_over(self):
        def left(value, relation, template, bound=0):
            found = pieces.left_to_ask([decide.Asked(value, relation, sympy.S(bound))], areas.runs_in(template))
            return found if found is None else [tuple(one) for one in found]

        def over(*ends):
            return sympy.Integral(Y, (Y, *ends))

        for value, relation, template, wanted in (
                (A, "gt", over(0, 1), [(A, "gt", 0)]), (Y, "gt", over(0, 1), []), (Y, "gt", over(-1, 1), None),
                (Y, "ne", over(-1, 1), []), (Y, "gt", over(0, B), [(B, "ge", 0)]), (Y, "gt", over(1, sympy.oo), []),
                (Y * (Y + 1), "gt", over(0, 2), []), (Y * (Y + 1), "gt", over(-3, 2), None), (Y * (Y - 1), "gt", over(0, 1), None),
                (Y ** 2 + Y, "gt", over(0, sympy.oo), []), (sympy.cos(Y), "gt", over(0, 1), []), (sympy.cos(Y), "gt", over(0, 2), None),
                (sympy.cos(Y), "gt", over(0, B), None), (Y * A, "gt", over(1, 2) * sympy.Integral(A, (A, 1, 2)), None),
                (Y, "gt", over(0, 1) * over(1, 2), None), (Y, "gt", over(0, 1) * Y, None),
                (Y, "gt", sympy.Sum(Y, (Y, 1, sympy.oo)), []), (Y, "gt", sympy.Sum(Y, (Y, 0, 3)), None),
                (Y * (Y + 1), "gt", sympy.Sum(Y, (Y, 1, 3)), []), (Y, "ne", sympy.Sum(Y, (Y, 1, 3)), None),
                (Y, "gt", sympy.Limit(Y, Y, 0), []), (Y, "gt", sympy.Limit(Y, Y, 0, "-"), None), (Y, "gt", sympy.Limit(Y, Y, sympy.oo), []),
                (Y * (Y - 1), "gt", sympy.Limit(Y, Y, 2), []), (Y * (Y - 1), "gt", sympy.Limit(Y, Y, sympy.oo), None),
                (Y, "ne", sympy.Limit(Y, Y, 0), [])):
            with self.subTest(value, relation=relation, template=template):
                self.assertEqual(left(value, relation, template), wanted)

    def test_what_is_too_much_to_say_is_said_by_the_names(self):
        ask = decide.Asked
        self.assertEqual(pieces.said([ask(A, "gt")]), [["gt", "a", 0]])
        self.assertEqual(pieces.said([ask(A, "gt"), ask(B, "gt"), ask(X, "gt"), ask(Y, "gt")]), ["a", "b", "x", "y"])
        self.assertEqual(pieces.said([ask(sympy.Min(A, B), "gt")]), ["a", "b"])
        self.assertEqual(pieces.said([ask(sum(A ** power for power in range(9)), "gt")]), ["a"])


if __name__ == "__main__":
    unittest.main()
