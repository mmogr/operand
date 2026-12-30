"""That an equation and a reply are one line of text, and one line is one
structure, as the app reads what is typed."""

import unittest

from solving import draws, forms, same, text

READ = [
    ("x - 5", ["add", "x", -5]),
    ("x^2 - 5*x + 6", ["add", ["pow", "x", 2], ["mul", -5, "x"], 6]),
    ("a - b*c", ["add", "a", ["mul", -1, "b", "c"]]),
    ("-(-3)", ["mul", -1, -3]),
    ("-1/2", ["mul", -1, ["div", 1, 2]]),
    ("(-1)/2", ["div", -1, 2]),
    ("-(2*x)", ["mul", -1, ["mul", 2, "x"]]),
    ("a/b*c", ["mul", ["div", "a", "b"], "c"]),
    ("a*b/c", ["div", ["mul", "a", "b"], "c"]),
    ("a*(b/c)", ["mul", "a", ["div", "b", "c"]]),
    ("(a + b) + c", ["add", ["add", "a", "b"], "c"]),
    ("(x^2)^(1/3)", ["pow", ["pow", "x", 2], ["div", 1, 3]]),
    ("x^-1", ["pow", "x", -1]),
    ("-0.05*x", ["mul", ["decimal", -5, 2], "x"]),
    ("-10000000000. + 25.^2", ["add", ["decimal", -10000000000, 0], ["pow", ["decimal", 25, 0], 2]]),
    ("ℯ^(ⅈ*π)", ["pow", ["constant", "e"], ["mul", ["constant", "i"], ["constant", "pi"]]]),
    ("root(x + 1, 3)", ["root", ["add", "x", 1], 3]),
]
REPLIES = [
    "! cannot-solve",
    "x = -2, x = 2 ; symbolically",
    "x ≈ 1.4142 ; numerically ; real-solutions-only",
    "x = 2*ℤ*π + π/6 ; symbolically ; any-whole-number",
    "x = a^2 ; symbolically ; only where a ≥ 0",
    "t = ln(A/P) ; symbolically ; real-solutions-only ; only where A/P > 0 and r + 1 ≠ 0",
    "x = sin(a + b) ; symbolically ; only where -π/2 ≤ a + b < π/2 and a < b",
    "x = a, x = b ; symbolically ; only where a and b",
]


class TextTests(unittest.TestCase):
    def test_a_structure_is_read_from_its_text_and_written_as_it(self):
        for line, structure in READ:
            with self.subTest(line):
                self.assertEqual(text.read(line), structure)
                self.assertEqual(text.write(structure), line)

    def test_a_reply_is_read_from_its_text_and_written_as_it(self):
        for line in REPLIES:
            self.assertEqual(text.reply(text.read_reply(line)), line)

    def test_what_a_reply_says_of_the_names_is_the_structure_the_app_reads(self):
        for said, structures in ((REPLIES[4], [["ge", "a", 0]]), (REPLIES[7], ["a", "b"]),
                                 ("x = a ; symbolically ; only where 0 ≤ a < 1", [["lt", ["le", 0, "a"], 1]])):
            self.assertEqual(text.read_reply(said)["only-where"], structures)

    def test_what_is_no_equation_is_not_read(self):
        for line in ("x + 1 ; x", "x = 1", "x = 1 = 2 ; x", "x = (1 ; x", "x ≈ 1 ; x", "x1 = 2 ; x"):
            with self.subTest(line), self.assertRaises(text.Unreadable):
                text.question(line)

    def test_the_equations_drawn_are_the_text_of_their_structures(self):
        for asked in [asked for made in (draws, forms) for _, asked in made.drawn(100, 600)]:
            equation, name = text.question(asked)
            self.assertEqual("%s ; %s" % (text.equation(equation), name), asked)


class DrawsTests(unittest.TestCase):
    def test_a_seed_gives_the_same_equations_and_another_seed_others(self):
        for made in (draws, forms):
            first = list(made.drawn(7, 200))
            self.assertEqual(first, list(made.drawn(7, 200)))
            self.assertNotEqual(first, list(made.drawn(8, 200)))
            self.assertEqual(len(first), len(set(first)))

    def test_the_grammar_draws_every_kind_and_every_function(self):
        found = list(draws.drawn(100, 2000))
        self.assertEqual({kind for kind, _ in found}, set(draws.KINDS))
        written = " ".join(asked for _, asked in found)
        for head in ("sqrt", "root", "ln", "log", "abs", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh",
                     "acosh", "atanh", "sin", "cos", "tan", "sec", "csc", "cot"):
            self.assertIn(head + "(", written)
        # A power to a name.
        self.assertRegex(written, r"x\)?\^[abckmpq] ")


class SameTests(unittest.TestCase):
    def difference(self, before, after):
        return same.difference(text.read_reply(before), text.read_reply(after))

    def test_an_answer_written_another_way_is_the_same(self):
        for before, after in [("x = 2*ln(3)", "x = ln(9)"), ("x = (a^2 - 1)/(a - 1)", "x = a + 1"),
                              ("x = ℤ*π - π", "x = π*(ℤ - 1)")]:
            self.assertEqual(self.difference(before + " ; numerically", after + " ; symbolically"), "")

    def test_any_other_difference_is_said(self):
        plain = "x = ln(9), x = 5 ; symbolically"
        for after, why in [
                ("! cannot-solve", "a sentence in the place of an answer"),
                ("x = ln(9), x = 5 ; symbolically ; real-solutions-only", "something else is said beside it"),
                ("x = ln(9) ; symbolically", "1 solutions and not 2"),
                ("x = 5, x = ln(9) ; symbolically", "a solution that is another number"),
                ("x = 2*ln(3), x = 5 ; symbolically", "a solution written longer"),
                ("x = ln(8), x = 5 ; symbolically", "a solution that is another number"),
                ("x = ln(9), x = 5 ; symbolically ; only where a > 0", "something else is said beside it"),
                ("x = ln(9), x = 5 ; numerically", "a weaker check")]:
            with self.subTest(after):
                self.assertEqual(self.difference(plain, after), why)
