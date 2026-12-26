"""The judge on answers known to be right and known to be wrong, each worked
out by hand: at the edges of each function's range, on the cuts of the
logarithm and the roots, and with other names."""

import unittest

from solving import judge, text

RIGHT = """
    ln(x) = 2 ; x                          | x = ℯ^2 ; symbolically
    ln(x) = π*ⅈ ; x                        | x = -1 ; symbolically
    ln(x) = -π*ⅈ ; x                       | ! no-solution
    ln(x) = 4*ⅈ ; x                        | ! no-solution
    ln(x)^2 = -π^2 ; x                     | x = -1 ; symbolically
    ln(x) + ln(x^2 - 3) = 0 ; x            | x = 2*cos(π/9) ; symbolically
    ln(x - 1) - ln(x + 1) = π*ⅈ ; x        | x = 0 ; symbolically
    ln(x) = ln(x + 1) ; x                  | ! no-solution
    ln(x)/ln(x) = 2 ; x                    | ! no-solution
    sqrt(x) = ⅈ ; x                        | x = -1 ; symbolically
    sqrt(x) = -1 ; x                       | ! no-solution
    sqrt(x) = -ⅈ ; x                       | ! no-solution
    sqrt(x^2 - 9) = sqrt(x - 3) ; x        | x = -2, x = 3 ; symbolically
    sqrt(2*x + 3) - sqrt(x + 1) = 1 ; x    | x = -1, x = 3 ; symbolically
    sqrt(x + 4) = x + 4 ; x                | x = -4, x = -3 ; symbolically
    x*sqrt(x + 1) = 0 ; x                  | x = -1, x = 0 ; symbolically
    (sqrt(x) - 2)/(x - 4) = 1/4 ; x        | ! no-solution
    root(x, 3) = -2 ; x                    | x = -8 ; symbolically
    x^(2/3) = 4 ; x                        | x = -8, x = 8 ; symbolically
    sqrt(x^(2/3)) = 2 ; x                  | x = -8, x = 8 ; symbolically
    root(x, 4) = -ⅈ ; x                    | ! no-solution
    asin(x) = π/2 ; x                      | x = 1 ; symbolically
    asin(x) = -π/2 ; x                     | x = -1 ; symbolically
    asin(x) = 2 ; x                        | ! no-solution
    asin(x) = 2*ⅈ ; x                      | x = ⅈ*sinh(2) ; symbolically
    acos(x) = 0 ; x                        | x = 1 ; symbolically
    acos(x) = π ; x                        | x = -1 ; symbolically
    acos(x) = -1 ; x                       | ! no-solution
    atan(x) = π/2 ; x                      | ! no-solution
    atan(x) = 2 ; x                        | ! no-solution
    acosh(x) = 0 ; x                       | x = 1 ; symbolically
    acosh(x) = -1 ; x                      | ! no-solution
    acosh(x) = π*ⅈ ; x                     | x = -1 ; symbolically
    asinh(x) = π*ⅈ/2 ; x                   | x = ⅈ ; symbolically
    asinh(x) = 2*ⅈ ; x                     | ! no-solution
    tanh(x) = 1 ; x                        | ! no-solution
    tanh(x) = 1/3 ; x                      | x = atanh(1/3) ; symbolically ; real-solutions-only
    cosh(x) = 1/2 ; x                      | ! no-real-solution
    ℯ^x = 0 ; x                            | ! no-solution
    ℯ^x = 5 ; x                            | x = ln(5) ; symbolically ; real-solutions-only
    ℯ^(4*ln(x)) = -4 ; x                   | x = -1 - ⅈ, x = -1 + ⅈ, x = 1 - ⅈ, x = 1 + ⅈ ; symbolically
    abs(x - 1) = 2 ; x                     | x = -1, x = 3 ; symbolically ; real-solutions-only
    abs(x - 1) = -2 ; x                    | ! no-solution
    x^2 = 2 ; x                            | x ≈ -1.4142135623730950488016887242, x ≈ 1.4142135623730950488016887242 ; numerically
    x^3 = 8 ; x                            | x = 2 ; symbolically ; others-are-not-listed
    sin(x) = 0 ; x                         | x = ℤ*π ; symbolically ; any-whole-number
    sin(x)/x = 0 ; x                       | x = ℤ*π ; symbolically ; any-whole-number-except-zero
    (x - 2)^20*(x - 3) = 0 ; x             | x = 2, x = 3 ; symbolically
    P*(1 + r/m)^12 = 0 ; r                 | r = -m ; symbolically ; not-where-it-divides-by-zero
    x^(2*a/a) = 9 ; x                      | x = -3, x = 3 ; symbolically ; not-where-it-divides-by-zero
    sec(x)^2 - tan(x)^2 = 0 ; x            | ! no-solution
    sin(x)/cos(x) = ⅈ ; x                  | ! no-solution
    2^(-9*x) + 5 = 5 ; x                   | ! no-solution
    (ln(x) - 3)^30 = 0 ; x                 | x = ℯ^3 ; symbolically
    a = b ; x                              | ! no-solution
    x + 1 = 1 + x ; x                      | ! every-number
    x/x = 1 ; x                            | x = 0 ; symbolically ; every-number-except
    a*x = b ; x                            | x = b/a ; symbolically ; not-where-it-divides-by-zero
    log(x + k)/4 + m = -5/2 ; x            | x = -k + 10^(-4*m - 10) ; symbolically
    ln(k*log(x^2 - 2)) = q ; x             | x = -sqrt(exp(ℯ^q*ln(10)/k) + 2), x = sqrt(exp(ℯ^q*ln(10)/k) + 2) ; symbolically
    a/x = 0 ; x                            | ! no-solution
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; not-where-a-root-is-negative
    ℯ^(8*ln(x)) = 16 ; x                   | x = -1 - ⅈ, x = -1 + ⅈ, x = 1 - ⅈ, x = 1 + ⅈ, x = -sqrt(2), x = sqrt(2), x = -ⅈ*sqrt(2), x = ⅈ*sqrt(2) ; symbolically
    ln(x) = a ; x                          | x = ℯ^a ; symbolically
    sqrt(x) + sqrt(x - p) = 7 ; x          | x = (p + 49)^2/196 ; symbolically ; not-where-a-root-is-negative
"""
WRONG = """
    ln(x) + ln(x^2 - 3) = 0 ; x            | x = 2*cos(π/9), x = 2*cos(7*π/9) ; symbolically | a solution listed is none
    ln(x) = -π*ⅈ ; x                       | x = -1 ; symbolically | a solution listed is none
    ln(x) = π*ⅈ ; x                        | ! no-solution | no-solution said, and there is -1
    ln(x - 1) - ln(x + 1) = -π*ⅈ ; x       | x = 0 ; symbolically | a solution listed is none
    sqrt(x) = -ⅈ ; x                       | x = -1 ; symbolically | a solution listed is none
    sqrt(x^(2/3)) = 2 ; x                  | x = 8 ; symbolically | a solution is missing: -8
    sqrt(2*x + 3) - sqrt(x + 1) = 1 ; x    | x = 3 ; symbolically | a solution is missing: -1
    (sqrt(x) - 2)/(x - 4) = 1/4 ; x        | x = 4 ; symbolically | a solution listed is none
    asin(x) = π/2 ; x                      | ! no-solution | no-solution said, and there is 1
    asin(x) = 2 ; x                        | x = sin(2) ; symbolically | a solution listed is none
    acos(x) = -1 ; x                       | x = cos(1) ; symbolically | a solution listed is none
    acosh(x) = -1 ; x                      | x = cosh(1) ; symbolically | a solution listed is none
    (ln(x) + 1)^7 = 2 ; x                  | ! no-solution | no-solution said
    (ln(x) + 1)^7 = ln(6) - ln(2) - ln(3) ; x | ! no-solution | no-solution said, and there is 0.3678
    x^2 = 2 ; x                            | x ≈ -1.4142135623730950499, x ≈ 1.4142135623730950499 ; numerically | is none
    x^3 = 8 ; x                            | x = 2 ; symbolically | a solution is missing
    ℯ^x = 5 ; x                            | x = ln(5) ; symbolically | they have no end
    ℯ^x = 5 ; x                            | ! no-real-solution | no-real-solution said
    sin(x) = 0 ; x                         | x = 2*ℤ*π ; symbolically ; any-whole-number | a solution is missing
    sin(x) = 0 ; x                         | x = ℤ*π/2 ; symbolically ; any-whole-number | a solution listed is none
    sin(x)/x = 0 ; x                       | x = ℤ*π ; symbolically ; any-whole-number | a solution listed is none
    x/x = 1 ; x                            | x = 1 ; symbolically ; every-number-except | left out, and it is a solution
    x + 1 = x ; x                          | ! every-number | every number said, and not
    sqrt(x) = a ; x                        | x = a^2 ; symbolically | a solution listed is none
    acosh(x) + a = π ; x                   | x = cosh(a - π) ; symbolically | a solution listed is none
    (sqrt(x) - a)/(x - a^2) = 1/(2*a) ; x  | x = a^2 ; symbolically | has no value
    asin(x) = a ; x                        | x = sin(a) ; symbolically | a solution listed is none
    abs(x) = a - 100 ; x                   | ! no-solution | in a band of values
    sqrt(x) = -a^2 - 1 ; x                 | x = (a^2 + 1)^2 ; symbolically ; not-where-a-root-is-negative | holds at any
"""


