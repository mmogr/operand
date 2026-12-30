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
from bridge.tests import fixture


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
                if isinstance(structure, list) and structure[0] in ("define", "lt", "gt", "le", "ge", "system"):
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
                self.assertEqual(coding.result([(1, False)], "symbolically", set(kinds)), reply)
        for pair in [(one, other) for place, one in enumerate(remarks.KINDS) for other in remarks.KINDS[place + 1:]]:
            if pair not in dict(cases):
                with self.subTest(pair), self.assertRaises(ValueError):
                    coding.result([(1, False)], "symbolically", set(pair))
        with self.assertRaises(ValueError):
            coding.result([(1, False)], "symbolically", {"planted"})

    def test_where_a_result_holds_is_written_as_the_app_reads_it_and_what_the_app_refuses_is_a_mistake(self):
        sections = fixture.sections()
        self.assertGreater(len(sections["conditions"]), 0)
        for name, values in sections["conditions"]:
            with self.subTest(name):
                condition = json.loads(values["holds"])["only-where"]
                self.assertEqual(coding.result([(1, False)], "symbolically", (), condition), values["holds"])
        self.assertGreater(len(sections["not-conditions"]), 0)
        for name, values in sections["not-conditions"]:
            with self.subTest(name):
                condition = json.loads(values["refused"])["only-where"]
                if condition == []:
                    # None is written for it, as for a result that holds wherever it has a value.
                    self.assertNotIn(b"only-where", coding.result([(1, False)], "symbolically", (), condition))
                    continue
                with self.assertRaises(ValueError):
                    coding.result([(1, False)], "symbolically", (), condition)

    def test_every_key_the_bridge_gives_is_a_key_of_the_table(self):
        failures = dict(fixture.sections()["failures"])
        for key in sentences.KEYS:
            with self.subTest(key):
                self.assertIn(key, failures)
                self.assertEqual(coding.failure(key), failures[key]["reply"])


if __name__ == "__main__":
    unittest.main()
