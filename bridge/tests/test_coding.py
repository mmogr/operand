"""The encoded form as the bridge reads and writes it: what the Swift reader
refuses, the bridge refuses, and a whole number of any length is held digit
for digit."""

import unittest

import bridge
from bridge import coding

REFUSED = b'{"version":2,"failed":"could-not-do-this"}'


def request(expression, operation="simplify", arguments=""):
    return ('{"version":2,"operation":"%s","expression":%s,"arguments":[%s]}' % (
        operation, expression, arguments)).encode("utf-8")


class CodingTests(unittest.TestCase):
    def test_a_request_in_any_other_spelling_is_refused(self):
        refused = [
            b'{"version":2, "operation":"simplify","expression":"x","arguments":[]}',
            b'{"version":3,"operation":"simplify","expression":"x","arguments":[]}',
            b'{"version":1,"operation":"simplify","expression":"x","arguments":[]}',
            b'{"version":true,"operation":"simplify","expression":"x","arguments":[]}',
            b'{"operation":"simplify","version":2,"expression":"x","arguments":[]}',
            b'{"version":2,"operation":"plot","expression":"x","arguments":[]}',
            request("1.5"), request("1e3"), request("007"), request('"\\u0078"'), request('"x1"'),
            request('"pi"'.replace("pi", "\u03c0")), request('["add","x"]'), request('["sin"]'),
            request('["constant","tau"]'), request('["decimal",15,-1]'), request('["matrix",[1],[1,2]]'),
            request('["integral","x","x",0]'), request("NaN"), request("true"),
            request('"x"') + b" ", b"",
        ]
        for data in refused:
            with self.subTest(data[:80]):
                with self.assertRaises(coding.Refused):
                    coding.request(data)
                self.assertEqual(bridge.reply(data), REFUSED)

    def test_a_structure_past_its_bounds_is_refused(self):
        deep = '["abs",' * coding.MAXIMUM_DEPTH + '"x"' + "]" * coding.MAXIMUM_DEPTH
        within = '["abs",' * (coding.MAXIMUM_DEPTH - 1) + '"x"' + "]" * (coding.MAXIMUM_DEPTH - 1)
        long = '["add",' + ",".join(['"x"'] * coding.MAXIMUM_NODES) + "]"
        for text in (deep, long):
            with self.assertRaises(coding.Refused):
                coding.request(request(text))
        coding.request(request(within))
        with self.assertRaises(coding.Refused):
            coding.request(b" " * (coding.MAXIMUM_BYTES + 1))

    def test_a_whole_number_of_any_length_is_held_digit_for_digit(self):
        digits = "9" * 5000 + "1" + "0" * 4000
        self.assertEqual(coding.digits(coding.whole(digits)), digits)
        self.assertEqual(coding.digits(coding.whole("-" + digits)), "-" + digits)
        self.assertEqual(coding.whole(digits) % 10 ** 4001, 10 ** 4000)
        reply = bridge.reply(request(digits))
        self.assertEqual(reply, ('{"version":2,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}'
                                 % digits).encode("utf-8"))

    def test_an_angle_in_degrees_is_its_number_times_pi_over_180(self):
        self.assertEqual(bridge.reply(request('["sin",["degrees",30]]')),
                         b'{"version":2,"forms":[{"expression":["div",1,2],"approximate":false}],"checked":"no"}')
        self.assertEqual(bridge.reply(request('["degrees",90]')),
                         b'{"version":2,"forms":[{"expression":["div",["constant","pi"],2],"approximate":false},'
                         b'{"expression":["decimal",157079632679489661923132169164,29],"approximate":true}],'
                         b'"checked":"no"}')
        self.assertEqual(bridge.reply(request('["degrees","x"]', "differentiate", '"x"')),
                         b'{"version":2,"forms":[{"expression":["div",["constant","pi"],180],"approximate":false},'
                         b'{"expression":["decimal",174532925199432957692369076849,31],"approximate":true}],'
                         b'"checked":"no"}')

    def test_a_decimal_is_read_as_the_exact_number_it_writes(self):
        reply = bridge.reply(request('["add",["decimal",1,1],["decimal",2,1]]'))
        self.assertEqual(reply, b'{"version":2,"forms":[{"expression":["div",3,10],"approximate":false}],'
                                b'"checked":"no"}')


if __name__ == "__main__":
    unittest.main()
