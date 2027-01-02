"""The judge of linear equations in several unknowns (solving/ranks.py) knows a right answer from the same with one fault
put in, and the draws (solving/systems.py) are what they say."""

import unittest

import mpmath as mp

from solving import ranks, systems, text

SAID = {"none": "no-solution", "every": "every-number", "undefined": "not-defined"}


def asked(*rows):
    rows = [["eq", *map(text.read, row.split("="))] for row in rows]
    return ["system", *rows] if len(rows) > 1 else rows[0]


def solution(line, unknowns):
    """Values apart by semicolons, with T and U for the first and second number left free."""
    def put(part):
        if isinstance(part, list):
            return [part[0], *map(put, part[1:])] if part[0] != "constant" else part
        return ["free", "TU".index(part) + 1] if part in ("T", "U") else part
    return ["system", *(["eq", name, put(text.read(one))] for name, one in zip(unknowns, line.split(";")))]


def reply(cases, unknowns, others=False):
    """A reply of cases, each what it holds under (a = 1, a ! 1, apart by commas) and a sentence or a solution."""
    said = []
    for where, answer in cases:
        case = {"where": [["eq" if "=" in one else "ne", *map(text.read, one.replace("!", "=").split("="))]
                          for one in where.split(",")]} if where else {}
        case.update({"failed": SAID[answer]} if answer in SAID else
                    {"checked": "symbolically", "forms": [{"expression": solution(answer, unknowns), "approximate": False}]})
        said.append(case)
    return {"version": 6, "cases": said, **({"others": "not-given"} if others else {})}


def judged(rows, cases, unknowns="xy", others=False):
    return ranks.judged(asked(*rows), list(unknowns), reply(cases, unknowns, others))


ONE = "x + y = 3", "x - y = 1"
MANY = "x + y = 3", "2*x + 2*y = 6"
NONE = "x + y = 3", "x + y = 4"
LETTER = "a*x + y = 1", "x + y = 2"
RIGHT = ("a ! 1", "-1/(a - 1); (2*a - 1)/(a - 1)"), ("a = 1", "none")


