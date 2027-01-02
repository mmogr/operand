"""Every case of fixtures/expressions.json, which the Swift tests read too:
each structure is built, or refused by name; each worked example's request
gives its reply byte for byte; the kinds of remark are the app's, in its
order; where a result holds is written as the app reads it, and what the app
refuses is refused; the bridge works exactly the operations the
table has examples of, each with the table's count of arguments; and every
key the bridge gives is a key of the table of sentences."""

import json
import unittest

import bridge
from bridge import build, coding, operations, remarks, sentences
from bridge import cases as answers
from bridge.tests import fixture

# What a remark and a condition of the fixture are written beside: an operation on letters they may be of.
LETTERS = [coding.Name(letter) for letter in "abcdkrAP"]
ASKED = "simplify", ["add", *LETTERS], []
SOLVED = "solve", ["eq", coding.Name("x"), 1], [coding.Name("x")]


def of_one(kinds, only_where=()):
    return answers.of_one(ASKED, [(1, False)], "symbolically", kinds, only_where)


class FixtureTests(unittest.TestCase):
    def test_every_request_gives_its_reply_byte_for_byte(self):
        cases = fixture.sections()["requests"]
        self.assertGreater(len(cases), 0)
        for name, values in cases:
            with self.subTest(name):
                self.assertEqual(bridge.reply(values["request"]), values["reply"])

    def test_every_request_for_other_forms_gives_its_reply_byte_for_byte(self):
        cases = fixture.sections()["forms"]
        self.assertGreater(len(cases), 0)
        for name, values in cases:
            with self.subTest(name):
                self.assertEqual(bridge.reply(values["request"]), values["reply"])

    def test_the_bridge_works_the_operations_of_the_table_each_with_its_count_of_arguments(self):
        # The table holds an example of each of its operations, and the
        # fixture an entry for each example, so the operations its examples
        # ask for are the table's.
        asked = {}
        for name, values in fixture.sections()["requests"]:
            found = json.loads(values["request"])
            with self.subTest(name):
                self.assertEqual(asked.setdefault(found["operation"], len(found["arguments"])),
                                 len(found["arguments"]))
        self.assertEqual(list(asked), list(coding.OPERATIONS))
        self.assertEqual(list(operations.OPERATIONS), list(coding.OPERATIONS))
        self.assertEqual(operations.ARGUMENTS, asked)

    def test_every_structure_is_built_and_every_head_is_known(self):
        for name, values in fixture.sections()["structures"]:
            with self.subTest(name):
                structure = coding.structure(json.loads(values["expression"], parse_int=coding.whole))
                if isinstance(structure, list):
                    head = structure[0]
                    known = head in coding.HEADS or head in build.FUNCTIONS or head in ("constant", "decimal",
                                                                                         "matrix")
                    self.assertTrue(known, "a head the bridge does not build: %s" % head)
                if isinstance(structure, list) and structure[0] in (
                        "define", "lt", "gt", "le", "ge", "system", "matrix-of"):
                    with self.assertRaises(coding.Refused):
                        build.build(structure)
                else:
                    build.build(structure)

    def test_the_kinds_of_remark_are_the_apps_and_go_together_as_its_do(self):
        # The fixture holds each kind the app has, in their order, then each two of
        # them that one result may have.
        cases = [(tuple(name.split(" ")), values["said"]) for name, values in fixture.sections()["remarks"]]
        self.assertEqual([kinds for kinds, _ in cases if len(kinds) == 1], [(kind,) for kind in remarks.KINDS])
        for kinds, reply in cases:
            with self.subTest(kinds):
                self.assertEqual(of_one(kinds), reply)
        for pair in [(one, other) for place, one in enumerate(remarks.KINDS) for other in remarks.KINDS[place + 1:]]:
            if pair not in dict(cases):
                with self.subTest(pair), self.assertRaises(ValueError):
                    of_one(pair)
        with self.assertRaises(ValueError):
            of_one(["planted"])

    def test_where_a_result_holds_is_written_as_the_app_reads_it_and_what_the_app_refuses_is_a_mistake(self):
        sections = fixture.sections()
        self.assertGreater(len(sections["conditions"]), 0)
        for name, values in sections["conditions"]:
            with self.subTest(name):
                (case,), is_whole = answers.decoded(ASKED, values["holds"])
                self.assertFalse(is_whole)
                self.assertEqual(answers.encoded(ASKED, [case], is_whole), values["holds"])
                # An operation gives statements or names, and never both.
                where = case["where"]
                if where[-1][0] != "some" or len(where) == 1:
                    self.assertEqual(of_one((), where[0][1:] if where[0][0] == "some" else where), values["holds"])
        self.assertGreater(len(sections["not-conditions"]), 0)
        for name, values in sections["not-conditions"]:
            with self.subTest(name), self.assertRaises(coding.Refused):
                answers.decoded(ASKED, values["refused"])

    def test_every_answer_written_by_hand_reads_and_is_written_again_and_no_other_is_taken(self):
        sections = fixture.sections()
        self.assertGreater(len(sections["answers"]), 0)
        for name, values in sections["answers"]:
            with self.subTest(name):
                asked = coding.request(values["asked"])
                cases, is_whole = answers.decoded(asked, values["answer"])
                self.assertEqual(answers.encoded(asked, cases, is_whole), values["answer"])
                self.assertEqual(is_whole, b'"others":' not in values["answer"])
                # What is linear is answered so (test_systems.py, test_unknown_matrix.py), and what is not is not solved for
                # more than one unknown.
                names, size = answers.unknowns(asked[2][0] if asked[2] else coding.Name("x"))
                if len(names) > 1 or size:
                    reply = bridge.reply(values["asked"])
                    self.assertTrue(b'"cases":' in reply or reply == coding.failure("cannot-solve"), reply)
        self.assertGreater(len(sections["not-answers"]), 0)
        for name, values in sections["not-answers"]:
            with self.subTest(name):
                asked = coding.request(values["asked"])
                with self.assertRaises(coding.Refused):
                    answers.decoded(asked, values["none"])

    def test_every_key_the_bridge_gives_is_a_key_of_the_table(self):
        failures = dict(fixture.sections()["failures"])
        for key in sentences.KEYS:
            with self.subTest(key):
                self.assertIn(key, failures)
                is_an_answer = answers.says("solve", key) and key != "not-defined"
                self.assertEqual(answers.of_a_sentence(SOLVED, key) if is_an_answer else coding.failure(key),
                                 failures[key]["reply"])


if __name__ == "__main__":
    unittest.main()
