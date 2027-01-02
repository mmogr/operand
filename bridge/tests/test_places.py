"""The cases of one equation and those of the same with another beside it (places.py): they are the same."""

import json
import unittest

import sympy

import bridge
from bridge import build, cases, coding, places
from bridge.tests.test_coding import request
from bridge.tests.test_whole import OF_A_LOAN, WORKED, add, eq, mul, over


def replied(expression, argument):
    data = request(json.dumps(expression, separators=(",", ":")), "solve", json.dumps(argument, separators=(",", ":")))
    answer = bridge.reply(data)
    return None if "failed" in json.loads(answer) else cases.decoded(coding.request(data), answer)


def said(found):
    """Where each case holds and what is so there, of the first unknown alone, and whether they are all."""
    each, is_whole = found
    return [(case.get("where", []), case["failed"] if "failed" in case else first(case)) for case in each], is_whole


def first(case):
    """The number an unknown is, multiplied out, or that it is every one, which a system says by a letter of its own."""
    form = case["forms"][0]["expression"]
    value = (form[1] if form[0] == "system" else form)[2]
    return "every-number" if isinstance(value, list) and value[0] == "free" else sympy.cancel(sympy.together(build.build(value)))


# A system does not say that an integral has no value where a letter in it is 0, and says others are not given, and says of
# aᵇ that a is not 0, where solve of one equation says nothing.
OF_THEIR_OWN = [("x", ["integral", over("t", "c"), "t", 0, 1]), (mul(add(["pow", "a", "b"], ["pow", "b", "a"]), "x"), 1)]


class BothWaysTests(unittest.TestCase):
    def test_an_equation_has_the_cases_it_has_with_another_beside_it(self):
        taken = 0
        for left, right, variable, _ in WORKED + OF_A_LOAN:
            if (left, right) in OF_THEIR_OWN:
                continue
            beside = replied(["system", eq(left, right), eq("w", 1)], ["list", variable, "w"])
            if beside is None:
                continue
            taken += 1
            with self.subTest(left=left, right=right):
                self.assertEqual(said(beside), said(replied(eq(left, right), variable)))
        self.assertGreater(taken, 15)


class GivenTests(unittest.TestCase):
    def test_a_letter_that_is_a_number_once_another_is_given_is_written_as_one(self):
        # a = 2/(c − 1), and c = √3.
        a, c = sympy.symbols("a c", real=True)
        there = places.Place({a: 2 / (c - 1)}).giving(c, sympy.sqrt(3))
        self.assertEqual(there.fixed, {a: 1 + sympy.sqrt(3), c: sympy.sqrt(3)})


if __name__ == "__main__":
    unittest.main()
