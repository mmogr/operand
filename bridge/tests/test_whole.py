"""An answer to an equation with letters in it, in every case (whole.py): the cases of equations worked out by hand, that a
case that fails or is stopped leaves the first as it is, and how many are looked for."""

import json
import unittest

import bridge
from bridge import cases, coding, whole
from bridge.tests import patch
from bridge.tests.test_coding import request

NONE, EVERY, NO_VALUE, NOT_REAL = "no-solution", "every-number", "not-defined", "no-real-solution"
OTHERS = "others"


def ne(left, right=0):
    return ["ne", left, right]


def eq(left, right=0):
    return ["eq", left, right]


def over(above, below):
    return ["div", above, below]


def add(*terms):
    return ["add", *terms]


def mul(*factors):
    return ["mul", *factors]


def e_to(value):
    return ["pow", ["constant", "e"], value]


def reply(left, right, variable):
    """The cases of the reply to an equation, each where it holds and what is so there, a sentence or its solutions, and
    `OTHERS` where some are said not to be given."""
    data = request(json.dumps(["eq", left, right], separators=(",", ":")), "solve", json.dumps(variable))
    found, is_whole = cases.decoded(coding.request(data), bridge.reply(data))
    return [(case.get("where", []), case.get("failed") or solutions(case)) for case in found] + ([] if is_whole else [OTHERS])


def solutions(case):
    form = case["forms"][0]["expression"]
    found = [one[2] for one in (form[1:] if form[0] == "list" else [form])]
    return ["every-number-except", *found] if "every-number-except" in case.get("remarks", ()) else found


