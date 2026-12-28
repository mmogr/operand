"""The judge on answers known to be right and known to be wrong, each worked
out by hand: at the edges of each function's range, on the cuts of the
logarithm and the roots, and with other names."""

import math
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
    1/2*3^x = 5*10^(x/2) ; x               | x ≈ -43.7086906535656651251547030175 ; numerically ; real-solutions-only
    1/2*3^x - 5*10^(x/2) = 0 ; x           | x = ln(10)/(ln(3) - 1/2*ln(10)) ; symbolically ; real-solutions-only
    tanh(x) = 1/3 ; x                      | x = atanh(1/3) ; symbolically ; real-solutions-only
    cosh(x) = 1/2 ; x                      | ! no-real-solution
    3^(m*ℯ^(x^3) + 4) = -2 ; x             | ! no-real-solution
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
    2*ℯ^(ℯ^(7/(x + 3)) - 8) + 5 = 5 ; x    | ! no-solution
    2*ℯ^(ℯ^(7/(x + k)) - 8) + k = k ; x    | ! no-solution
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; not-where-a-root-is-negative
    ℯ^(8*ln(x)) = 16 ; x                   | x = -1 - ⅈ, x = -1 + ⅈ, x = 1 - ⅈ, x = 1 + ⅈ, x = -sqrt(2), x = sqrt(2), x = -ⅈ*sqrt(2), x = ⅈ*sqrt(2) ; symbolically
    x^2/(x*3*b) = x ; x                    | ! no-solution
    exp(x)*exp(-x) = a ; x                 | ! no-solution
    sin(x)^2 + cos(x)^2 = 1 ; x            | ! every-number
    ln(x) - ln(2*x) = a ; x                | ! no-solution
    a*(x + 1)^7 = 2*a ; a                  | a = 0 ; symbolically
    root(x, 4) = a ; x                     | x = a^4 ; symbolically ; not-where-a-root-is-negative
    (x - a)/(x^2 - 1) = 0 ; x              | x = a ; symbolically ; not-where-it-divides-by-zero
    b/(sqrt(x) - a) = 2 ; x                | x = (a + b/2)^2 ; symbolically ; not-where-it-divides-by-zero ; not-where-a-root-is-negative
    ln(x) = a ; x                          | x = ℯ^a ; symbolically
    sqrt(x) + sqrt(x - p) = 7 ; x          | x = (p + 49)^2/196 ; symbolically ; not-where-a-root-is-negative
    root(x^3, 3) = -2 ; x                  | x = -2, x = 2*exp(ⅈ*π/3), x = 2*exp(-ⅈ*π/3) ; symbolically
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
    (sqrt(x) - 2)/(x - 4) = 1/4 ; x        | x = sqrt(2)^4 ; symbolically | a solution listed is none
    root(x^3, 3) = -2 ; x                  | x = 2*exp(ⅈ*π/3) ; symbolically | a solution is missing: -2
    asin(x) = π/2 ; x                      | ! no-solution | no-solution said, and there is 1
    asin(x) = 2 ; x                        | x = sin(2) ; symbolically | a solution listed is none
    acos(x) = -1 ; x                       | x = cos(1) ; symbolically | a solution listed is none
    1/2*3^x = 5*10^(x/2) ; x               | x = -50 ; symbolically ; real-solutions-only | a solution listed is none
    1/10^30*x = 5/10^30 ; x                | x = 7 ; symbolically | a solution listed is none
    ln(ln(acosh(π*x)))^2 = 5*ln(ln(acosh(π*x))) ; x | x = 7 ; symbolically | a solution listed is none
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
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; not-where-it-divides-by-zero | not for what is said
    asin(x) = a ; x                        | x = sin(a) ; symbolically ; not-where-a-root-is-negative | not for what is said
    sqrt(x) = a ; x                        | x = a^2, x = a^2 + 1 ; symbolically ; not-where-a-root-is-negative | not for what
    atan(x/a) = b ; x                      | x = a*tan(b) ; numerically ; not-where-it-divides-by-zero | not for what is said
    atan(x/a) = b ; x                      | x = a*tan(b) ; numerically | a solution
    asin(x) = a ; x                        | x = sin(a) ; numerically | a solution
    3*ln(x) = ln(a) ; x                    | x = root(a, 3) ; symbolically | a solution
    ln(x) = ln(a)/3 ; x                    | x = root(a, 3) ; numerically | a solution
    acosh(x) + a = π ; x                   | x = cosh(a - π) ; symbolically | a solution listed is none
    (sqrt(x) - a)/(x - a^2) = 1/(2*a) ; x  | x = a^2 ; symbolically | has no value
    asin(x) = a ; x                        | x = sin(a) ; symbolically | a solution listed is none
    abs(x) = a - 100 ; x                   | ! no-solution | in a band of values
    sqrt(x) = -a^2 - 1 ; x                 | x = (a^2 + 1)^2 ; symbolically ; not-where-a-root-is-negative | holds at any
