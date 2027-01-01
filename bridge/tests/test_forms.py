"""A result's other forms, on a request of their own, from its first form
alone: which results have them, in what order, and which have none."""

import unittest

from bridge import coding
from bridge.tests import replies


def forms(expression):
    return replies.reply(('{"version":6,"forms":%s}' % expression).encode("utf-8"))


def alone(expression):
    return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}'
            % expression).encode("utf-8")


class FormsTests(unittest.TestCase):
    def test_a_complex_number_that_is_not_rational_has_its_decimal(self):
        reply = forms('["add",1,["mul",["sqrt",2],["constant","i"]]]')
        self.assertIn(b'{"expression":["add",["decimal",100000000000000000000000000000,29],'
                      b'["mul",["decimal",141421356237309504880168872421,29],["constant","i"]]],'
                      b'"approximate":true}', reply)

    def test_what_has_no_other_form_is_given_alone(self):
        for expression in ('["div",1,3]', '["sin","x"]', '["list",["eq","x",-2],["eq","x",2]]',
                           '["matrix",[1,2],[3,4]]', '["div",3,2]', '["list",["sqrt",2],["sqrt",3]]'):
            with self.subTest(expression):
                self.assertEqual(forms(expression), alone(expression))

    def test_a_number_whose_two_parts_are_rational_has_no_form_marked_approximate(self):
        i = '["constant","i"]'
        for number in (i, '["mul",-1,%s]' % i, '["add",1,%s]' % i):
            with self.subTest(number):
                self.assertEqual(forms(number), alone(number))
        product = '["div",["mul",["add",1,%s],["add",2,%s]],5]' % (i, i)
        reply = forms(product)
        self.assertNotIn(b'"approximate":true', reply)
        self.assertIn(b'["add",["div",1,5],["div",["mul",3,["constant","i"]],5]]', reply)
        # One whose real part alone is rational is a decimal still.
        self.assertIn(b'"approximate":true', forms('["add",1,["mul",["sqrt",2],%s]]' % i))

    def test_an_expanded_form_past_the_bounds_is_not_worked_out(self):
        power = '["pow",["add","a","b","c","d","e","f"],40]'
        self.assertEqual(forms(power), alone(power))

    def test_a_request_for_forms_in_another_spelling_is_refused(self):
        for data in (b'{"version":6,"forms":"x" }', b'{"forms":"x","version":6}', b'{"version":6,"forms":1.5}'):
            with self.subTest(data):
                self.assertEqual(replies.reply(data), coding.failure("could-not-do-this"))


if __name__ == "__main__":
    unittest.main()