class RanksTests(unittest.TestCase):
    def right(self, *asked_for, **more):
        verdict = judged(*asked_for, **more)
        self.assertEqual((verdict.kind, verdict.why), ("right", ""))
        return verdict

    def false(self, why, *asked_for, **more):
        verdict = judged(*asked_for, **more)
        self.assertEqual(verdict.kind, "false", asked_for)
        self.assertIn(why, verdict.why)

    def test_an_answer_of_numbers_is_right_only_as_the_rank_has_it(self):
        self.assertEqual(self.right(ONE, [("", "2; 1")]).sizes, ("one",))
        self.assertEqual(self.right(NONE, [("", "none")]).sizes, ("none",))
        self.assertEqual(self.right(MANY, [("", "3 - T; T")]).sizes, ("no end",))
        self.right(("x = x", "y = y"), [("", "every")])
        self.false("does not solve", ONE, [("", "1; 2")])
        self.false("does not solve", ONE, [("", "2; 1 + 1/10^20")])
        self.false("are solutions", ONE, [("", "none")])
        self.false("are solutions", MANY, [("", "none")])
        self.false("there is none", NONE, [("", "1; 2")])
        self.false("no-solution", NONE, [("", "every")])
        self.false("are solutions", MANY, [("", "every")])
        self.false("are solutions", ONE, [("", "undefined")])

    def test_the_numbers_left_free_are_as_many_as_there_are_and_each_gives_solutions_of_its_own(self):
        self.false("0 numbers are left free, and there are 1", MANY, [("", "3; 0")])
        three = ("x + y + z = 1",)
        self.right(three, [("", "1 - T - U; T; U")], "xyz")
        self.false("give one solution", three, [("", "1 - T - U; T + U; 0")], "xyz")
        self.false("1 numbers are left free", three, [("", "1 - 2*T; T; T")], "xyz")
        self.false("not counted from 1", MANY, [("", "3 - U; U")])
        self.false("does not solve", MANY, [("", "3 + T; T")])

    def test_the_unknowns_are_each_there_in_order(self):
        self.assertEqual(ranks.judged(asked(*ONE), ["x", "y"], reply([("", "1; 2")], "yx")).kind, "false")
        self.assertEqual(ranks.judged(asked(*ONE), ["x", "y"], reply([("", "2")], "x")).kind, "false")

    def test_a_case_of_a_letter_is_held_to_the_numbers_at_which_it_decides(self):
        self.assertEqual(self.right(LETTER, RIGHT).sizes, ("none", "one"))
        # One that leaves out where it does not hold, that says the wrong thing there, or that says nothing of it.
        self.false("there is none", LETTER, [("", RIGHT[0][1])])
        self.false("there is none", LETTER, [RIGHT[0], ("a = 1", "2 - T; T")])
        self.false("no case holds", LETTER, RIGHT[:1])
        self.right(LETTER, RIGHT[:1], others=True)
        self.false("two cases hold", LETTER, [("a ! 1", RIGHT[0][1]), ("a = 1", "none"), ("a ! 7", RIGHT[0][1])])
        # At a number that no one would draw.
        for number, letter in (("22/7", "7*a - 22"), ("sqrt(2)", "a^2 - 2"), ("0 - sqrt(2)", "a^2 - 2")):
            with self.subTest(number):
                self.false("there is none", ("(%s)*x = 1" % letter, "y = 1"), [("", "1/(%s); 1" % letter)])
        self.right(("(a^2 - 2)*x = 1", "y = 1"), [("a^2 ! 2", "1/(a^2 - 2); 1"), ("a = sqrt(2)", "none"),
                                                           ("a = 0 - sqrt(2)", "none")])

    def test_what_decides_may_be_on_the_other_side_alone(self):
        rows = "x + y = 1", "2*x + 2*y = k"
        self.right(rows, [("k ! 2", "none"), ("k = 2", "1 - T; T")])
        self.false("are solutions", rows, [("", "none")])
        self.false("no case holds", rows, [("k ! 2", "none")])

    def test_a_case_of_two_letters_is_met(self):
        rows = "a*x + b*y = 1", "b*x + a*y = 1"
        whole = [("a ! b,a ! -b", "1/(a + b); 1/(a + b)"), ("a = b,b ! 0", "1/b - T; T"), ("a = -b", "none")]
        self.assertEqual(self.right(rows, whole).unmet, 0)
        self.false("no-solution", rows, [*whole[:2], ("a = -b", "every")])
        self.false("two cases hold", rows, [whole[0], ("a = b", "1/b - T; T"), whole[2]])
        self.false("no case holds", rows, whole[:2])
        # One that is there at one pair of numbers alone, beside another case.
        rows = "4*y = c + 2", "(a + 6)*y = a + 2", "(a - 6)*y = 5"
        whole = [("a*c - 2*a + 6*c + 4 ! 0", "none"), ("a = (-6*c - 4)/(c - 2),c ! 2,3*c^2 + 9*c ! 14", "none"),
                 ("a = (9 + sqrt(249))/2,c = (sqrt(249) - 9)/6", "T; (3 + sqrt(249))/24"),
                 ("a = (9 - sqrt(249))/2,c = (0 - 9 - sqrt(249))/6", "T; (3 - sqrt(249))/24")]
        self.right(rows, whole)
        self.false("no case holds", rows, whole[:3])

    def test_where_the_equations_have_no_value_is_to_be_said(self):
        rows = "x/a = 1", "x - y = 0"
        self.right(rows, [("a ! 0", "a; a"), ("a = 0", "undefined")])
        self.false("have no value", rows, [("", "a; a")])
        self.false("no case holds", rows, [("a ! 0", "a; a")])

    def test_an_answer_to_what_is_not_linear_is_false_and_a_refusal_is_one(self):
        self.false("not linear", ("x*y = 2", "x + y = 3"), [("", "1; 2")])
        refused = ranks.judged(asked("x*y = 2", "x + y = 3"), ["x", "y"], {"version": 6, "failed": "cannot-solve"})
        self.assertEqual((refused.kind, refused.why), ("refused", "cannot-solve"))
        # What cancels is linear.
        self.right(("(x + 1)^2 - x^2 = 5", "y = 1"), [("", "2; 1")])

    def test_numbers_too_near_to_where_the_rank_is_less_show_nothing(self):
        self.assertEqual(judged(("x + y = 1", "x + y = 1 + 1/10^25"), [("", "none")]).kind, "unjudged")
        # One that decides five times over is found to all its digits, and is 0 and not beside it.
        with mp.workdps(ranks.DIGITS):
            self.assertEqual(ranks._roots(ranks.PLACES, [288 * place ** 5 for place in ranks.PLACES]), [0])
            self.assertEqual(sorted(ranks._roots(ranks.PLACES, [(3 * place - 1) ** 4 * (place - 2) for place in ranks.PLACES])),
                             [mp.mpf(1) / 3, 2])
        # 2^b is not 0 where it is less than rounding leaves.
        rows = "b*y = 1", "2^b*x = 1"
        whole = [("b ! 0", "1/2^b; 1/b"), ("b = 0", "none")]
        self.right(rows, whole)
        judge = ranks._Judge(asked(*rows), ["x", "y"], reply(whole, "xy"))
        with self.assertRaises(ranks.Untold):
            judge._table({"b": mp.mpf(-417)})
        self.assertEqual(len(judge._table({"b": mp.mpf(-20)})), 2)
        # One past what the digits hold is no number to try.
        with mp.workdps(ranks.DIGITS):
            self.assertEqual(ranks._roots(ranks.PLACES, [(place - 3) * (place / mp.mpf(10) ** 40 + 1) for place in ranks.PLACES]), [3])
        # Nor is a number that a letter is given: ln b is −221 at one that is no 0, and at 0 it has no value.
        rows, found = ["x*ln(b) = 0 - 221*x"], [("b ! 0,b ! exp(0 - 221)", "0"), ("b = exp(0 - 221)", "every")]
        self.assertEqual(self.right(rows, [*found, ("b = 0", "undefined")], "x").unmet, 1)
        self.false("it is not said", rows, [*found, ("b = 0", "none")], "x")
        self.false("no case holds", rows, found, "x")
        # A side that is small is not 0 for it.
        self.right(("x + y = 1/10^39", "x + y = 0"), [("", "none")])
        self.false("there is none", ("x + y = 1/10^39", "x + y = 0"), [("", "0 - T; T")])

    def test_the_draws_are_one_for_a_seed_and_of_every_kind_and_shape(self):
        drawn = systems.drawn(5, 900)
        self.assertEqual(drawn, systems.drawn(5, 900))
        self.assertNotEqual(drawn, systems.drawn(6, 900))
        self.assertEqual({kind for kind, _, _ in drawn}, set(dict(systems.KINDS)))
        self.assertEqual({len(unknowns) for _, _, unknowns in drawn if len(unknowns) > 4}, {5, 6, 7, 8, 9, 10})
        rows = [(len(form) - 1 if form[0] == "system" else 1) - len(unknowns) for _, form, unknowns in drawn]
        self.assertTrue(min(rows) < 0 < max(rows))


if __name__ == "__main__":
    unittest.main()
