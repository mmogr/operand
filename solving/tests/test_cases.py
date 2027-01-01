"""The judge of answers in cases, on ones known to be right and known to be wrong, each worked out by hand: a case that is
wrong at an edge, two that hold together, and one that is left out and not said to be."""

import unittest

from solving import cases, text

RIGHT = """
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || ! no-solution ; only where a = 0 and b ≠ 0 || ! every-number ; only where a = 0 and b = 0
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || others not given
    a*exp(x) = 0 ; x | ! no-solution ; only where a ≠ 0 || ! every-number ; only where a = 0
    a/x = 0 ; x | ! no-solution ; only where a ≠ 0 || x = 0 ; symbolically ; every-number-except ; only where a = 0
    2^x = a ; x | x = ln(a)/ln(2) ; symbolically ; real-solutions-only ; only where a > 0 || ! no-real-solution ; only where a ≤ 0
    x^2 = a ; x | x = sqrt(a), x = -sqrt(a) ; symbolically
    (a^2 - b^2)*x = 1 ; x | x = 1/(a^2 - b^2) ; symbolically ; only where a^2 - b^2 ≠ 0 || ! no-solution ; only where a^2 - b^2 = 0
    x/a + y/b = 1 ; y | y = b*(a - x)/a ; symbolically ; only where a ≠ 0 and b ≠ 0 || ! not-defined ; only where a*b = 0
    x/a = x/a ; x | ! every-number ; only where a ≠ 0 || ! not-defined ; only where a = 0
    A = P*exp(r*t) ; t | t = ln(A/P)/r ; symbolically ; real-solutions-only ; only where A/P > 0 and r ≠ 0 || ! no-solution ; only where r = 0 and A ≠ P || ! every-number ; only where A = P and r = 0 || others not given
    A = P*(1 + r*t) ; P | P = A/(r*t + 1) ; symbolically ; only where r*t + 1 ≠ 0 || ! no-solution ; only where r = (-1)/t and A ≠ 0 || ! every-number ; only where A = 0 and r = (-1)/t
    ln(a*x) = 0 ; x | x = 1/a ; symbolically ; only where a ≠ 0 || ! not-defined ; only where a = 0
"""

# Right too, at letters that no decimal is: each was called false for what 50 digits of one leave.
AT_A_BOUND = """
    ln(p - root(2, 3) - ℯ)*x = 1 ; x | x = 1/ln(p - ℯ - root(2, 3)) ; symbolically ; only where p ≠ 1 + root(2, 3) + ℯ and p ≠ root(2, 3) + ℯ || ! no-solution ; only where p = 1 + root(2, 3) + ℯ || ! not-defined ; only where p = root(2, 3) + ℯ
    (ℯ^(a/(x + p)) - 4)*(sqrt(m*x) - 8) = 0 ; x | x = 64/m ; symbolically ; only where a = 0 and m ≠ 0 and m*p ≠ -64 || ! no-solution ; only where a = 0 and m = (-64)/p || others not given
    k*atanh((x + 1/3)/0.25) = b ; x | ! no-solution ; only where k = 0 and b ≠ 0 || x = (-7)/12, x = (-1)/12 ; symbolically ; every-number-except ; only where b = 0 and k = 0 || others not given
"""

# Each as one of those, and wrong at the bound or a millionth beside it.
FALSE_AT_A_BOUND = """
    ln(p - root(2, 3) - ℯ)*x = 1 ; x | x = 1/ln(p - ℯ - root(2, 3)) ; symbolically ; only where p ≠ 1 + root(2, 3) + ℯ and p ≠ root(2, 3) + ℯ || ! every-number ; only where p = 1 + root(2, 3) + ℯ || ! not-defined ; only where p = root(2, 3) + ℯ | every number said
    ln(p - root(2, 3) - ℯ)*x = 1 ; x | ! no-solution ; only where p = 1.000001 + root(2, 3) + ℯ || others not given | no-solution said, and there is
    (ℯ^(a/(x + p)) - 4)*(sqrt(m*x) - 8) = 0 ; x | x = 64/m ; symbolically ; only where a = 0 and m ≠ 0 || others not given | a solution listed is none
    (ℯ^(a/(x + p)) - 4)*(sqrt(m*x) - 8) = 0 ; x | ! no-solution ; only where a = 0 and m = (-64.000001)/p || others not given | no-solution said, and there is
    k*atanh((x + 1/3)/0.25) = b ; x | x = (-7)/12, x = (-1)/13 ; symbolically ; every-number-except ; only where b = 0 and k = 0 || others not given | has a value there
"""

