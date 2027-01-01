"""Each way a request can have no result, and the key it leaves by: an
exception's text and its traceback never leave the bridge, and a cancel,
which arrives as KeyboardInterrupt, is never caught."""

import unittest

from bridge import check, coding, operations, surds
from bridge.tests import patch, replies
from bridge.tests.test_coding import request


def failed(key):
    return coding.failure(key)


class FailureTests(unittest.TestCase):
    def test_an_exception_from_sympy_becomes_its_key_and_nothing_of_its_text(self):
        cases = [
            (ZeroDivisionError("division by zero"), "simplify", "not-defined"),
            (NotImplementedError("no algorithms implemented"), "integrate", "no-antiderivative"),
            (NotImplementedError("no algorithms implemented"), "solve", "cannot-solve"),
            (RecursionError("maximum recursion depth exceeded"), "simplify", "too-large"),
            (ValueError("Traceback (most recent call last): ValueError: math domain error"), "simplify",
             "could-not-do-this"),
            (AttributeError("'Mul' object has no attribute 'is_Integer'"), "expand", "could-not-do-this"),
        ]
        for error, operation, key in cases:
            with self.subTest(operation=operation, error=type(error).__name__):
                def raises(*_):
                    raise error
                with patch.entry(operations.OPERATIONS, operation, raises):
                    arguments = '"x"' if operations.ARGUMENTS[operation] else ""
                    reply = replies.reply(request('"x"', operation, arguments))
                self.assertEqual(reply, failed(key))

    def test_a_cancel_is_not_caught(self):
        def interrupted(*_):
            raise KeyboardInterrupt
        with patch.entry(operations.OPERATIONS, "simplify", interrupted):
            with self.assertRaises(KeyboardInterrupt):
                replies.reply(request('"x"'))

    def test_solve_gives_every_root_over_the_complex_numbers_in_order_or_says_why_it_cannot(self):
        def solve(equation):
            return replies.reply(request(equation, "solve", '"x"'))

        def roots(*structures):
            listed = ",".join('["eq","x",%s]' % root for root in structures)
            expression = '["list",%s]' % listed if len(structures) > 1 else listed
            return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"symbolically"}'
                    % expression).encode("utf-8")
        self.assertEqual(solve('["eq",["pow","x",2],4]'), roots("-2", "2"))
        self.assertEqual(solve('["eq",["add",["pow","x",2],1],0]'),
                         roots('["mul",-1,["constant","i"]]', '["constant","i"]'))
        self.assertEqual(solve('["eq",["pow","x",3],1]'), roots(
            "1", '["add",["div",-1,2],["div",["mul",-1,["sqrt",3],["constant","i"]],2]]',
            '["add",["div",-1,2],["div",["mul",["sqrt",3],["constant","i"]],2]]'))
        self.assertEqual(solve('["eq",["pow","x",3],-8]'), roots(
            "-2", '["add",1,["mul",-1,["sqrt",3],["constant","i"]]]', '["add",1,["mul",["sqrt",3],["constant","i"]]]'))
        # With a parameter, a root's parts are not numbers.
        self.assertEqual(solve('["eq",["pow","x",2],"a"]'), roots('["sqrt","a"]', '["mul",-1,["sqrt","a"]]'))
        self.assertEqual(solve('["eq",["pow","x",2],["pow","a",2]]'), roots('"a"', '["mul",-1,"a"]'))
        self.assertEqual(solve('["eq",["mul","a","x"],"b"]'), roots('["div","b","a"]')[:-1] + b',"only-where":[["ne","a",0]]}')
        self.assertEqual(solve('["eq",["abs","x"],-1]'), failed("no-solution"))
        self.assertEqual(solve('["eq","x",["add","x",1]]'), failed("no-solution"))
        self.assertEqual(solve('["eq","x","x"]'), failed("every-number"))
        self.assertEqual(solve('["eq",["add","x",["mul",-1,"x"]],0]'), failed("every-number"))
        self.assertEqual(solve('["eq",["sin","x"],["div","x",2]]'), failed("cannot-solve"))
        # An angle in degrees is its number times pi/180, as in any request.
        self.assertEqual(solve('["eq",["mul",2,"x"],["degrees",90]]'), roots('["div",["constant","pi"],4]'))
        self.assertIn(b'["eq","x",["add",["div",["constant","pi"],6],["mul",2,["constant","whole-number"],'
                      b'["constant","pi"]]]]', solve('["eq",["sin","x"],["sin",["degrees",30]]]'))
        self.assertEqual(replies.reply(request('["add","x",1]', "solve", '"x"')), failed("arguments-do-not-fit"))
        for arguments in ("", '"x","y"', "2"):
            with self.subTest(arguments=arguments):
                self.assertEqual(replies.reply(request('["eq","x",2]', "solve", arguments)),
                                 failed("arguments-do-not-fit"))

    def test_solve_keeps_the_domain_of_the_equation_as_typed(self):
        def solve(equation):
            return replies.reply(request(equation, "solve", '"x"'))

        def root(structure):
            return ('{"version":6,"forms":[{"expression":["eq","x",%s],"approximate":false}],'
                    '"checked":"symbolically"}' % structure).encode("utf-8")
        self.assertEqual(solve('["eq",["div",["pow","x",2],"x"],0]'), failed("no-solution"))
        self.assertEqual(solve('["eq",["div",["add",["pow","x",2],-1],["add","x",-1]],2]'), failed("no-solution"))
        self.assertEqual(solve('["eq",["div",["pow","x",2],"x"],3]'), root("3"))
        # Every number solves x − x = 0, and sin x = sin x, which have a
        # value everywhere; tan x = tan x and Γ(x) = Γ(x) have none at some.
        self.assertEqual(solve('["eq",["add","x",["mul",-1,"x"]],0]'), failed("every-number"))
        self.assertEqual(solve('["eq",["sin","x"],["sin","x"]]'), failed("every-number"))
        for function in ("tan", "cot", "sec", "csc", "gamma", "f"):
            with self.subTest(function):
                self.assertEqual(solve('["eq",["%s","x"],["%s","x"]]' % (function, function)), failed("cannot-solve"))

    def test_an_odd_root_of_a_name_is_its_real_root_in_solve(self):
        def solve(equation):
            return replies.reply(request(equation, "solve", '"x"'))

        def root(structure):
            return ('{"version":6,"forms":[{"expression":["eq","x",%s],"approximate":false}],'
                    '"checked":"symbolically"}' % structure).encode("utf-8")
        self.assertEqual(solve('["eq",["root","x",3],-2]'), root("-8"))
        self.assertEqual(solve('["eq",["root","x",3],2]'), root("8"))
        self.assertEqual(solve('["eq",["pow","x",["div",1,3]],-1]'), root("-1"))
        # An odd root of a negative number, as typed, is real too.
        self.assertEqual(solve('["eq","x",["root",-8,3]]'), root("-2"))
        self.assertEqual(solve('["eq",["mul",2,"x"],["pow",-8,["div",1,3]]]'), root("-1"))

    def test_an_odd_root_of_a_negative_real_number_is_real_and_an_even_one_is_not(self):
        def value(expression):
            return replies.reply(request(expression))

        def exact(structure):
            return ('{"version":6,"forms":[{"expression":%s,"approximate":false}],"checked":"no"}'
                    % structure).encode("utf-8")
        self.assertEqual(value('["root",-8,3]'), exact("-2"))
        self.assertEqual(value('["pow",-8,["div",1,3]]'), exact("-2"))
        self.assertEqual(value('["pow",-8,["div",2,3]]'), exact("4"))
        self.assertEqual(value('["root",-32,5]'), exact("-2"))
        self.assertEqual(value('["sqrt",-4]'), exact('["mul",2,["constant","i"]]'))
        self.assertEqual(value('["root",-16,4]'), value('["pow",-16,["div",1,4]]'))

    def test_an_integral_handed_back_undone_or_a_failed_check_is_not_given(self):
        self.assertEqual(replies.reply(request('["pow","x","x"]', "integrate", '"x"')), failed("no-antiderivative"))
        with patch.attribute(check.Checks, "zero", lambda *_: False), patch.attribute(surds, "is_root", lambda *_: False), \
                patch.routes_alone():
            self.assertEqual(replies.reply(request('["pow","x",2]', "integrate", '"x"')), failed("check-failed"))
            self.assertEqual(replies.reply(request('["eq","x",2]', "solve", '"x"')), failed("check-failed"))

    def test_approximate_says_when_there_is_no_finite_value(self):
        self.assertEqual(replies.reply(request('["div",1,0]', "approximate", "10")), failed("not-defined"))
        self.assertEqual(replies.reply(request('["constant","infinity"]', "approximate", "10")), failed("not-finite"))
        self.assertEqual(replies.reply(request('"x"', "approximate", "10")), failed("could-not-do-this"))

    def test_a_result_past_the_bounds_says_too_large(self):
        terms = '["add","a","b","c","d","e"]'
        self.assertEqual(replies.reply(request('["pow",%s,14]' % terms, "expand")), failed("too-large"))

    def test_an_inequality_a_chain_and_a_system_are_refused_by_every_operation_and_as_a_curve(self):
        # The app asks none of these: its lines say so before the engine is. But for a system that solve is asked, which
        # is what it is for (test_systems.py).
        given = {"solve": '"x"', "partial-fractions": '"x"', "differentiate": '"x"', "integrate": '"x"',
                 "series": '"x",4', "substitute": '"x",2', "approximate": "10"}
        held = ['["%s","x",1]' % head for head in ("lt", "gt", "le", "ge")]
        held += ['["le",["lt",0,"x"],1]', '["system",["eq","x",1],["eq","y",2]]']
        for relation in held:
            for operation in coding.OPERATIONS:
                with self.subTest(operation, relation=relation):
                    if (operation, relation) == ("solve", held[-1]):
                        self.assertIn(b'"cases":', replies.reply(request(relation, operation, given[operation])))
                        continue
                    self.assertEqual(replies.reply(request(relation, operation, given.get(operation, ""))),
                                     failed("could-not-do-this"))
                    self.assertEqual(
                        replies.reply(request('["add",%s,"x"]' % relation, operation, given.get(operation, ""))),
                        failed("could-not-do-this"))
            points = '{"version":6,"points":%s,"variable":"x","places":[[-1.5,2.5]]}' % relation
            self.assertEqual(replies.reply(points.encode("utf-8")), failed("cannot-be-marked"))
            heights = '{"version":6,"sample":%s,"variable":"x","values":[],"points":[0.5]}' % relation
            self.assertEqual(replies.reply(heights.encode("utf-8")), failed("cannot-be-sampled"))

    def test_the_wrong_count_of_arguments_is_refused(self):
        self.assertEqual(replies.reply(request('"x"', "simplify", '"x"')), failed("arguments-do-not-fit"))
        self.assertEqual(replies.reply(request('"x"', "differentiate")), failed("arguments-do-not-fit"))
        self.assertEqual(replies.reply(request('"x"', "differentiate", "2")), failed("arguments-do-not-fit"))

    def test_a_value_that_is_not_rational_is_sent_at_thirty_digits_and_a_rational_one_exact(self):
        def forms(expression, operation="simplify", arguments=""):
            return replies.reply(request(expression, operation, arguments))
        # Its decimal is another form, which comes when asked for.
        self.assertEqual(forms('["sqrt",8]'),
                         b'{"version":6,"forms":[{"expression":["mul",2,["sqrt",2]],"approximate":false}],'
                         b'"checked":"no"}')
        # The values DecimalFormTests rounds to ten digits.
        for expression, digits, scale in [
            ('["sqrt",5]', "223606797749978969640917366873", 29),
            ('["sqrt",45]', "670820393249936908922752100619", 29),
            ('["div",["sqrt",33],7]', "820651806648289808550087352603", 30),
            ('["ln",85]', "444265125649031645485029395110", 29),
            ('["ln",91]', "451085950651685004115884018501", 29),
        ]:
            with self.subTest(expression):
                self.assertEqual(forms(expression, "approximate", "10"),
                                 ('{"version":6,"forms":[{"expression":["decimal",%s,%d],"approximate":true}],'
                                  '"checked":"no"}' % (digits, scale)).encode("utf-8"))
        for expression in ("731030485650", '["div",1,3]', '["decimal",15,1]', '["sin",["div",["constant","pi"],6]]'):
            with self.subTest(expression):
                reply = forms(expression, "approximate", "10")
                self.assertIn(b'"approximate":false}],', reply)
                self.assertNotIn(b'"decimal"', reply.replace(b'["decimal",15,1]', b""))
        self.assertEqual(forms("731030485650", "approximate", "10"),
                         b'{"version":6,"forms":[{"expression":731030485650,"approximate":false}],"checked":"no"}')
        self.assertEqual(forms('["div",1,3]'),
                         b'{"version":6,"forms":[{"expression":["div",1,3],"approximate":false}],"checked":"no"}')


if __name__ == "__main__":
    unittest.main()
