"""That the structure of an equation gives every solution it has, for each way
an equation of several pieces is made one of one, and that a number the
equation has no value at is none."""

import random
import unittest

import mpmath as mp

from solving import text, truth
from solving.values import Unread

# An equation and its solutions, or the real ones where they have no end.
SOLVED = """
    (ln(x) + 1)^2 = 4 | exp(1), exp(-3)
    2*ln(x) - log(x)*ln(10) = 3 | exp(3)
    1/2*ln(x) + ln(x + 1) = ln(2) | 1
    ln(x) + ln(x - 1) + ln(x - 2) = ln(6) | 3
    ℯ^(2*x) - 3*ℯ^x + 2 = 0 | 0, ln(2)
    4^x + 6^x = 9^x | ln((1 + sqrt(5))/2)/ln(3/2)
    3*2^x = 5^(x - 1) | ln(15)/ln(5/2)
    ℯ^x + sinh(x) = 1 | ln((1 + 2)/3)
    x + 3*sqrt(x) = 10 | 4
    x^(2/3) - x^(1/3) = 6 | 27, -8
    sqrt(x) + sqrt(x + 5) + sqrt(x + 12) = 9 | 4
    sqrt(4/x) + sqrt(x) = 3 | 1, 4
    root(x, 3) = sqrt(x) | 0, 1
    abs(x - 1) + abs(x + 2) = 5 | -3, 2
    abs(x - 1) = 2*x | 1/3
    x*ln(x) = 2*x | exp(2)
    (ℯ^x - 2)*(x - 7) = 0 | ln(2), 7
    sqrt(ln(x)) + ln(x) = 2 | exp(1)
    sec(x) = 2 | π/3, -π/3
"""


class TruthTests(unittest.TestCase):
    def test_the_structure_gives_the_solutions(self):
        for line in SOLVED.strip().split("\n"):
            asked, wanted = (part.strip() for part in line.split("|"))
            with self.subTest(asked):
                equation, name = text.question(asked + " ; x")
                found, *_ = truth.structural(equation, name, {})
                found = [z for z in found if truth.is_real(z) and (abs(z) < 3.2 or not asked.startswith("sec"))]
                wanted = [truth.value(text.read(one), {}) for one in wanted.split(", ")]
                self.assertEqual(len(found), len(wanted), found)
                for z in wanted:
                    self.assertTrue(any(truth.near(z, other) for other in found), z)

    def test_the_search_finds_what_the_structure_does_not_read(self):
        equation, name = text.question("x*ℯ^x = 1 ; x")
        with self.assertRaises(Unread):
            truth.structural(equation, name, {})
        found = truth.truth(equation, name, {}, random.Random(1))
        self.assertFalse(found.read)
        self.assertTrue(any(truth.near(z, mp.lambertw(1)) for z in found.solutions))

    def test_a_solution_with_numbers_for_the_names(self):
        equation, _ = text.question("A = P*ℯ^(r*t) ; r")
        found, *_ = truth.structural(equation, "r", {"A": 8, "P": 2, "t": 5})
        self.assertTrue(any(truth.near(mp.log(4) / 5, z) for z in found))

    def test_a_number_with_no_value_beside_it_is_no_solution(self):
        equation, name = text.question("(x^2 - 1)/(x - 1) = 2 ; x")
        self.assertEqual(truth.truth(equation, name, {}, random.Random(1)).solutions, [])