FALSE = """
    a*x = b ; x | x = b/a ; symbolically || others not given | has no value
    a*exp(x) = 0 ; x | ! no-solution || others not given | every number solves it
    a/x = 0 ; x | ! no-solution || others not given | every number solves it
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || ! no-solution ; only where a = 0 and b ≠ 0 | left out
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || ! every-number ; only where a = 0 and b = 0 | left out
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || ! no-solution ; only where a = 0 || others not given | every number solves it
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || ! no-solution ; only where b ≠ 0 || others not given | two cases hold together
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || ! every-number ; only where a = 0 | every number said
    a*x = b ; x | x = b/a ; symbolically ; only where a ≠ 0 || ! not-defined ; only where a = 0 | it has one
    a/x = b/x ; x | ! no-solution ; only where a ≠ b || x = 1 ; symbolically ; every-number-except ; only where a = b | has a value there
    2^x = a ; x | x = ln(a)/ln(2) ; symbolically ; real-solutions-only ; only where a > 0 || ! no-real-solution ; only where a < 0 | left out
    2^x = a ; x | x = ln(a)/ln(2) ; symbolically ; real-solutions-only ; only where a ≥ 0 || ! no-real-solution ; only where a < 0 | has no value
    x^2 = a ; x | x = sqrt(a) ; symbolically | missing
    a*x^2 + b*x = 0 ; x | x = 0, x = (-b)/a ; symbolically ; only where a ≠ 0 || ! every-number ; only where a = 0 and b = 0 || ! no-solution ; only where a = 0 and b ≠ 0 | at a = 0
"""


def lines(table):
    return [[part.strip() for part in line.replace(" || ", "\t").split(" | ")] for line in table.strip().splitlines()]


def judged(question, reply):
    return cases.judged(*text.question(question), reply)


class CasesTests(unittest.TestCase):
    def test_right_answers_are_right(self):
        for question, reply in lines(RIGHT):
            with self.subTest(question):
                found = judged(question, reply.replace("\t", " || "))
                self.assertEqual((found.kind, found.why, found.never), ("right", (), 0))

    def test_wrong_answers_are_false_and_why_is_said(self):
        for question, reply, why in lines(FALSE):
            with self.subTest(question, reply=reply):
                found = judged(question, reply.replace("\t", " || "))
                self.assertEqual(found.kind, "false")
                self.assertTrue(any(why in each for each in found.why), found.why)

    def test_an_answer_at_a_bound_that_no_decimal_is_is_held_to_the_bound_itself(self):
        for question, reply in lines(AT_A_BOUND):
            with self.subTest(question):
                found = judged(question, reply.replace("\t", " || "))
                self.assertEqual((found.kind, found.why), ("right", ()))
        for question, reply, why in lines(FALSE_AT_A_BOUND):
            with self.subTest(question, reply=reply):
                found = judged(question, reply.replace("\t", " || "))
                self.assertTrue(any(why in each for each in found.why), found)

    def test_a_case_no_numbers_meet_is_counted(self):
        found = judged("a*x = b ; x", "x = b/a ; symbolically ; only where a ≠ 0 || ! no-solution ; only where a = 0 and a > 1 || others not given")
        self.assertEqual((found.kind, found.never), ("right", 1))

    def test_an_answer_of_numbers_alone_and_a_refusal_are_judged_as_they_were(self):
        self.assertEqual(judged("x = 1 ; x", "x = 1 ; symbolically").kind, "right")
        self.assertEqual(judged("x^2 = 1 ; x", "x = 1 ; symbolically").kind, "false")
        self.assertEqual(judged("a*x = b ; x", "! cannot-solve").kind, "refused")

    def test_a_reply_is_read_from_its_text_and_written_as_it(self):
        for table in (RIGHT, FALSE):
            for _, reply, *_ in lines(table):
                reply = reply.replace("\t", " || ")
                self.assertEqual(cases.written(*cases.read(reply)), reply)

    def test_two_answers_differ_by_a_case_or_by_saying_there_are_more(self):
        one = "x = b/a ; symbolically ; only where a ≠ 0"
        none = "! no-solution ; only where a = 0"
        self.assertEqual(cases.difference(one + " || " + none, one + " || " + none), "")
        self.assertIn("cases", cases.difference(one + " || others not given", one + " || " + none))
        self.assertIn("said not to be", cases.difference(one, one + " || others not given"))
        self.assertNotEqual(cases.difference(one, one.replace("a ≠ 0", "a ≠ 1")), "")


if __name__ == "__main__":
    unittest.main()