# Each equation, what it is solved for, and its cases.
WORKED = [
    # a·x = b is x = b/a, and 0·x = b is no number's or every one's.
    (mul("a", "x"), "b", "x", [
        ([ne("a")], [over("b", "a")]), ([eq("a"), ne("b")], NONE), ([eq("a"), eq("b")], EVERY)]),
    (mul("a", ["pow", "x", 2]), "b", "x", [
        ([ne("a")], [["sqrt", over("b", "a")], mul(-1, ["sqrt", over("b", "a")])]),
        ([eq("a"), ne("b")], NONE), ([eq("a"), eq("b")], EVERY)]),
    # Nothing is 0 times eˣ but 0, and a quotient is 0 where what is divided is, and the divisor is not.
    (mul("a", e_to("x")), 0, "x", [([ne("a")], NONE), ([eq("a")], EVERY)]),
    (over("a", "x"), 0, "x", [([ne("a")], NONE), ([eq("a")], ["every-number-except", 0])]),
    # 1/ln c is of any sign, so where c is from 1/2 up to 1 there are two.
    (["pow", "c", add(["pow", "x", 2], 1)], over(1, 2), "x", [
        ([["gt", "c", 0], ["le", over(add(["ln", "c"], ["ln", 2]), ["ln", "c"]), 0], ne("c", 1)],
         [mul(-1, ["sqrt", over(add(mul(-1, ["ln", "c"]), mul(-1, ["ln", 2])), ["ln", "c"])]),
          ["sqrt", over(add(mul(-1, ["ln", "c"]), mul(-1, ["ln", 2])), ["ln", "c"])]]),
        ([eq("c", 1)], NONE), OTHERS]),
    # A = P·e^(rt), where a bound of a quotient fails with no other side to tell of, as A/P has no value where P is 0.
    ("A", mul("P", e_to(mul("r", "t"))), "t", [
        ([["gt", over("A", "P"), 0], ne("r")], [over(["ln", over("A", "P")], "r")]),
        ([eq("r"), ne("A", "P")], NONE), ([eq("A", "P"), eq("r")], EVERY), OTHERS]),
    # A bound of what always has a value has another side, on which there is none.
    (["pow", 2, "x"], "a", "x", [
        ([["gt", "a", 0]], [over(["ln", "a"], ["ln", 2])]), ([["le", "a", 0]], NOT_REAL)]),
    (["sqrt", "x"], "a", "x", [([["ge", "a", 0]], [["pow", "a", 2]]), ([["lt", "a", 0]], NONE)]),
    # What always holds is not said: x² = a has the two at every a, and a² + 1 is never 0.
    (mul(add(["pow", "a", 2], 1), "x"), "b", "x", [([], [over("b", add(["pow", "a", 2], 1))])]),
    # The cases with one answer are one, by the product that is 0.
    (mul("a", "b", "x"), "c", "x", [
        ([ne("a"), ne("b")], [over("c", mul("a", "b"))]),
        ([eq(mul("a", "b")), ne("c")], NONE), ([eq("c"), eq(mul("a", "b"))], EVERY)]),
    # And where a part is 0 and nothing changes there is no case: a·x = a·b has b where a is not 0, and all where it is.
    (mul("a", "x"), mul("a", "b"), "x", [([ne("a")], ["b"]), ([eq("a")], EVERY)]),
    # Two letters one after the other.
    (add(mul("a", ["pow", "x", 2]), mul("b", "x")), 0, "x", [
        ([ne("a")], [0, over(mul(-1, "b"), "a")]), ([eq("a"), ne("b")], [0]), ([eq("a"), eq("b")], EVERY)]),
    # An equation that divides by a letter has no value where it is 0.
    (add(over("x", "a"), over("y", "b")), 1, "y", [
        ([ne("a"), ne("b")], [over(mul("b", add("a", mul(-1, "x"))), "a")]), ([eq(mul("a", "b"))], NO_VALUE)]),
    # A letter put in for what others are.
    (mul(add("a", mul(-1, "b")), "x"), "c", "x", [
        ([ne("a", "b")], [over("c", add("a", mul(-1, "b")))]),
        ([eq("a", "b"), ne("c")], NONE), ([eq("a", "b"), eq("c")], EVERY)]),
    ("A", mul("P", add(1, mul("r", "t"))), "P", [
        ([ne(add(mul("r", "t"), 1))], [over("A", add(mul("r", "t"), 1))]),
        ([eq("r", over(-1, "t")), ne("A")], NONE), ([eq("A"), eq("r", over(-1, "t"))], EVERY)]),
    # An equation with nothing to find is one of its letters.
    ("a", "b", "x", [([ne("a", "b")], NONE), ([eq("a", "b")], EVERY)]),
    # x²/(a − x)² is 0 at 0 where a is not.
    (over(mul(4, ["pow", "x", 2]), ["pow", add("a", mul(-1, "x")), 2]), 0, "x", [([ne("a")], [0]), ([eq("a")], NONE)]),
    # No letter is what is not real, and an even root is never below 0: nothing is said of i·⁴√b as beside 1.
    (["pow", add(over("a", "x"), 1), 2], "b", "x", [
        ([ne("a"), ne("b", 1)], [
            add(over(mul(-1, "a", ["sqrt", "b"]), add("b", -1)), over("a", add("b", -1))),
            add(over(mul("a", ["sqrt", "b"]), add("b", -1)), over("a", add("b", -1)))]),
        ([eq("a"), ne("b", 1)], NONE), ([eq("a"), eq("b", 1)], ["every-number-except", 0]),
        ([eq("b", 1), ne("a")], [over(mul(-1, "a"), 2)])]),
    # Letters that all cancel turn nothing.
    (add("a", "x"), add("x", "b"), "x", [([ne("a", "b")], NONE), ([eq("a", "b")], EVERY)]),
    # A letter times a power of e is 0 where what is beside it is.
    (mul(add(mul("b", e_to("a")), -1), "x"), "c", "x", [
        ([ne("b", ["exp", mul(-1, "a")])], [over("c", add(mul("b", ["exp", "a"]), -1))]),
        ([eq("b", ["exp", mul(-1, "a")]), ne("c")], NONE), ([eq("b", ["exp", mul(-1, "a")]), eq("c")], EVERY)]),
    # The variable of an integral is no letter of the equation, and what is free in it is one.
    ("x", add(["integral", over(1, "a"), "a", 1, 2], "a"), "x", [([], [add("a", ["ln", 2])])]),
    (mul("a", "x"), ["integral", over(1, "a"), "a", 1, 2], "x", [
        ([ne("a")], [over(["ln", 2], "a")]), ([eq("a")], NONE)]),
    ("x", ["integral", over("t", "c"), "t", 0, 1], "x", [
        ([ne("c")], [over(1, mul(2, "c"))]), ([eq("c")], NO_VALUE)]),
    # What no one letter makes 0 is not worked out, and that is said.
    (mul(add(["pow", "a", 2], -2), "x"), 1, "x", [
        ([ne(["pow", "a", 2], 2)], [over(1, add(["pow", "a", 2], -2))]), OTHERS]),
    # What is over the line is of the second degree in r where a is not 0, and each is none where r is 1.
    ("S", over(mul("a", add(1, mul(-1, ["pow", "r", 2]))), add(1, mul(-1, "r"))), "r", [
        ([ne("a")], [over(add("S", mul(-1, "a")), "a")]), ([eq("a"), ne("S")], NONE),
        ([eq("S"), eq("a")], ["every-number-except", 1]), OTHERS]),
    # sin² 1 + cos² 1 − 1 is 0, and so the equation is of the first degree.
    (add(mul(add(["pow", ["sin", 1], 2], ["pow", ["cos", 1], 2], -1), over(["pow", "x", 2], "a")), "x"), "b", "x", [
        ([ne("a")], ["b"]), ([eq("a")], NO_VALUE)]),
    # tan a has no value where cos a is 0, and 1/tan a none where tan a is.
    ("h", mul("d", ["tan", "a"]), "h", [([ne(["cos", "a"])], [mul("d", ["tan", "a"])]), OTHERS]),
    (mul("x", ["tan", "a"]), 0, "x", [([ne(["cos", "a"]), ne(["tan", "a"])], [0]), OTHERS]),
    # Of x and c + ln x there is no product where x is 0, as ln 0 has no value.
    (over("m", add(["ln", "x"], "c")), 2, "m", [
        ([ne("c", mul(-1, ["ln", "x"])), ne("x")], [add(mul(2, "c"), mul(2, ["ln", "x"]))]),
        ([eq("c", mul(-1, ["ln", "x"]))], NO_VALUE), ([eq("x")], NO_VALUE)]),
    # Every number solves it at the one value of a at which any does.
    (mul(["sqrt", "x"], add(mul("a", ["sin", 2]), 1)), add(mul(-2, "a", ["sin", 1], ["cos", 1]), -1), "x", [
        ([ne("a", over(-1, ["sin", 2]))], NONE), ([eq("a", over(-1, ["sin", 2]))], EVERY)]),
]