"""
# What is said of the names, true on both sides of each bound and on it.
RIGHT_WHERE = """
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; only where a ≥ 0
    abs(x - a) = b ; x                     | x = a - b, x = a + b ; symbolically ; real-solutions-only ; only where b ≥ 0
    asin(x) = a ; x                        | x = sin(a) ; symbolically ; only where -π/2 ≤ a ≤ π/2
    acos(x) = a ; x                        | x = cos(a) ; symbolically ; only where 0 ≤ a ≤ π
    atan(x) = a ; x                        | x = tan(a) ; symbolically ; only where -π/2 < a < π/2
    ℯ^x = a ; x                            | x = ln(a) ; symbolically ; real-solutions-only ; only where a > 0
    ℯ^x = a/b ; x                          | x = ln(a/b) ; symbolically ; real-solutions-only ; only where a/b > 0
    A = P*(1 + r)^t ; t                    | t = ln(A/P)/ln(1 + r) ; symbolically ; real-solutions-only ; only where A/P > 0 and r + 1 > 0
    (x - a)/(x - 1) = 0 ; x                | x = a ; symbolically ; only where a ≠ 1
    abs(x)*x = a ; x                       | x = sqrt(a), x = -sqrt(-a) ; symbolically ; real-solutions-only ; only where a
    m*2^(x^2) = -9/2 ; x                   | x = -sqrt(ln(-9/(2*m))/ln(2)), x = sqrt(ln(-9/(2*m))/ln(2)) ; symbolically ; real-solutions-only ; only where -9/2 ≤ m < 0
    (tanh(x) - b)/acos(x - p) = 0 ; x      | x = ln(sqrt((b + 1)/(1 - b))) ; symbolically ; real-solutions-only ; only where -1 < b < 1 and -p + ln(sqrt((b + 1)/(1 - b))) ≠ 1
    a*sqrt(7*atanh(sqrt(2) - x)) + 15/2 = 0 ; x | x = -tanh(225/(28*a^2)) + sqrt(2) ; symbolically ; only where a < 0
    2*π*atan(atanh(1/x)) = p ; x           | x = 1/tanh(tan(p/(2*π))) ; symbolically ; only where -π^2 < p < π^2
    a*ln(b*x + 6)^2 + 1 = 0 ; x            | x = (exp(-sqrt(-1/a)) - 6)/b, x = (exp(sqrt(-1/a)) - 6)/b ; symbolically ; only where 1/a ≤ π^2
    cosh(x^3) = a ; x                      | x = root(ln(a - sqrt(a^2 - 1)), 3), x = root(ln(a + sqrt(a^2 - 1)), 3) ; symbolically ; real-solutions-only ; only where a ≥ 1
    root(ln(x)^2, 3) = a ; x               | x = exp(-sqrt(a^3)), x = exp(sqrt(a^3)) ; symbolically ; only where a ≥ -π^(2/3)
    root(x, 3)^2 - ln(2)*root(x, 3) = a ; x | x = (ln(2) - sqrt(4*a + ln(2)^2))^3/8, x = (ln(2) + sqrt(4*a + ln(2)^2))^3/8 ; symbolically ; only where a + ln(2)^2 > 0
    (log(x) - 5/2)/ℯ^(x/a) = 0 ; x         | x = 100*sqrt(10) ; symbolically ; only where a ≠ 0
    abs(x)^2 = a*abs(x) ; x                | x = 0, x = -a, x = a ; symbolically ; real-solutions-only ; only where a ≥ 0
    tanh(x)^2 = a ; x                      | x = ln(sqrt((sqrt(a) + 1)/(1 - sqrt(a)))), x = ln(sqrt((1 - sqrt(a))/(sqrt(a) + 1))) ; symbolically ; real-solutions-only ; only where 0 ≤ a < 1
    (abs(b - x) - 4)/(x + 5) = 0 ; x       | x = b - 4, x = b + 4 ; symbolically ; real-solutions-only ; only where b
    asin(x)^(-1) + p*sqrt(asin(x)^(-1)) + 1/5 = 0 ; x | x = sin((-5*p - sqrt(25*p^2 - 20))^2/4), x = sin((-5*p + sqrt(25*p^2 - 20))^2/4) ; symbolically ; only where p