def cases(lines):
    return [[part.strip() for part in line.split("|")] for line in lines.strip().split("\n")]


def judged(asked, reply):
    return judge.judged(*text.question(asked), text.read_reply(reply))


class JudgeTests(unittest.TestCase):
    def test_right_answers_are_right(self):
        for asked, reply in cases(RIGHT):
            with self.subTest(asked):
                found = judged(asked, reply)
                self.assertEqual((found.kind, found.why if not found.off else ()), ("right", ()))
                self.assertFalse(found.unread)

    def test_wrong_answers_are_false(self):
        for asked, reply, why in cases(WRONG):
            with self.subTest(asked + " | " + reply):
                found = judged(asked, reply)
                self.assertEqual(found.kind, "false")
                self.assertIn(why, " ".join(found.why))

    def test_a_refusal_is_neither(self):
        self.assertEqual(judged("ln(x) = 2 ; x", "! cannot-solve"), judge.Verdict("refused", ("cannot-solve",)))

    def test_a_solution_that_never_holds_is_counted(self):
        reply = "x = a^2, x = -a^2 - 1 ; symbolically ; not-where-a-root-is-negative"
        found = judged("sqrt(x) = a ; x", reply)
        self.assertEqual((found.kind, found.never), ("right", 1))

    def test_an_answer_wrong_only_where_a_name_is_not_real_is_told_apart(self):
        found = judged("ln(x) = a^2 ; x", "x = ℯ^(a^2) ; symbolically")
        self.assertEqual((found.kind, found.off), ("right", True))

    def test_what_the_evaluator_has_no_function_for_is_not_judged(self):
        for asked, reply in [("gamma(x) = 1 ; x", "x = 1 ; symbolically"),
                             ("ln(asinh(x + 1) + 1/2) = 100 ; x", "x = -1 - sinh(1/2 - exp(100)) ; symbolically")]:
            self.assertEqual(judged(asked, reply).kind, "unjudged")

    def test_a_verdict_is_read_as_it_was_written(self):
        found = judged("ln(x) = -π*ⅈ ; x", "x = -1 ; symbolically")
        self.assertEqual(judge.verdict(judge.line(found)), found)