# (1 + r)ⁿ, and a payment M on a loan P at the rate r over n periods. By hand, with q = (1 + r)ⁿ:
# M = Pr/(1 − 1/q) = Pr·q/(q − 1), P = M(q − 1)/(r·q) and 1/q = 1 − Pr/M, so n = −ln(1 − Pr/M)/ln(1 + r).
# At r = 0 it is 0/0. At r = −1 it has a value where n is below 0, as −1 at n = −2 and P = 1, and none where n is above 0.
GROWN = ["pow", add("r", 1), "n"]
LOAN = "M", over(mul("P", "r"), add(1, mul(-1, ["pow", add(1, "r"), mul(-1, "n")])))
OF_A_LOAN = [
    (*LOAN, "M", [([ne("r", -1), ne(GROWN, 1)], [over(mul("P", "r", GROWN), add(GROWN, -1))]), OTHERS]),
    (*LOAN, "P", [
        ([ne("r", -1), ne("r"), ne(GROWN, 1)], [over(mul("M", add(GROWN, -1)), mul("r", GROWN))]),
        ([eq("r")], NO_VALUE), OTHERS]),
    (*LOAN, "n", [
        ([["gt", add("r", 1), 0], ["lt", over(mul("P", "r"), "M"), 1], ne("P"), ne("r")],
         [over(mul(-1, ["ln", add(1, over(mul(-1, "P", "r"), "M"))]), ["ln", add("r", 1)])]),
        ([eq("r")], NO_VALUE), ([eq("P"), ne("M"), ne("r", -1), ne("r")], NONE), OTHERS]),
]


