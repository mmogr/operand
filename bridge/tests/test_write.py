"""How a product with a negative number is written: the number whole, and not
as −1 times its size, wherever the product is and whatever gave it."""

import json
import unittest

import sympy

from bridge import build, coding, rows, write
from bridge.tests import replies

X, Y = sympy.Symbol("x"), sympy.Symbol("y")
INFINITY = ["constant", "infinity"]
TWICE = ["mul", -2, "x"]


def reply(operation, expression, *arguments):
    """The first form of the reply to a request."""
    written = [json.dumps(value, separators=(",", ":")) for value in (expression, list(arguments))]
    data = '{"version":6,"operation":"%s","expression":%s,"arguments":%s}' % (operation, *written)
    return json.loads(replies.reply(data.encode("utf-8")))["forms"][0]["expression"]


class WriteTests(unittest.TestCase):
    def test_a_negative_number_in_a_product_is_whole_and_reads_back_as_the_same(self):
        for value, structure in [
            (-2 * X, TWICE),
            (-X, ["mul", -1, "x"]),
            (-X / 2, ["div", ["mul", -1, "x"], 2]),
            (-3 * X / 2, ["div", ["mul", -3, "x"], 2]),
            (-2 * X * Y, ["mul", -2, "x", "y"]),
            (-2 * sympy.sqrt(2), ["mul", -2, ["sqrt", 2]]),
            (1 - 2 * X, ["add", 1, TWICE]),
            (9 - 8 * X, ["add", 9, ["mul", -8, "x"]]),
            (X ** 2 - 2 * X, ["add", ["pow", "x", 2], TWICE]),
            (3 * X - 2 * Y, ["add", ["mul", 3, "x"], ["mul", -2, "y"]]),
            (3 ** (-2 * X + Y), ["pow", 3, ["add", TWICE, "y"]]),
            ((1 - 2 * X) / Y, ["div", ["add", 1, TWICE], "y"]),
            (sympy.log(1 - 2 * X), ["ln", ["add", 1, TWICE]]),
            (sympy.Function("f")(-2 * X), ["f", TWICE]),
            (sympy.ImmutableMatrix([[-2 * X, 1], [0, -X]]), ["matrix", [TWICE, 1], [0, ["mul", -1, "x"]]]),
        ]:
            with self.subTest(str(value)):
                self.assertEqual(write.write(value), structure)
                self.assertEqual(build.build(coding.structure(structure)), value)
        self.assertEqual(write.write(sympy.Float("-0.5", 3) * X), ["mul", ["decimal", -500, 3], "x"])

    def test_a_power_is_written_for_the_app_to_read_it_as_what_it_is_where_that_is_asked(self):
        a, third, sixth = sympy.Symbol("a"), sympy.Rational(1, 3), ["root", "a", 6]
        root, principal = rows.OddRoot(a, 3), a ** (2 * third)
        # An odd root as the app reads one is a root, and its whole power the power to that fraction.
        for read in (False, True):
            with self.subTest(read=read):
                self.assertEqual(write.write(root, read), ["root", "a", 3])
                self.assertEqual(write.write(root ** 2, read), ["pow", "a", ["div", 2, 3]])
                self.assertEqual(write.write(1 / root ** 4, read), ["div", 1, ["pow", "a", ["div", 4, 3]]])
                self.assertEqual(write.write(sympy.sqrt(root), read), ["sqrt", ["root", "a", 3]])
        # SymPy's own power is the principal one, which the app would read as the real one: as it stands
        # for solve, whose answers are to be read so, and otherwise a whole power of a root of twice the index.
        self.assertEqual(write.write(principal), ["pow", "a", ["div", 2, 3]])
        self.assertEqual(write.write(principal, True), ["pow", sixth, 4])
        self.assertEqual(write.write(1 / principal, True), ["div", 1, ["pow", sixth, 4]])
        self.assertEqual(write.write(sympy.Pow(-1, third)), ["root", -1, 3])
        self.assertEqual(write.write(sympy.Pow(-1, third), True), ["pow", ["root", -1, 6], 2])
        # And whatever SymPy joins as a quotient is written: ⁶√a·x over y/⁶√a has a^(1/3) above.
        x, y = X, Y
        joined = sympy.Mul(a ** (third / 2) * x, 1 / (y / a ** (third / 2)), evaluate=False)
        self.assertEqual(write.write(joined, True), ["div", ["mul", ["pow", sixth, 2], "x"], "y"])
        # What is never a real number below 0 is read as it is.
        for value, structure in (((a ** 2 + 1) ** third, ["root", ["add", ["pow", "a", 2], 1], 3]),
                                 (sympy.Integer(2) ** third, ["root", 2, 3]),
                                 (sympy.I ** third, ["root", ["constant", "i"], 3]),
                                 (sympy.sqrt(a) ** third, sixth), (a ** (3 * third / 2), ["sqrt", "a"])):
            with self.subTest(value):
                self.assertEqual(write.write(value, True), structure)
        # A sum with odd roots in it has the order it would have were each SymPy's own power.
        self.assertEqual(write.write(3 * root ** 2 + 3 * root + a + 1, True),
                         write.write(3 * a ** (2 * third) + 3 * a ** third + a + 1))
        self.assertEqual(write.write(root * a ** (third / 2) * x, True), ["mul", sixth, ["root", "a", 3], "x"])

    def test_what_a_line_works_out_has_it_whole(self):
        for operation in ("simplify", "expand", "factor"):
            with self.subTest(operation):
                worked = reply(operation, ["add", 9, ["mul", -1, ["mul", "x", 8]]])
                self.assertEqual(worked, ["add", 9, ["mul", -8, "x"]])

    def test_the_numbers_sympy_holds_apart_stay_apart_and_infinity_has_its_sign_apart(self):
        held = sympy.Mul(-1, 2, X, evaluate=False)
        self.assertEqual(write.write(held), ["mul", -1, 2, "x"])
        self.assertEqual(write.write(sympy.Mul(-2, 3, X, evaluate=False)), ["mul", -2, 3, "x"])
        self.assertEqual(write.write(-sympy.oo * X), ["mul", -1, INFINITY, "x"])