"""
WRONG_WHERE = """
    abs(x) + abs(x - a) = a ; x            | x = 0, x = a ; symbolically ; real-solutions-only ; only where a ≥ 0 | numbers beside a solution
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; only where a ≥ -1 | a solution listed is none
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; only where a ≤ 0 | a solution listed is none
    atan(x) = a ; x                        | x = tan(a) ; symbolically ; only where -π/2 < a < 3 | a solution listed is none
    acos(x) = a ; x                        | x = cos(a) ; symbolically ; only where -1/10 ≤ a ≤ π | a solution listed is none
    (x - a)/(x - 1) = 0 ; x                | x = a ; symbolically ; only where a > 0 | at a = 1
    ℯ^x = a ; x                            | x = ln(a) ; symbolically ; real-solutions-only ; only where a ≠ 0 | is not real
    abs(x - a) = b ; x                     | x = a + b ; symbolically ; real-solutions-only ; only where b ≥ 0 | a solution is missing
    (x - a)/(x - 1) = 0 ; x                | x = a ; symbolically | the equation divides by 0 at a solution listed: 1
    (x^2 - a^2)*(x - 1)^-1 = 0 ; x         | x = -a, x = a ; symbolically ; only where a ≠ 1 | at a = -1
    abs(x - a) = b ; x                     | x = a + b ; symbolically ; real-solutions-only ; only where b | a solution is missing
    ln(x) = a ; x                          | x = ℯ^a ; symbolically ; only where a | hold at every one tried
    sqrt(x) = a ; x                        | x = a^2, x = a^2 + 1 ; symbolically ; only where a | holds at no value tried
