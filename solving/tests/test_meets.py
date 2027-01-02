"""The judge of polynomial equations in several unknowns (solving/meets.py) knows a right answer from the same with one fault
put in, and the draws (solving/curves.py) are what they say."""

import random
import unittest

from solving import curves, meets, text
from solving.tests.test_ranks import asked

NO_END = "no-end-of-solutions"


def reply(answer, unknowns, is_rounded=False):
    """A reply of solutions, each its values apart by semicolons, or of a sentence."""
    if isinstance(answer, str):
        return {"version": 6, "cases": [{"failed": answer}]} if answer == "no-solution" else {"version": 6, "failed": answer}
    lines = [["system", *(["eq", name, _part(one)] for name, one in zip(unknowns, line.split(";")))] for line in answer]
    form = {"expression": ["list", *lines] if len(lines) > 1 else lines[0], "approximate": is_rounded}
    return {"version": 6, "cases": [{"checked": "numerically" if is_rounded else "symbolically", "forms": [form]}]}


def _part(one):
    if "." not in one:
        return text.read(one)
    whole, places = one.strip().split(".")
    return ["decimal", int(whole + places), len(places)]


def judged(rows, answer, unknowns="xy", **more):
    return meets.judged(asked(*rows), list(unknowns), reply(answer, unknowns, **more))


CIRCLE = "x^2 + y^2 = 5", "x*y = 2"
FOUR = ["-2;-1", "-1;-2", "1;2", "2;1"]
ROOTS = "x^2 + y^2 = 4", "x = y"
OVER = "(x^2 - y^2)/(x - y) = 3", "x*y = 2"
TWICE = "x^2 + y^2 = 2", "x + y = 2"
LONG = "x^3 + x = 1", "y = x"
LINE = "0.682327803828019327369483739711"


