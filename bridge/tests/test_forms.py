"""A result's other forms, on a request of their own, from its first form
alone: which results have them, in what order, and which have none."""

import unittest

import bridge
from bridge import coding


def forms(expression):
    return bridge.reply(('{"version":3,"forms":%s}' % expression).encode("utf-8"))


def alone(expression):
    return ('{"version":3,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}'
            % expression).encode("utf-8")


class FormsTests(unittest.TestCase):
    def test_a_complex_number_that_is_not_rational_has_its_decimal(self):
        reply = forms('["add",1,["mul",["sqrt",2],["constant","i"]]]')
        self.assertIn(b'{"expression":["add",["decimal",100000000000000000000000000000,29],'
                      b'["mul",["decimal",141421356237309504880168872421,29],["constant","i"]]],'
                      b'"approximate":true}', reply)

    def test_what_has_no_other_form_is_given_alone(self):
        for expression in ('["div",1,3]', '["sin","x"]', '["list",["eq","x",-2],["eq","x",2]]',
                           '["matrix",[1,2],[3,4]]', '["div",3,2]', '["eq","x",["sqrt",2]]'):
            with self.subTest(expression):
                self.assertEqual(forms(expression), alone(expression))

    def test_an_expanded_form_past_the_bounds_is_not_worked_out(self):
        power = '["pow",["add","a","b","c","d","e","f"],40]'
        self.assertEqual(forms(power), alone(power))

    def test_a_request_for_forms_in_another_spelling_is_refused(self):
        for data in (b'{"version":3,"forms":"x" }', b'{"forms":"x","version":3}', b'{"version":3,"forms":1.5}'):
            with self.subTest(data):
                self.assertEqual(bridge.reply(data), coding.failure("could-not-do-this"))


if __name__ == "__main__":
    unittest.main()