def powers_of_0():
    """Equations that a letter makes one with 0 to a power with another in it, and what is said of each where that is
    not 0. Where it is, some have a solution at some values of the power: x/(1 − 0ⁿ) = c is x = c where n is above 0."""
    power, turned = ["pow", "a", "n"], ["pow", "a", mul(-1, "n")]
    root = over(mul("c", add(power, -1)), power)
    return [
        (over("x", add(1, mul(-1, turned))), "c", [ne("a"), ne(power, 1)], [root]),
        (add(mul("a", "x"), power), 0, [ne("a")], [over(mul(-1, power), "a")]),
        (add(mul("a", "x"), power), 1, [ne("a")], [over(add(1, mul(-1, power)), "a")]),
        (mul(["pow", "a", add("n", -1)], "x"), 1, [ne(["pow", "a", add("n", -1)])], [["pow", "a", add(1, mul(-1, "n"))]]),
    ]


class WorkedTests(unittest.TestCase):
    def test_each_case_is_given_or_said_not_to_be(self):
        for left, right, variable, expected in WORKED + OF_A_LOAN:
            with self.subTest(left=left, right=right):
                self.assertEqual(reply(left, right, variable), expected)

    def test_a_case_of_0_to_a_power_with_a_letter_in_it_is_not_given(self):
        for left, right, where, expected in powers_of_0():
            with self.subTest(left=left, right=right):
                self.assertEqual(reply(left, right, "x"), [(where, expected), OTHERS])

    def test_a_line_with_0_to_a_power_with_a_letter_in_it_is_not_said_to_have_no_value(self):
        # x/(1 − 0⁻ⁿ) = c is x = c where n is below 0. Its key is of what solve cannot do.
        zero = add("a", mul(-1, "a"))
        for base in (0, zero):
            for left in (over("x", add(1, mul(-1, ["pow", base, mul(-1, "n")]))), over("x", ["pow", base, "n"]),
                         add("x", ["ln", ["pow", base, "n"]]), mul("x", ["pow", base, add("n", -1)])):
                data = request(json.dumps(["eq", left, "c"], separators=(",", ":")), "solve", '"x"')
                self.assertNotIn(b"not-defined", bridge.reply(data), left)
        # 0 to a number below 0 has none, whatever else is raised to a letter.
        for left in (over("x", add(1, ["pow", 0, -2])), over(["pow", "b", "n"], add("a", mul(-1, "a")))):
            self.assertEqual(reply(left, "x", "x"), [([], NO_VALUE)])

    def test_the_rate_of_a_loan_is_not_found(self):
        data = request(json.dumps(["eq", *LOAN], separators=(",", ":")), "solve", '"r"')
        self.assertEqual(json.loads(bridge.reply(data)), {"version": coding.VERSION, "failed": "cannot-solve"})

    def test_what_is_0_in_a_case_decides_what_else_is_said_in_it(self):
        # (m·k·x + k) + 2m = k²: where m is 0 it is k = k², so 0 or 1, and k = 1 shows that k is not 0.
        left = add(add(mul("m", "k", "x"), "k"), add("m", "m"))
        self.assertEqual(reply(left, mul("k", "k"), "x"), [
            ([ne("k"), ne("m")], [over(add(["pow", "k", 2], mul(-1, "k"), mul(-2, "m")), mul("k", "m"))]),
            ([eq("k"), ne("m")], NONE), ([eq("k"), eq("m")], EVERY),
            ([eq("m"), ne("k"), ne("k", 1)], NONE), ([eq("k", 1), eq("m")], EVERY)])

    def test_a_statement_too_wide_of_one_letter_is_said_as_it_stands(self):
        # b ≠ c·sin c − p − 2(sin c)/c is past one line, and what it was before a letter was taken out is not.
        left = over(add(mul("c", "x"), ["sin", "c"]), add(mul(add(["pow", "c", 2], -2), "x"), add("p", "b")))
        self.assertEqual(reply(left, 0, "x")[0][0], [ne("c"), ne(add(
            "b", "p", over(mul(-1, add(["pow", "c", 2], -2), ["sin", "c"]), "c")))])

    def test_solutions_that_are_all_ones_at_one_point_alone_say_the_letters(self):
        # |b − x| = |x + 1|/5 + k has four roots by the signs, all of them roots only where b = −1 and k = 0.
        found = reply(["abs", add("b", mul(-1, "x"))], add(over(["abs", add("x", 1)], 5), "k"), "x")
        self.assertEqual([where for where, _ in found[:-1]], [[["some", "b", "k"]]])
        self.assertEqual(found[-1], OTHERS)

    def test_an_equation_of_numbers_is_one_case_that_says_nothing_of_where(self):
        self.assertEqual(reply(mul(2, "x"), 4, "x"), [([], [2])])

    def test_a_part_with_e_to_a_long_decimal_in_it_has_its_case(self):
        # SymPy takes e^(−0.0693) as the 693rd power of a root of e, and is half a minute at what has it as it stands.
        def to(number, places):
            return e_to(["decimal", number, places])
        whole_ = mul(add(mul("a", "b", to(-693, 4)), mul("c", to(305, 3))), "x")
        at = over(mul(-1, "a", "b"), ["exp", over(3743, 10000)])
        self.assertEqual([where for where, _ in reply(whole_, "d", "x")], [[ne("c", at)], [eq("c", at), ne("d")], [eq("c", at), eq("d")]])