"""
# Each leaves out values at which the solutions hold: far off, and on the edge alone.
NARROW = """
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; only where a ≥ 1
    sqrt(x) = a ; x                        | x = a^2 ; symbolically ; only where a > 0
    asin(x) = a ; x                        | x = sin(a) ; symbolically ; only where -π/2 ≤ a < π/2
    ℯ^x = a ; x                            | x = ln(a) ; symbolically ; real-solutions-only ; only where a > 0 and a ≠ 1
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

    def test_what_is_said_of_the_names_is_held_to_both_sides_of_each_bound_and_the_bound(self):
        for asked, reply in cases(RIGHT_WHERE):
            with self.subTest(asked):
                found = judged(asked, reply)
                self.assertEqual((found.kind, found.why, found.narrow), ("right", (), ""))
        for asked, reply, why in cases(WRONG_WHERE):
            with self.subTest(asked + " | " + reply):
                found = judged(asked, reply)
                self.assertEqual(found.kind, "false")
                self.assertIn(why, " ".join(found.why))

    def test_an_answer_that_says_it_holds_at_fewer_values_than_it_does_is_told_apart(self):
        for asked, reply in cases(NARROW):
            with self.subTest(reply):
                found = judged(asked, reply)
                self.assertEqual(found.kind, "right")
                self.assertIn("a = ", found.narrow)
                self.assertEqual(judge.verdict(judge.line(found)), found)

    def test_a_statement_is_met_by_what_its_sides_come_to(self):
        chain = ["lt", ["le", 0, "a"], 1]
        self.assertEqual([judge.met(chain, {"a": judge.mp.mpf(a)}) for a in (-1, 0, .5, 1, 2)], [False, True, True, False, False])
        # A side that is not real is beside no number, and is another than one that is real; one with no value is neither.
        under = ["sqrt", "a"]
        self.assertFalse(judge.met(["ge", under, 0], {"a": judge.mp.mpf(-1)}))
        self.assertTrue(judge.met(["ne", under, 0], {"a": judge.mp.mpf(-1)}))
        self.assertFalse(judge.met(["ne", ["div", 1, "a"], 0], {"a": judge.mp.mpf(0)}))
        # Beside 0 is 0 only where the number is one of an edge, to the digits it was worked out to.
        beside = {"a": judge.mp.mpf(10) ** -48}
        self.assertTrue(judge.met(["gt", "a", 0], beside))
        self.assertFalse(judge.met(["gt", "a", 0], {**beside, judge.ON_AN_EDGE: True}))

    def test_a_refusal_is_neither(self):
        self.assertEqual(judged("ln(x) = 2 ; x", "! cannot-solve"), judge.Verdict("refused", ("cannot-solve",)))

    def test_a_solution_that_never_holds_is_counted(self):
        reply = "x = a^2, x = (a^2 + 1)^2 ; symbolically ; not-where-a-root-is-negative"
        found = judged("(sqrt(x) - a)*(sqrt(x) + a^2 + 1) = 0 ; x", reply)
        self.assertEqual((found.kind, found.never), ("right", 1))

    def test_an_answer_wrong_only_where_a_name_is_not_real_is_told_apart(self):
        found = judged("ln(x) = a^2 ; x", "x = ℯ^(a^2) ; symbolically")
        self.assertEqual((found.kind, found.off), ("right", True))

    def test_what_the_evaluator_has_no_function_for_is_not_judged(self):
        for asked, reply in [("gamma(x) = 1 ; x", "x = 1 ; symbolically"),
                             ("ln(asinh(x + 1)) = 1000 ; x", "x = -1 + sinh(exp(1000)) ; symbolically")]:
            self.assertEqual(judged(asked, reply).kind, "unjudged")

    def test_an_answer_with_a_solution_too_large_to_hold_is_not_judged_whether_it_is_listed_or_not(self):
        asked = "ln(ln(acosh(π*x)))^2 = 5*ln(ln(acosh(π*x))) ; x"
        for listed in ("x = cosh(ℯ)/π, x = cosh(ℯ^(ℯ^5))/π", "x = cosh(ℯ)/π"):
            self.assertEqual(judged(asked, listed + " ; symbolically"), judge.Verdict("unjudged", (judge.LARGE,)))

    def test_each_name_is_given_both_signs_by_itself_and_goes_past_pi(self):
        sets = [at for real, at in judge._sets(["a", "b"]) if real]
        for name, other in (("a", "b"), ("b", "a")):
            alone = [at[name] for at in sets if at[other] > 0]
            self.assertTrue(min(alone) < -math.pi and max(alone) > math.pi)
            self.assertTrue(any(-math.pi < z < 0 for z in alone))

    def test_a_verdict_is_read_as_it_was_written(self):
        found = judged("ln(x) = -π*ⅈ ; x", "x = -1 ; symbolically")
        self.assertEqual(judge.verdict(judge.line(found)), found)


class TimedTests(unittest.TestCase):
    """A verdict that takes too long is "unjudged", wherever the timer fires."""

    def timed(self, timer=None):
        real = judge.signal
        judge.signal = timer or real
        try:
            return judge.timed(*text.question("x = 1 ; x"), text.read_reply("x = 1 ; symbolically"), 60)
        finally:
            judge.signal = real

    def test_a_verdict_in_time_is_given(self):
        self.assertEqual(self.timed().kind, "right")

    def test_a_timer_that_fires_as_it_is_being_stopped_leaves_the_verdict_unjudged_and_is_stopped(self):
        calls = []

        class Timer:
            """In the place of the signal module: the handler runs as the timer is first stopped."""
            ITIMER_PROF = 0

            @staticmethod
            def setitimer(_, seconds, again=0):
                calls.append((seconds, again))
                if calls.count((0, 0)) == 1 and seconds == 0:
                    judge.stop()

        verdict = self.timed(Timer)
        self.assertEqual((verdict.kind, verdict.why), ("unjudged", ("out of time",)))
        self.assertEqual(calls, [(60, 1), (0, 0), (0, 0)])
