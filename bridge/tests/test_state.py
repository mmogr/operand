"""Putting SymPy's state back after a request that did not run to its end:
one stopped at any point, as a cancel stops it, or one that raised inside
SymPy, leaves every worked example giving its reply byte for byte."""

import sys
import unittest

import sympy
import sympy.core.cache

import bridge
from bridge import operations, state
from bridge.tests import fixture, patch, replies
from bridge.tests.test_coding import request


class Stop(KeyboardInterrupt):
    """A cancel, as the interpreter's interrupt raises it."""


def stopped(data, after):
    """Sends `data`, stopping the request after `after` lines of Python, as
    an interrupt lands; whether it stopped. The state is recorded first, as
    the app records it before any request, so there is one to put back."""
    if state.STATE is None:
        state.record()
    count = [0]

    def trace(frame, event, argument):
        if event == "line":
            count[0] += 1
            if count[0] == after:
                raise Stop
        return trace
    sys.settrace(trace)
    try:
        replies.reply(data)
        return False
    except Stop:
        return True
    finally:
        sys.settrace(None)


class StateTests(unittest.TestCase):
    def setUp(self):
        state.record()

    def assert_every_example_gives_its_reply(self):
        for name, values in fixture.sections()["requests"]:
            with self.subTest(name):
                self.assertEqual(bridge.reply(values["request"]), values["reply"])

    def test_a_request_stopped_at_any_point_and_restored_leaves_every_example_as_it_was(self):
        landed = 0
        for name, values in fixture.sections()["requests"]:
            for after in (50, 500, 5_000, 50_000):
                with self.subTest(name=name, after=after):
                    sympy.core.cache.clear_cache()
                    if stopped(values["request"], after):
                        landed += 1
                        state.restore()
        self.assertGreater(landed, 10)
        self.assert_every_example_gives_its_reply()

    def test_what_a_stopped_request_changed_is_put_back(self):
        table = sympy.core.cache.__dict__
        table["planted"] = 1
        sympy.Integer.planted = 2
        state.restore()
        self.assertNotIn("planted", table)
        self.assertFalse(hasattr(sympy.Integer, "planted"))

    def test_sympys_global_parameters_are_put_back(self):
        parameters = sympy.core.parameters.global_parameters
        parameters.evaluate = False
        parameters.distribute = False
        state.restore()
        self.assertTrue(parameters.evaluate)
        self.assertTrue(parameters.distribute)

    def test_a_request_that_raises_inside_sympy_is_put_back_by_the_bridge(self):
        def raises(_, value, __):
            sympy.Integer.planted = 3
            raise ValueError("half done")
        with patch.entry(operations.OPERATIONS, "simplify", raises):
            self.assertEqual(replies.reply(request('"x"')), b'{"version":6,"failed":"could-not-do-this"}')
        self.assertFalse(hasattr(sympy.Integer, "planted"))
        self.assert_every_example_gives_its_reply()

    def test_a_module_a_whole_request_loads_is_kept_by_a_later_restore(self):
        name = "sympy.physics.optics"
        self.assertNotIn(name, sys.modules, "loaded before the request that is to load it")

        def loads(_, value):
            import sympy.physics.optics  # noqa: F401 - the request loads it
            return value
        with patch.entry(operations.OPERATIONS, "simplify", loads):
            reply = replies.reply(request('"x"'))
        self.assertEqual(reply, b'{"version":6,"forms":[{"expression":"x","approximate":false}],"checked":"no"}')
        state.restore()
        self.assertIn(name, sys.modules)


if __name__ == "__main__":
    unittest.main()
