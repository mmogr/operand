"""The judge of families of solutions (solving/spread.py) knows right ones from the same with one fault put in, and the draws
(solving/wide.py) are what they say."""

import random
import unittest

from solving import curves, meets, ranks, text, wide
from solving.tests.test_ranks import asked

SQUARE = "a*a + b*c = 1", "a*b + b*d = 0", "c*a + d*c = 0", "c*b + d*d = 1"
FIVE = ["-1;0;0;-1", "1;0;0;1", "-1;t;0;1", "1;t;0;-1", "-t;(1 - t^2)/s;s;t | s"]


def _part(one):
    """Text with t and s for the first two numbers left free."""
    def put(part):
        if part in ("t", "s"):
            return ["free", 1 if part == "t" else 2]
        return [part[0], *map(put, part[1:])] if isinstance(part, list) and part[0] not in ("constant", "decimal") else part
    return put(text.read(one))


def reply(answer, unknowns, is_rounded=False):
    lines = []
    for line in answer:
        values, *held = line.split(" | ")
        one = ["system", *(["eq", name, _part(part)] for name, part in zip(unknowns, values.split(";")))]
        lines.append(["where", one, *(["ne", _part(part), 0] for part in held)] if held else one)
    form = {"expression": ["list", *lines] if len(lines) > 1 else lines[0], "approximate": is_rounded}
    return {"version": 6, "cases": [{"checked": "numerically" if is_rounded else "symbolically", "forms": [form]}]}


class SpreadTests(unittest.TestCase):
    def right(self, rows, answer, unknowns="xy", **more):
        verdict = meets.judged(asked(*rows), list(unknowns), reply(answer, unknowns, **more))
        self.assertEqual((verdict.kind, verdict.why), ("right", ""))
        self.assertEqual(verdict.sizes[0], "families")

    def false(self, why, rows, answer, unknowns="xy", **more):
        verdict = meets.judged(asked(*rows), list(unknowns), reply(answer, unknowns, **more))
        self.assertEqual(verdict.kind, "false", rows)
        self.assertIn(why, verdict.why)

    def test_right_families_are_right(self):
        self.right(SQUARE, FIVE, "abcd")
        self.right(("x*y = 0", "0*x = 0"), ["0;t", "t;0"])
        self.right(("x*y = 1", "0*x = 0"), ["1/t;t | t"])
        self.right(("x^2/x = y", "0*x = 0"), ["t;t | t"])
        self.right(("x^2 + y^2 = 0", "0*x = 0"), ["0;0", "-ⅈ*t;t", "ⅈ*t;t"])

    def test_one_left_out_is_false(self):
        for place in range(len(FIVE)):
            self.false("a solution is left out", SQUARE, FIVE[:place] + FIVE[place + 1:], "abcd")
        self.false("a solution is left out", ("x*y = 0", "0*x = 0"), ["0;t"])
        self.false("a solution is left out", ("x*(y - 1) = 0", "x^2 = x"), ["0;t"])

    def test_one_that_does_not_solve_is_false(self):
        self.false("does not solve", SQUARE, FIVE[:4] + ["t;(1 - t^2)/s;s;t | s"], "abcd")
        self.false("does not solve", ("x*y = 0", "0*x = 0"), ["0;t", "t;0", "t;t"])

    def test_what_is_not_to_be_0_is_what_is_said(self):
        # x²/x has no value at 0, and that is not said.
        self.false("what is not to be 0", ("x^2/x = y", "0*x = 0"), ["t;t"])
        self.false("what is not to be 0", ("x^2 = x*y", "0*x = 0"), ["0;t", "t;t | t - 1"])

    def test_steps_to_where_something_typed_divides_by_0_come_to_no_solution(self):
        # (x − 1)²(2x + 2 − y) over y(x − 1).
        rows = "(-y + 2*x*y + 2 - 2*x + 2*x^3 - (2*x^2 + x^2*y))/(x*y - y) = 0", "0*x = 0"
        self.right(rows, ["t/2 - 1;t | t | t - 4"])

    def test_a_family_is_to_say_what_it_divides_by_itself(self):
        rows = "x^2 + x + y + 0/(x*y + y + 1) = -x*y - 1", "0*x = 0"
        self.right(rows, ["t;-(t^2 + t + 1)/(t + 1) | t + 1 | t"])
        self.false("what is not to be 0", rows, ["t;-(t^2 + t + 1)/(t + 1) | t + 1"])
        # t⁴ + 4 is 0 at 1 + ⅈ.
        rows = "y*(x^4 + 4) = 1", "0*x = 0"
        self.right(rows, ["t;1/(t^4 + 4) | t^2 - 2*t + 2 | t^2 + 2*t + 2"])
        self.false("what is not to be 0", rows, ["t;1/(t^4 + 4)"])

    def test_a_number_not_to_be_met_may_be_a_decimal(self):
        rows = "y^2 - 2 + 0/(x - y^3) = 0", "0*x = 0"
        root, third = "1.414213562373095048801688724210", "2.828427124746190097603377448419"
        self.right(rows, ["t;-%s | t + %s" % (root, third), "t;%s | t - %s" % (root, third)], is_rounded=True)
        self.false("what is not to be 0", rows, ["t;-" + root, "t;" + root], is_rounded=True)

    def test_one_in_another_is_false_but_a_real_one_in_one_that_is_not(self):
        self.false("in another", ("x*y = 0", "0*x = 0"), ["0;0", "0;t", "t;0"])
        self.false("a real solution is not shown to be", ("x^2 + y^2 = 0", "0*x = 0"), ["-ⅈ*t;t", "ⅈ*t;t"])
        self.false("before one that is", ("x^2 + y^2 = 0", "0*x = 0"), ["-ⅈ*t;t", "0;0", "ⅈ*t;t"])

    def test_a_number_left_free_where_there_is_an_end_is_false(self):
        self.false("there are 2", ("x*y = 1", "x = y"), ["t;t"])

    def test_what_is_drawn_has_no_end_of_solutions_or_is_drawn_term_by_term(self):
        those = wide.drawn(1, 60)
        self.assertEqual(those, wide.drawn(1, 60))
        self.assertGreater(len({kind for kind, *_ in those}), 7)
        self.assertFalse(set(dict(wide.KINDS)) & set(dict(curves.KINDS)))
        ended = 0
        for kind, one, unknowns in those:
            rows = one[1:] if one[0] == "system" else [one]
            try:
                read = meets._Read(rows, unknowns)
                ended += meets.counted(read, random.Random(1)) not in (None, 0)
            except (meets.Unread, meets.NoValue, ranks.False_):
                continue
        self.assertLess(ended, 15)


if __name__ == "__main__":
    unittest.main()
