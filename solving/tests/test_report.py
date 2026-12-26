"""What a run says of the replies: which changes fail it, and which of the
equations refused, false and moved are counted."""

import unittest

from solving import report
from solving.judge import Verdict

RIGHT, REFUSED, FALSE = Verdict("right"), Verdict("refused", ("cannot-solve",)), Verdict("false", ("a solution",))


def asked(question, replies, verdicts, kind="one piece"):
    return report.Asked(kind, question, replies, [1.0, 1.5], verdicts)


class ReportTests(unittest.TestCase):
    def test_a_true_no_solution_is_lost_by_any_reply_that_says_less(self):
        everywhere, real = "! no-solution", "! no-real-solution"
        for before, after, lost in [(everywhere, everywhere, False), (real, real, False), (real, everywhere, False),
                                    (everywhere, real, True), (everywhere, "! cannot-solve", True), (real, "! late", True),
                                    (everywhere, "x = 1 ; symbolically", True)]:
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
