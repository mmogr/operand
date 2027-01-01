"""The encoded form as the bridge reads and writes it: what the Swift reader
refuses, the bridge refuses, and a whole number of any length is held digit
for digit."""

import unittest

import sympy

import bridge
from bridge import coding, sentences, write
from bridge.tests import patch

REFUSED = b'{"version":6,"failed":"could-not-do-this"}'


def request(expression, operation="simplify", arguments=""):
    return ('{"version":6,"operation":"%s","expression":%s,"arguments":[%s]}' % (
        operation, expression, arguments)).encode("utf-8")


class CodingTests(unittest.TestCase):
    def test_a_request_in_any_other_spelling_is_refused(self):
        refused = [
            b'{"version":6, "operation":"simplify","expression":"x","arguments":[]}',
            b'{"version":5,"operation":"simplify","expression":"x","arguments":[]}',
            b'{"version":2,"operation":"simplify","expression":"x","arguments":[]}',
            b'{"version":6,"forms":"x","arguments":[]}', b'{"version":2,"forms":"x"}', b'{"version":6, "forms":"x"}',
            b'{"version":true,"operation":"simplify","expression":"x","arguments":[]}',
            b'{"operation":"simplify","version":6,"expression":"x","arguments":[]}',
            b'{"version":6,"operation":"plot","expression":"x","arguments":[]}',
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

    def test_decimals_of_too_many_places_are_refused_in_every_request_before_10_is_raised_to_them(self):
        refused = b'{"version":6,"failed":"too-large"}'
        for text in ('["decimal",1,30000000]', '["decimal",1,%d]' % (coding.MAXIMUM_PLACES + 1),
                     '["add",["decimal",1,%d],["decimal",1,1]]' % coding.MAXIMUM_PLACES):
            for data in (request(text), ('{"version":6,"forms":%s}' % text).encode(),
                         ('{"version":6,"sample":%s,"variable":"x","values":[],"points":[1.0]}' % text).encode(),
                         ('{"version":6,"points":%s,"variable":"x","places":[[0.0,1.0]]}' % text).encode()):
                self.assertEqual(bridge.reply(data), refused, data[:80])
        coding.structure(["decimal", 1, coding.MAXIMUM_PLACES])
        # Nor is a result of more given, which the app could not read.
        with self.assertRaises(sentences.Failed) as failed:
            write.write(sympy.Float("1e-%d" % coding.MAXIMUM_PLACES, 15))
        self.assertEqual(failed.exception.key, "too-large")

    def test_a_whole_number_of_any_length_is_held_digit_for_digit(self):
        digits = "9" * 5000 + "1" + "0" * 4000
        self.assertEqual(coding.digits(coding.whole(digits)), digits)
        self.assertEqual(coding.digits(coding.whole("-" + digits)), "-" + digits)
        self.assertEqual(coding.whole(digits) % 10 ** 4001, 10 ** 4000)
        reply = bridge.reply(request(digits))
        self.assertEqual(reply, ('{"version":6,"cases":[{"checked":"no","forms":[{"expression":%s,"approximate":false}]}]}'
                                 % digits).encode("utf-8"))

    def test_a_request_says_where_its_result_holds_once_an_operation_does(self):
        def given(operation, value, arguments, checks, typed=None):
            checks.only_where = [["ge", write.write(value), 0]]
            return [(value, False)]

        with patch.attribute(bridge.operations, "work", given):
            self.assertEqual(bridge.reply(request('"b"')),
                             b'{"version":6,"cases":[{"where":[["ge","b",0]],"checked":"no",'
                             b'"forms":[{"expression":"b","approximate":false}]}],"others":"not-given"}')

    def test_an_angle_in_degrees_is_its_number_times_pi_over_180(self):
        self.assertEqual(bridge.reply(request('["sin",["degrees",30]]')),
                         b'{"version":6,"cases":[{"checked":"no","forms":[{"expression":["div",1,2],"approximate":false}]}]}')
        self.assertEqual(bridge.reply(request('["degrees",90]')),
                         b'{"version":6,"cases":[{"checked":"no",'
                         b'"forms":[{"expression":["div",["constant","pi"],2],"approximate":false}]}]}')
        self.assertEqual(bridge.reply(request('["degrees","x"]', "differentiate", '"x"')),
                         b'{"version":6,"cases":[{"checked":"no",'
                         b'"forms":[{"expression":["div",["constant","pi"],180],"approximate":false}]}]}')

    def test_a_decimal_is_read_as_the_exact_number_it_writes(self):
        reply = bridge.reply(request('["add",["decimal",1,1],["decimal",2,1]]'))
        self.assertEqual(reply, b'{"version":6,"cases":[{"checked":"no",'
                         b'"forms":[{"expression":["div",3,10],"approximate":false}]}]}')


if __name__ == "__main__":
    unittest.main()
