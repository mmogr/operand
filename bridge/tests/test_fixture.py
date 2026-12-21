"""Every case of fixtures/expressions.json, which the Swift tests read too:
each structure is built, or refused by name; each worked example's request
gives its reply byte for byte; and every key the bridge gives is a key of
the table of sentences."""

import json
import unittest

import bridge
from bridge import build, coding, sentences
from bridge.tests import fixture


class FixtureTests(unittest.TestCase):
    def test_every_request_gives_its_reply_byte_for_byte(self):
        cases = fixture.sections()["requests"]
        self.assertEqual(len(cases), 7)
        for name, values in cases:
            with self.subTest(name):
                self.assertEqual(bridge.reply(values["request"]), values["reply"])

    def test_every_structure_is_built_and_every_head_is_known(self):
        for name, values in fixture.sections()["structures"]:
            with self.subTest(name):
                structure = coding.structure(json.loads(values["expression"], parse_int=coding.whole))
                if isinstance(structure, list):
                    head = structure[0]
                    known = head in coding.HEADS or head in build.FUNCTIONS or head in ("constant", "decimal",
                                                                                         "matrix")
                    self.assertTrue(known, "a head the bridge does not build: %s" % head)
                if isinstance(structure, list) and structure[0] == "define":
                    with self.assertRaises(coding.Refused):
                        build.build(structure)
                else:
                    build.build(structure)

    def test_every_key_the_bridge_gives_is_a_key_of_the_table(self):
        failures = dict(fixture.sections()["failures"])
        for key in sentences.KEYS:
            with self.subTest(key):
                self.assertIn(key, failures)
                self.assertEqual(coding.failure(key), failures[key]["reply"])


if __name__ == "__main__":
    unittest.main()