class MeetsTests(unittest.TestCase):
    def right(self, *asked_for, **more):
        verdict = judged(*asked_for, **more)
        self.assertEqual((verdict.kind, verdict.why), ("right", ""))
        return verdict.sizes[0]

    def false(self, why, *asked_for, **more):
        verdict = judged(*asked_for, **more)
        self.assertEqual(verdict.kind, "false", asked_for)
        self.assertIn(why, verdict.why)

    def test_a_right_answer_is_right(self):
        self.assertEqual(self.right(CIRCLE, FOUR), 4)
        self.assertEqual(self.right(OVER, ["1;2", "2;1"]), 2)
        self.assertEqual(self.right(TWICE, ["1;1"]), 1)
        self.assertEqual(self.right(ROOTS, ["-sqrt(2);-sqrt(2)", "sqrt(2);sqrt(2)"]), 2)
        self.assertEqual(self.right(("x^2 = -1", "x = y"), ["-ⅈ;-ⅈ", "ⅈ;ⅈ"]), 2)
        self.assertEqual(self.right(("x*y = 1", "x = 0"), "no-solution"), 0)
        self.assertEqual(self.right(("x*y = 0", "x*z = 0", "x^2 = 0"), NO_END, "xyz"), "no end")
        self.assertEqual(self.right(("x + y + z = 6", "x*y + y*z + z*x = 11", "x*y*z = 6"),
                                    ["1;2;3", "1;3;2", "2;1;3", "2;3;1", "3;1;2", "3;2;1"], "xyz"), 6)

    def test_one_left_out_put_in_twice_or_joined_wrongly_is_false(self):
        self.false("3 solutions are given, and there are 4", CIRCLE, FOUR[:3])
        self.false("twice", CIRCLE, [*FOUR[:3], FOUR[2]])
        self.false("does not solve", CIRCLE, ["-2;-1", "-1;-2", "1;1", "2;2"])
        self.false("does not solve", ("x^2 + y^2 = 4", "x = y"), ["-1.41421356237309504880168872421;1.41421356237309504880168872421",
                                                                  "1.41421356237309504880168872421;-1.41421356237309504880168872421"],
                   is_rounded=True)
        self.false("does not solve", ROOTS, ["-sqrt(2);sqrt(2)", "sqrt(2);-sqrt(2)"])

    def test_what_divides_by_0_is_no_solution(self):
        self.false("and there are 0", ("x^2/x = 0", "x = y"), ["0;0"])
        self.false("and there are 1", ("x^2/x = y", "y^2 = y"), ["0;0", "1;1"])

    def test_a_sentence_that_is_not_so_is_false(self):
        self.false("and there are 4", CIRCLE, "no-solution")
        self.false("and there are 4", CIRCLE, NO_END)
        self.false("and there are None", ("x*y = 0", "x^2 = 0", "x*y^2 = 0"), "no-solution")
        self.assertEqual(judged(CIRCLE, "too-large").kind, "refused")

    def test_whether_there_is_an_end_is_told_at_one_number_for_a_sum_as_well(self):
        for rows, unknowns, is_endless in ((("x*y = 0", "x*z = 0", "x^2 = 0"), "xyz", True), (CIRCLE, "xy", False),
                                           (("x^2/x = 0", "x*y = 0"), "xy", False), (("x*y/x = 0", "y^2 = 0"), "xy", True)):
            read = meets._Read(asked(*rows)[1:], list(unknowns))
            self.assertEqual(meets.counted(read, random.Random(2), True) != 0, is_endless, rows)

    def test_the_order_is_held(self):
        self.false("not in order", CIRCLE, [FOUR[1], FOUR[0], *FOUR[2:]])
        self.false("before one that is", ("x^3 + x = 0", "x = y"), ["-ⅈ;-ⅈ", "ⅈ;ⅈ", "0;0"])

    def test_each_digit_of_a_decimal_is_held(self):
        rest = ["-0.341163901914009663684741869856 - 1.16154139999725193608791768725*i"]
        rest = [rest[0], rest[0].replace(" - 1", " + 1")]
        self.assertEqual(self.decimals(LINE, rest).kind, "right")
        wrong = self.decimals(LINE[:-1] + "2", rest)
        self.assertEqual(wrong.kind, "false")
        self.assertIn("is given for what is", wrong.why)
        self.assertIn("whether it is rounded", self.decimals(LINE, rest, False).why)

    @staticmethod
    def decimals(real, rest, is_rounded=True):
        def part(one):
            if "*i" not in one:
                return _part(one)
            first, sign, second = one.split(" ")
            way = -1 if sign == "-" else 1
            return ["add", _part(first), ["mul", way, _part(second[:-2]), ["constant", "i"]]]
        lines = [["system", ["eq", "x", part(one)], ["eq", "y", part(one)]] for one in [real, *rest]]
        said = {"version": 6, "cases": [{"checked": "numerically", "forms": [
            {"expression": ["list", *lines], "approximate": is_rounded}]}]}
        return meets.judged(asked(*LONG), ["x", "y"], said)

    def test_a_system_that_is_no_polynomials_is_not_to_be_answered(self):
        self.false("not linear", ("sin(x)*y = 1", "x = y"), ["1;1"])
        self.false("not linear", ("a*x*y = 1", "x = y"), ["1;1"])


class CurvesTests(unittest.TestCase):
    def test_a_seed_draws_the_same_each_time_and_every_kind(self):
        those = curves.drawn(3, 200)
        self.assertEqual(those, curves.drawn(3, 200))
        self.assertEqual({kind for kind, _, _ in those}, set(dict(curves.KINDS)))

    def test_those_drawn_with_solutions_have_an_end_of_them(self):
        for kind, one, unknowns in curves.drawn(5, 150):
            if kind in ("given solutions", "several times over"):
                count = meets.counted(meets._Read(one[1:], unknowns), random.Random(1))
                self.assertIsNotNone(count, text.write(one[1][1]))


if __name__ == "__main__":
    unittest.main()
