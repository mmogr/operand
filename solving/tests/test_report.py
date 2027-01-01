"""What a run says of the replies: which changes fail it, and which of the
equations refused, false and moved are counted."""

import os
import sys
import unittest

from solving import ask, report
from solving.judge import Verdict

RIGHT, REFUSED, FALSE = Verdict("right"), Verdict("refused", ("cannot-solve",)), Verdict("false", ("a solution",))


def asked(question, replies, verdicts, kind="one piece", declines=("", "")):
    return report.Asked(kind, question, replies, [1.0, 1.5], verdicts, declines)


class ReportTests(unittest.TestCase):
    def test_a_true_no_solution_is_lost_by_any_reply_that_says_less(self):
        everywhere, real = "! no-solution", "! no-real-solution"
        for before, after, lost in [(everywhere, everywhere, False), (real, real, False), (real, everywhere, False),
                                    (everywhere, real, True), (everywhere, "! cannot-solve", True), (real, "! late", True),
                                    (everywhere, "x = 1 ; symbolically", True),
                                    (everywhere, everywhere + " ; only where a ≠ 0 || ! every-number ; only where a = 0", False),
                                    (everywhere, "x = 1/a ; symbolically ; only where a ≠ 0 || " + everywhere + " ; only where a = 0", True)]:
            self.assertEqual(report.is_lost(before, after), lost, (before, after))

    def test_the_table_counts_each_verdict_by_kind_and_by_names(self):
        rows = [asked("x = 1 ; x", ["x = 1 ; symbolically"], [RIGHT]), asked("x = a ; x", ["! cannot-solve"], [REFUSED]),
                asked("ln(x) = a ; x", ["x = 1 ; symbolically"], [FALSE], "a product")]
        lines = {line[:18].strip(): line[18:].split() for line in report.table(rows, 0)}
        self.assertEqual(lines["one piece"][:5], ["2", "1", "50%", "1", "0"])
        self.assertEqual(lines["a product"][:5], ["1", "0", "0%", "0", "1"])
        self.assertEqual(lines["with other names"][:5], ["2", "1", "50%", "0", "1"])
        self.assertEqual(lines["all"][:5], ["3", "1", "33%", "1", "1"])
        self.assertIn("refused, by the reply: cannot-solve 1", list(report.reasons(rows, 0)))
        self.assertEqual(len(list(report.false(rows, 0))), 1)

    def test_an_answer_that_says_too_little_is_counted_and_shown_apart(self):
        rows = [asked("sqrt(x) = a ; x", ["x = a^2 ; symbolically ; only where a > 0"], [Verdict("right", narrow="a = 0")])]
        lines = {line[:18].strip(): line[18:].split() for line in report.table(rows, 0)}
        self.assertEqual(lines["all"][:6], ["1", "0", "0%", "1", "0", "1"])
        (said,) = report.narrow(rows, 0)
        self.assertIn("holds at a = 0", said)
        self.assertEqual(list(report.narrow([asked("x = 1 ; x", ["x = 1 ; symbolically"], [RIGHT])], 0)), [])

    def test_two_bridges_side_by_side_show_what_was_lost_and_a_kind_refused_more(self):
        rows = [asked("x = 1 ; x", ["x = 1 ; symbolically", "! cannot-solve"], [RIGHT, REFUSED]),
                asked("x = 2 ; x", ["! cannot-solve", "x = 2 ; symbolically"], [REFUSED, RIGHT], "a product"),
                asked("x = 3 ; x", ["! cannot-solve", "x = 1 ; symbolically"], [REFUSED, FALSE], "a product")]
        said = "\n".join(report.moved(rows))
        self.assertIn("right, now refused: x = 1 ; x", said)
        self.assertIn("refused, now false: x = 3 ; x", said)
        self.assertNotIn("x = 2 ; x\n", said)
        self.assertIn("kinds with more refused than before: one piece\n", said)
        self.assertIn("time: 3.0 s and 4.5 s, +50 %", said)

    def test_the_saved_replies_that_changed_are_listed_but_for_those_written_another_way(self):
        rows = [asked("x = 1 ; x", ["x = 1 ; symbolically"] * 2, [None, None]),
                asked("x = 2 ; x", ["! no-solution", "! cannot-solve"], [RIGHT, REFUSED]),
                asked("x = 4 ; x", ["x = 2^2 ; symbolically", "x = 4 ; symbolically"], [RIGHT, RIGHT])]
        said = "\n".join(report.changes(rows, ["", "another sentence", ""], ["", "none", ""]))
        self.assertIn("3 replies: 1 as saved, 1 the same answer written another way, 1 changed", said)
        self.assertIn("changed, by the verdict on each: right to refused 1", said)
        self.assertIn("that is lost, of 1: 1", said)

    def test_the_reasons_of_the_method_add_up_to_the_equations_refused_that_it_declines(self):
        rows = [asked("x = 1 ; x", ["! cannot-solve"], [REFUSED], declines=["too many steps"]),
                asked("x = 2 ; x", ["! cannot-solve"], [REFUSED], declines=["too many steps"]),
                asked("x = 3 ; x", ["! cannot-solve"], [REFUSED], declines=["pieces of several kinds"]),
                asked("x = 4 ; x", ["! cannot-solve"], [REFUSED]),
                asked("x = 5 ; x", ["x = 5 ; symbolically"], [RIGHT], declines=["too many steps"]),
                asked("x = a ; x", ["x = a ; symbolically"], [RIGHT])]
        said = list(report.method(rows, 0))
        self.assertEqual(said[0], "the method, of the 4 refused: declines 3 and does not decline 1")
        self.assertEqual(said[1:3], ["     2  too many steps", "     1  pieces of several kinds"])
        self.assertIn("numbers alone: declines 4 of 5, 80%; refused by solve too 3, 60%", said[3])
        self.assertIn("with other names: declines 0 of 1, 0%", said[4])

    def test_a_module_of_the_method_by_another_name_leaves_no_method_which_is_seen(self):
        used = ["build", "coding", "decide", "inner", "limits", "rows", "sizes", "stands"]
        there = {name: sys.modules.pop(name) for name in list(sys.modules) if name.split(".")[0] == "bridge"}
        self.addCleanup(sys.modules.update, there)
        self.addCleanup(sys.modules.pop, "bridge", None)
        for renamed in used:
            planted = type(sys)("bridge")
            for name in ["state", *used]:
                setattr(planted, name + "_renamed" if name == renamed else name, None)
            sys.modules["bridge"] = planted
            ((why, _),) = ask.reasons([("x = 1 ; x", 1)])
            self.assertEqual(why, ask.NO_METHOD, renamed)
            self.assertTrue(report.is_not_asked([asked("x = 1 ; x", [], [], declines=[why])], 0))
        self.assertFalse(report.is_not_asked([asked("x = 1 ; x", [], [])], 0))

    def test_a_bridge_with_no_method_is_said_to_have_none(self):
        rows = [asked("x = 1 ; x", ["! cannot-solve"], [REFUSED], declines=["no method"])]
        self.assertEqual(list(report.method(rows, 0)), ["this bridge has no method that says why it declines"])

    def test_three_misses_one_after_another_by_neither_a_row_nor_a_rewrite_are_said_to_show_the_decision_wrong(self):
        def said(*ways):
            return report.mended([["1", "a class", way] for way in ways], ["1"])
        self.assertIn("other 1; of the misses, the last 1 mended by neither", said("other"))
        self.assertIn("the last 2 mended", said("other", "row", "other", "other"))
        self.assertNotIn("which shows", said("other", "other", "other", "rewrite"))
        self.assertIn("a rewrite, which shows ADR 0012 wrong", said("row", "other", "other", "other"))
        with self.assertRaises(ValueError):
            said("a table")

    def test_a_step_counts_as_no_other_and_breaks_no_run_of_them_and_is_one_the_decision_names(self):
        def said(*ways):
            return report.mended([["1", "a class", way] for way in ways], ["1"])
        self.assertIn("step 4; of the misses, the last 0 mended", said("step", "step", "step", "step"))
        self.assertIn("which shows", said("other", "step", "other", "step", "other", "step"))
        with self.assertRaises(ValueError):
            report.mended([["2", "a class", "step"]], ["1"])

    def test_a_figure_past_the_one_held_fails_and_a_line_more_in_the_method_is_one(self):
        root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
        now = report.lines(root)
        with open(os.path.join(root, "bridge", "limits.py"), encoding="utf-8") as handle:
            self.assertGreater(now, len(handle.readlines()) * len(report.METHOD) // 2)
        held = {"refused": 3, "false": 0, "lines": now}
        self.assertEqual(report.over({"refused": 3, "false": 0, "lines": now}, held), ([], False))
        # Planted: one line more than is held, as a module that grew by a line has.
        said, past = report.over({"refused": 3, "false": 0, "lines": now + 1}, held)
        self.assertEqual((said, past), (["lines: %d, and solving/held.txt holds %d" % (now + 1, now)], True))
        self.assertTrue(report.over({"refused": 3, "false": 1, "lines": now}, held)[1])
        said, past = report.over({"refused": 2, "false": 0, "lines": now - 1}, held)
        self.assertEqual((len(said), past), (2, False))
        self.assertIn("put the lower figure there", said[1])

    def test_what_the_method_was_not_written_for_is_printed_with_its_equation(self):
        said = list(report.unforeseen("a tree", [("x = 1 ; x", "ZeroDivisionError")]))
        self.assertEqual(said, ["the method was not written for what it met in 1 of those asked: a tree",
                                "  x = 1 ; x: ZeroDivisionError"])
        self.assertIn("in 0 of those", next(report.unforeseen("a tree", [])))
