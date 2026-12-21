"""No string reaches SymPy's parser. SymPy reads a str given where it wants
an expression with parse_expr; with parse_expr made to refuse, every worked
example still gives its reply, and parse_expr is never called."""

import unittest

import sympy
import sympy.parsing.sympy_parser

import bridge
from bridge.tests import fixture, patch


class NoParseTests(unittest.TestCase):
    def test_no_example_reaches_the_parser(self):
        calls = []

        def refuse(*arguments, **_):
            calls.append(arguments)
            raise AssertionError("a string reached SymPy's parser")
        with patch.attribute(sympy.parsing.sympy_parser, "parse_expr", refuse):
            with self.assertRaises(Exception):
                sympy.sympify("x + 1")
            self.assertEqual(len(calls), 1)
            for name, values in fixture.sections()["requests"]:
                with self.subTest(name):
                    self.assertEqual(bridge.reply(values["request"]), values["reply"])
            self.assertEqual(len(calls), 1)


if __name__ == "__main__":
    unittest.main()
