"""An exact number stays one: what is typed with no decimal in it is built
with no floating-point number in it, and no reply says a decimal is exact.
Held for every power of a small whole number to a small fraction, each
function and operation of a few fractions, and every request of
fixtures/expressions.json."""

import json
import unittest

import sympy

import bridge
from bridge import build, coding, samples, sentences
from bridge.tests import fixture

EXPONENTS = [(over, under) for under in range(1, 8) for over in range(-7, 8) if sympy.gcd(over, under) == 1]
NUMBERS = [-8, -3, -1, 0, 1, 2, 27, ["div", -8, 27], ["div", 1, 3], ["mul", -1, ["sqrt", 2]],
           ["add", 1, ["mul", -1, ["constant", "pi"]]]]
CUBE = ["div", -1, 3]


def structure(value):
    return coding.structure(json.loads(json.dumps(value)))


def asked(operation, expression, *arguments):
    """The reply, read, to a request, or with an `operation` of None to one
    for the other forms of a result."""
    written = [json.dumps(value, separators=(",", ":")) for value in (expression, list(arguments))]
    data = '{"version":3,"forms":%s}' % written[0] if operation is None else \
        '{"version":3,"operation":"%s","expression":%s,"arguments":%s}' % (operation, *written)
    return json.loads(bridge.reply(data.encode("utf-8")))


def first(reply):
    return reply["forms"][0]["expression"], reply["forms"][0]["approximate"]


def holds_decimal(expression):
    return isinstance(expression, list) and (expression[0] == "decimal" or any(map(holds_decimal, expression)))


class ExactTests(unittest.TestCase):
    def assertExact(self, reply, asked_for):
        """That no form said to be exact has a decimal in it. Every failure
        is a sentence, with no form."""
        for form in reply.get("forms", []):
            self.assertTrue(form["approximate"] or not holds_decimal(form["expression"]), (asked_for, form))

    def test_an_odd_root_to_a_negative_power_is_the_exact_real_number(self):
        for expression, exact in [
            (["pow", -8, CUBE], ["div", -1, 2]), (["pow", -8, ["div", -2, 3]], ["div", 1, 4]),
            (["root", -8, -3], ["div", -1, 2]), (["pow", -8, ["div", -5, 3]], ["div", -1, 32]),
            (["pow", ["div", -8, 27], CUBE], ["div", -3, 2]), (["pow", -8, ["div", 1, 3]], -2),
            (["pow", -1, ["div", -3, 7]], -1),
        ]:
            with self.subTest(expression):
                self.assertEqual(first(asked("simplify", expression)), (exact, False))

    def test_one_that_is_not_rational_keeps_its_form_and_its_decimal_has_thirty_digits(self):
        forms = asked("simplify", ["pow", -3, CUBE])["forms"] + asked(None, ["pow", -3, CUBE])["forms"][1:]
        self.assertEqual([form["approximate"] for form in forms], [False, True], forms)
        exact, decimal = (build.build(structure(form["expression"])) for form in forms)
        third = sympy.Pow(3, sympy.Rational(-1, 3))
        self.assertEqual(sympy.simplify(exact + third), 0)
        self.assertLess(abs(decimal + sympy.N(third, 60)), sympy.Rational(1, 10 ** 30))

    def test_no_power_function_or_operation_of_exact_numbers_is_built_with_a_float(self):
        cases = [["pow", number, ["div", *exponent]] for number in NUMBERS for exponent in EXPONENTS]
        cases += [["root", number, index] for number in NUMBERS for index in (-5, -3, -2, 2, 3, 5)]
        cases += [[name, number] for name in build.FUNCTIONS for number in NUMBERS if name != "besselj"]
        cases += [[head, number, 3] for head in ("add", "mul", "div") for number in NUMBERS]
        for case in cases:
            with self.subTest(case):
                try:
                    built = build.build(structure(case))
                except (coding.Refused, sentences.Failed):
                    # As 0 to a negative power, which has no value.
                    continue
                self.assertFalse(built.has(sympy.Float), built)

    def test_no_reply_says_a_decimal_is_exact(self):
        for number in NUMBERS:
            for exponent in EXPONENTS:
                power = ["pow", number, ["div", *exponent]]
                for operation in ("simplify", None):
                    self.assertExact(asked(operation, power), power)
        for section in ("requests", "forms"):
            for name, values in fixture.sections()[section]:
                self.assertExact(json.loads(bridge.reply(values["request"])), name)

    def test_solve_and_its_check_take_such_a_power_exactly(self):
        power = ["pow", -8, CUBE]
        for equation, root in [
            (["eq", ["mul", "x", power], 1], -2), (["eq", ["pow", "x", CUBE], ["div", -1, 2]], -8),
            (["eq", ["mul", "x", ["pow", -3, CUBE]], 1], ["mul", -1, ["root", 3, 3]]),
        ]:
            with self.subTest(equation):
                reply = asked("solve", equation, "x")
                self.assertEqual(first(reply), (["eq", "x", root], False))
                self.assertEqual(reply["checked"], "symbolically")
        # Its real root, -3^(-1/9), and no failed check.
        reply = asked("solve", ["eq", ["pow", "x", 3], ["pow", -3, CUBE]], "x")
        self.assertExact(reply, "x³")
        self.assertNotIn("failed", reply)

    def test_an_integral_and_its_check_take_such_a_power_exactly(self):
        for integrand, exact in [
            (["mul", ["pow", -8, CUBE], "x"], ["div", ["mul", -1, ["pow", "x", 2]], 4]),
            (["pow", "x", CUBE], ["div", ["mul", 3, ["pow", "x", ["div", 2, 3]]], 2]),
        ]:
            with self.subTest(integrand):
                reply = asked("integrate", integrand, "x")
                self.assertEqual((first(reply), reply["checked"]), ((exact, False), "symbolically"))
        self.assertFalse(asked("integrate", ["mul", ["pow", -3, CUBE], "x"], "x")["forms"][0]["approximate"])

    def test_a_sample_of_an_odd_root_of_a_negative_number_has_all_its_digits(self):
        x = sympy.Symbol("x")
        for over, under in EXPONENTS:
            if under % 2 and under > 1:
                for size in (sympy.Integer(3), sympy.Rational(8017, 7), sympy.Rational(2, 19)):
                    power = sympy.Rational(over, under)
                    found = samples.settled(sympy.Pow(x, power), {x: -size}, samples.MAXIMUM)
                    exact = (-1 if over % 2 else 1) * sympy.N(sympy.Pow(size, power), 60)
                    self.assertLess(abs(found - exact), abs(exact) * sympy.Rational(1, 10 ** 40), (over, under, size))


if __name__ == "__main__":
    unittest.main()
