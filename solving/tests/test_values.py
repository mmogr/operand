"""What an integral, a sum, a product, a limit and a derivative come to by their definitions (solving/values.py), and what the
judge of several unknowns says of answers to equations with one in them."""

import unittest

import mpmath as mp

from solving import ranks, values

INFINITY = ["constant", "infinity"]


def over(name):
    return ["div", 1, name]


class ValuesTests(unittest.TestCase):
    def test_each_comes_to_what_it_is_defined_as(self):
        with mp.workdps(ranks.mp.mp.dps):
            for part, wanted in ((["integral", over("t"), "t", 1, 2], mp.log(2)), (["integral", over("a"), "a", 1, 2], mp.log(2)),
                                 (["integral", ["mul", "a", "t"], "t", 0, "a"], mp.mpf(27) / 2),
                                 (["sum", over("k"), "k", 1, 3], mp.mpf(11) / 6), (["sum", over(["pow", "k", 2]), "k", 1, INFINITY], mp.zeta(2)),
                                 (["product", ["div", "k", ["add", "k", 1]], "k", 1, 3], mp.mpf(1) / 4),
                                 (["limit", ["div", ["sin", ["mul", "a", "t"]], "t"], "t", 0], mp.mpf(3)),
                                 (["limit-left", ["div", ["abs", "t"], "t"], "t", 0], mp.mpf(-1)),
                                 (["limit", ["pow", ["add", 1, over("t")], "t"], "t", INFINITY], mp.e),
                                 (["derivative", ["pow", "a", 3], "a"], mp.mpf(27))):
                with self.subTest(part):
                    self.assertLess(abs(values.value(part, {"a": mp.mpf(3)}) - wanted), mp.mpf(10) ** -40)

    def test_what_has_no_value_is_seen_to_have_none(self):
        for part in (["integral", over("t"), "t", -1, 2], ["integral", over("t"), "t", 0, 1],
                     ["integral", over(["add", "t", "a"]), "t", 1, 2], ["sum", over(["add", "k", "a"]), "k", 1, 3],
                     ["limit", ["div", ["abs", "t"], "t"], "t", 0], ["limit", over("t"), "t", 0], ["sum", "k", "k", 1, "a"]):
            with self.subTest(part), self.assertRaises(values.NoValue):
                values.value(part, {"a": mp.mpf(-3) / 2 if part[0] == "integral" else mp.mpf(-2)})

    def test_a_gap_that_closes_is_no_pole_and_a_line_with_no_value_has_no_integral(self):
        for part, wanted in ((["integral", ["div", "t", "t"], "t", -1, 2], 3), (["integral", ["ln", "t"], "t", 0, 1], -1),
                             (["integral", over(["sqrt", "t"]), "t", 0, 1], 2), (["integral", ["div", "t", "t"], "t", 2, -1], -3)):
            with self.subTest(part):
                self.assertLess(abs(values.value(part, {}) - wanted), mp.mpf(10) ** -20)
        with mp.workdps(ranks.DIGITS):
            power = ["integral", ["pow", ["constant", "e"], "t"], "t", 1, 2]
            self.assertLess(abs(values.value(power, {}) - mp.e ** 2 + mp.e), mp.mpf(10) ** -70)
        beside = ["add", "t", "a"]
        for line, wanted in ((["div", 1, ["sqrt", beside]], mp.mpc(2, -2) * mp.sqrt(mp.mpf(1) / 2)), (["div", beside, beside], 1)):
            # Its pole is where a part ends, at the middle.
            self.assertLess(abs(values.value(["integral", line, "t", 0, 1], {"a": mp.mpf(-1) / 2}) - wanted), mp.mpf(10) ** -40)
        cancels = ["integral", ["add", ["pow", "t", 2], "a"], "t", 1, "a"]
        self.assertEqual(values.value(cancels, {"a": -2 - mp.sqrt(3)}), 0)
        self.assertGreater(abs(values.value(cancels, {"a": -2 - mp.sqrt(3) + mp.mpf(10) ** -20})), mp.mpf(10) ** -20)
        no_length = ["integral", ["div", "t", "b"], "t", 0, "b"]
        self.assertLess(abs(values.value(no_length, {"b": mp.mpf(3)}) - mp.mpf(3) / 2), mp.mpf(10) ** -40)
        for part, at in ((no_length, {"b": mp.mpf(0)}), (["integral", over(["pow", "t", 2]), "t", -1, 1], {}),
                         (["integral", over(["mul", ["add", "t", ["mul", -1, ["div", 1, 3]]], "t"]), "t", 1, -1], {})):
            with self.subTest(part), self.assertRaises(values.NoValue):
                values.value(part, at)

    def test_what_each_runs_over_is_no_name_of_the_whole(self):
        self.assertEqual(values.names(["add", ["integral", ["mul", "b", "a"], "a", 0, "k"], "c"]), {"b", "k", "c"})
        self.assertEqual(values.names(["derivative", ["pow", "a", 2], "a"]), {"a"})

    def test_a_case_of_a_name_that_is_run_over_is_false(self):
        def judged(part, *cases):
            asked = ["system", ["eq", "x", part], ["eq", "y", "a"]]
            return ranks.judged(asked, ["x", "y"], {"version": 6, "cases": list(cases)}).kind

        def case(value, *where):
            return {**({"where": list(where)} if where else {}), "checked": "symbolically",
                    "forms": [{"expression": ["system", ["eq", "x", value], ["eq", "y", "a"]], "approximate": False}]}
        for part, value in ((["integral", over("a"), "a", 1, 2], ["ln", 2]), (["sum", over("a"), "a", 1, 2], ["div", 3, 2])):
            with self.subTest(part):
                self.assertEqual(judged(part, case(value)), "right")
                self.assertEqual(judged(part, case(value, ["ne", "a", 0]), {"where": [["eq", "a", 0]], "failed": "not-defined"}), "false")
                self.assertEqual(judged(part, case(1)), "false")
        # It is 0 but where a is 0, and there it is 1.
        jumps = ["limit", ["div", ["sin", "t"], ["add", "t", "a"]], "t", 0]
        self.assertEqual(judged(jumps, case(0)), "false")
        self.assertEqual(judged(jumps, case(0, ["ne", "a", 0])), "false")
        self.assertEqual(judged(jumps, case(0, ["ne", "a", 0]), case(1, ["eq", "a", 0])), "right")

    def test_a_step_beside_a_whole_number_is_not_lost_in_an_exponent(self):
        for a in (3, 37):
            at = {"a": mp.mpf(a)}
            waved = ["limit", ["div", ["add", ["pow", ["constant", "e"], ["mul", "a", "t"]], -1], "t"], "t", 0]
            self.assertLess(abs(values.value(waved, at) - a), mp.mpf(10) ** -40)
            # 37³⁷ is no limit without end.
            wanted = mp.mpf(a) ** a * (mp.log(a) + 1)
            self.assertLess(abs(values.value(["derivative", ["pow", "a", "a"], "a"], at) / wanted - 1), mp.mpf(10) ** -40)

    def test_a_sum_without_end_is_the_sum_of_what_each_term_comes_to(self):
        both = ["sum", ["add", ["div", "a", ["pow", "k", 2]], ["div", 1, ["pow", 2, "k"]]], "k", 1, ["constant", "infinity"]]
        self.assertLess(abs(values.value(both, {"a": mp.mpf(37)}) - 37 * mp.pi ** 2 / 6 - 1), mp.mpf(10) ** -40)

    def test_a_limit_of_0_is_0_and_no_solution_is_told_by_it(self):
        nothing = ["limit", ["div", ["sin", "t"], ["add", "t", 3]], "t", 0]
        self.assertEqual(values.value(nothing, {}), 0)
        asked = ["system", ["eq", 0, nothing], ["eq", "x", 5]]
        said = {"checked": "symbolically", "forms": [{"expression": ["eq", "x", 5], "approximate": False}]}
        self.assertEqual(ranks.judged(asked, ["x"], {"version": 6, "cases": [said]}).kind, "right")


if __name__ == "__main__":
    unittest.main()