class FailingTests(unittest.TestCase):
    """What goes wrong in a case that was not asked for."""

    def cases_where(self, failing):
        """The cases of a·x = b where solve does as `failing` does once it has been asked the first time."""
        done, asked = bridge._done, []

        def again(*given):
            asked.append(given)
            return failing(len(asked)) or done(*given)
        with patch.attribute(bridge, "_done", again):
            return reply(mul("a", "x"), "b", "x"), len(asked)

    def test_a_case_that_fails_is_not_given_and_the_first_is(self):
        def fail(error):
            def failing(count):
                if count > 1:
                    raise error
            return failing
        first = [([ne("a")], [over("b", "a")]), OTHERS]
        for error in (ValueError("a fault"), RecursionError(), MemoryError(), coding.Refused("too-large"), ZeroDivisionError("a fault")):
            found, _ = self.cases_where(fail(error))
            self.assertEqual(found, first, error)

    def test_one_that_is_stopped_ends_the_work_and_leaves_what_there_is(self):
        def stop(count):
            if count > 1:
                raise KeyboardInterrupt
        self.assertEqual(self.cases_where(stop), ([([ne("a")], [over("b", "a")]), OTHERS], 2))

        def stop_later(count):
            if count > 2:
                raise KeyboardInterrupt
        found, count = self.cases_where(stop_later)
        self.assertEqual((found, count), ([([ne("a")], [over("b", "a")]), ([eq("a"), ne("b")], NONE), OTHERS], 3))

    def test_one_that_is_stopped_in_the_first_case_is_stopped(self):
        def stop(_):
            raise KeyboardInterrupt
        with self.assertRaises(KeyboardInterrupt):
            self.cases_where(stop)

    def test_a_fault_in_the_work_on_the_cases_leaves_the_first(self):
        def fault(*_):
            raise TypeError("a fault")
        with patch.attribute(whole, "_past_the_bounds", fault):
            self.assertEqual(reply(mul("a", "x"), "b", "x"), [([ne("a")], [over("b", "a")]), OTHERS])


class LimitTests(unittest.TestCase):
    def test_there_are_no_more_cases_than_are_given_and_that_is_said(self):
        for name, value in (("MOST_CASES", 2), ("MOST_ASKED", 1), ("MOST_DEEP", 1)):
            with patch.attribute(whole, name, value), self.subTest(name):
                self.assertEqual(reply(mul("a", "x"), "b", "x"), [
                    ([ne("a")], [over("b", "a")]), ([eq("a"), ne("b")], NONE), OTHERS])

    def test_a_statement_with_no_writing_is_not_left_out_of_the_first_case(self):
        # The letters are said in its place, and there is no case where it fails.
        wide = add(*(["pow", letter, power] for letter in "abcd" for power in (5, 7)))
        found = reply(mul(wide, "x"), 1, "x")
        self.assertEqual(found[0][0], [["some", "a", "b", "c", "d"]])
        self.assertEqual(found[-1], OTHERS)

    def test_solve_is_asked_no_more_often_than_it_may_be(self):
        asked, done = [], bridge._done

        def counted(*given):
            asked.append(given)
            return done(*given)
        with patch.attribute(bridge, "_done", counted):
            found = reply(add(*(over("x", letter) for letter in "abcd")), "m", "x")
        self.assertLessEqual(len(asked), whole.MOST_ASKED + 1)
        self.assertLessEqual(len(found), whole.MOST_CASES + 1)


if __name__ == "__main__":
    unittest.main()
