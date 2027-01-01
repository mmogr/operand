"""An answer with a root in a root is written without the outer one, where it can be and is no longer for it."""

import unittest

import sympy

from bridge import lengths, nested
from bridge.tests.test_areas import reply
from bridge.tests.test_operations import Draws, value

X = sympy.Symbol("x")
PI, TWO = ["constant", "pi"], ["sqrt", 2]
SQUARE = ["pow", ["sin", "x"], 2]


def sum_of(number, times, root):
    return ["add", number, ["mul", times, ["sqrt", root]]]


def nesting(structure, is_inside=False):
    """How many roots in a structure have a root in what they are of."""
    if not isinstance(structure, list):
        return 0
    is_root = structure[0] in ("sqrt", "root") or structure[0] == "pow" and isinstance(structure[2], list)
    return int(is_root and is_inside) + sum(nesting(part, is_inside or is_root) for part in structure[1:])


def form(line, operation="simplify", arguments=""):
    return reply(line, operation, arguments)["forms"][0]["expression"]


class NestedTests(unittest.TestCase):
    def test_a_root_of_a_number_with_a_root_is_written_without_the_outer_one(self):
        one = ["add", 1, TWO]
        for line, plain in ((["sqrt", sum_of(3, 2, 2)], one), (["root", sum_of(7, 5, 2), 3], one),
                            (["root", sum_of(17, 12, 2), 4], one), (["root", sum_of(41, 29, 2), 5], one),
                            (["root", sum_of(7, -5, 2), 3], ["add", 1, ["mul", -1, TWO]]),
                            (["pow", sum_of(3, 2, 2), ["div", 3, 2]], ["add", 7, ["mul", 5, TWO]]),
                            (["div", 1, ["sqrt", sum_of(3, -2, 2)]], one),
                            (["root", ["add", ["mul", 9, ["sqrt", 3]], ["mul", 11, TWO]], 3], ["add", TWO, ["sqrt", 3]]),
                            (["add", ["sqrt", sum_of(5, 2, 6)], ["sqrt", sum_of(5, -2, 6)]], ["mul", 2, ["sqrt", 3]]),
                            (["add", ["root", sum_of(2, 1, 5), 3], ["root", sum_of(2, -1, 5), 3]], 1),
                            (["sqrt", ["add", 1, ["sqrt", sum_of(3, 2, 2)]]], ["sqrt", ["add", TWO, 2]]),
                            (["sin", ["sqrt", sum_of(3, 2, 2)]], ["sin", one]),
                            (["add", 5, ["div", ["mul", -1, TWO], ["sqrt", sum_of(7, -1, 33)]]],
                             ["add", 5, ["div", ["add", ["mul", -1, ["sqrt", 11]], ["mul", -1, ["sqrt", 3]]], 4]]),
                            (["add", ["div", "x", ["sqrt", sum_of(3, -2, 2)]], ["mul", "x", ["sqrt", sum_of(3, -2, 2)]]],
                             ["mul", 2, TWO, "x"])):
            with self.subTest(line):
                self.assertEqual(form(line), plain)

    def test_the_terms_of_an_integral_that_cancel_do(self):
        beside = ["add", 1, SQUARE]
        for line, high, plain in ((["div", 1, beside], ["mul", 2, PI], ["mul", TWO, PI]),
                                  (["div", 1, ["add", 1, ["mul", 2, SQUARE]]], PI, ["div", ["mul", ["sqrt", 3], PI], 3])):
            with self.subTest(line):
                self.assertEqual(form(["integral", line, "x", 0, high]), plain)
        part = form(["integral", ["div", 1, beside], "x", 0, 5])
        self.assertEqual(nesting(part), 0)
        # Worked out by Simpson's rule on 4,000 parts, with none of the bridge.
        self.assertAlmostEqual(value(part, {}).real, simpson(lambda x: 1 / (1 + sympy.sin(x) ** 2), 5), 9)

    def test_so_are_the_solutions_of_an_equation(self):
        minus = ["add", ["mul", -1, TWO], -1]
        self.assertEqual(form(["eq", ["pow", "x", 2], sum_of(3, 2, 2)], "solve", '"x"'),
                         ["list", ["eq", "x", minus], ["eq", "x", ["add", 1, TWO]]])
        four = form(["eq", ["add", ["pow", "x", 4], ["mul", -10, ["pow", "x", 2]], 1], 0], "solve", '"x"')
        self.assertEqual((len(four), nesting(four)), (5, 0))
        turned = form(["eq", ["add", ["pow", "x", 4], ["mul", 10, ["pow", "x", 2]], 1], 0], "solve", '"x"')
        self.assertEqual((len(turned), nesting(turned)), (5, 0))
        # (√6 − √14)/2 is no longer than −√(5 − √21), and the other three are: all four stay.
        stays = form(["eq", ["add", ["pow", "x", 4], ["mul", -10, ["pow", "x", 2]], 4], 0], "solve", '"x"')
        self.assertEqual((len(stays), nesting(stays)), (5, 4))
        # A root in a root that has no other writing is written as it was, though another way of it is as short.
        fifth = [sympy.Eq(X, times * sympy.sqrt(sympy.Rational(5, 8) - sympy.sqrt(5) / 8)) for times in (sympy.I, -sympy.I)]
        self.assertEqual(nested.plain(fifth), fifth)
        # Every member of a family.
        self.assertEqual(nesting(form(["eq", ["cos", "x"], ["sqrt", sum_of(3, -2, 2)]], "solve", '"x"')), 0)

    def test_so_are_a_matrix_its_inverse_and_its_eigenvalues(self):
        root, one = ["sqrt", sum_of(3, 2, 2)], ["add", 1, TWO]
        self.assertEqual(form(["matrix", [root, "x"], [1, 2]]), ["matrix", [one, "x"], [1, 2]])
        self.assertEqual(form(["matrix", [root, 1], [0, 1]], "inverse"),
                         ["matrix", [["add", -1, TWO], ["add", 1, ["mul", -1, TWO]]], [0, 1]])
        self.assertEqual(form(["matrix", [0, sum_of(3, 2, 2)], [1, 0]], "eigenvalues"),
                         ["list", ["add", ["mul", -1, TWO], -1], one])

    def test_one_with_no_other_writing_or_a_longer_one_stays(self):
        for number in (sum_of(2, 1, 2), sum_of(2, 1, 3), sum_of(1, 1, 3), ["add", "x", ["mul", 2, ["sqrt", ["add", "x", -1]]]]):
            self.assertEqual(nesting(form(["sqrt", number])), 1, number)
        self.assertEqual(form(["root", sum_of(17, 12, 2), 3])[0], "root")

    def test_what_has_none_is_the_same_object(self):
        for one in (sympy.sqrt(2) + X, sympy.sqrt(X + sympy.sqrt(X)), sympy.sqrt(sympy.sqrt(2) + 2), sympy.Integer(3),
                    sympy.Matrix([[X, 1]]), sympy.Eq(X, sympy.sqrt(3)), sympy.sqrt(3 + 2 * sympy.sqrt(2)) * 0.5):
            self.assertIs(nested.plain(one), one)

    def test_the_root_that_is_found_is_the_one_that_was_written(self):
        # √(3 − 2√2) is √2 − 1 and not 1 − √2, and that of −3 − 2√2 is i(1 + √2).
        for number, index in ((3 - 2 * sympy.sqrt(2), 2), (-3 - 2 * sympy.sqrt(2), 2), (17 - 12 * sympy.sqrt(2), 4),
                              (1 + 2 * sympy.sqrt(2) * sympy.I, 2), (99 - 70 * sympy.sqrt(2), 6)):
            found = nested._without(number, index)
            self.assertIsNotNone(found, number)
            self.assertLess(abs(sympy.N(found - number ** sympy.Rational(1, index), 30)), 1e-25, number)

    def test_drawn_roots_are_the_same_numbers_and_no_longer(self):
        draws, changed = Draws(5710), 0
        for _ in range(60):
            inside, one, other = draws.choice((2, 3, 5, 6, 7)), draws.choice((1, 2, 3, -1, -2)), draws.choice((1, 2, -1, -3))
            index = draws.choice((2, 2, 3, 4))
            number = sympy.expand((one + other * sympy.sqrt(inside)) ** index) + draws.choice((0, 0, 0, 1))
            line = number ** sympy.Rational(1, index) * draws.choice((1, 2, sympy.sqrt(2))) + draws.choice((0, 3, sympy.sqrt(inside)))
            found = nested.plain(line)
            changed += found != line
            with self.subTest(line):
                self.assertLess(abs(sympy.N(found - line, 30)), 1e-20)
                self.assertTrue(lengths.is_as_short(found, line))
        self.assertGreater(changed, 25)


def simpson(line, high, parts=4000):
    step = high / parts
    return float(sum((1 if place in (0, parts) else 2 + 2 * (place % 2)) * line(sympy.Float(place * step)) for place in range(parts + 1))
                 * step / 3)


if __name__ == "__main__":
    unittest.main()
