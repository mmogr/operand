"""Puts SymPy and mpmath back as they were before a request that was stopped
or failed: the one file of the bridge that reads Python's own objects, as
scripts/check_bridge.sh allows it alone to.

Both keep state in their modules for the life of the process: tables filled
when first needed, marks on work in hand, caches. A request stopped partway
can leave any of it half done, and what is half done then looks done. So the
state is recorded while nothing is running, and after a request that did not
run to its end all of it that differs is put back, whatever it is for.

The state is every dictionary, list, set, deque, array, class attribute,
closure variable and object's attribute that can be reached from a module of
either without leaving code of theirs, SymPy's global_parameters (evaluate,
distribute, exp_is_pow) among them. A module first loaded since the record
is dropped, to be loaded afresh. What C code keeps is not seen, nor is state
of the standard library, such as the random module's state and the
recursion limit; the functools caches are, and are emptied.

The same way of recording and restoring, in the engine trial's own copy,
held through 1,000 fresh processes stopped at random with no later answer
spoilt (log 0003). This file was run so by hand once, and has no committed
reading of its own. The interpreter
calls `record` once the bridge is imported and `restore` after a request
that did not run to its end; `bridge.reply` calls `keep` after each request
that did, which records again if it loaded a module, so a later restore does
not drop it.
"""

import functools
import sys
import types
import weakref
from array import array
from collections import OrderedDict, deque
from operator import is_
from threading import local

CACHE = type(functools.lru_cache(len))
ATOMS = (int, float, complex, str, bytes, bool, type(None))
WEAK = (weakref.WeakKeyDictionary, weakref.WeakValueDictionary)
# Numbers given out once each; taking them back would give one out twice.
COUNTERS = ("_count",)
ABSENT = object()


def ours(name):
    return isinstance(name, str) and (name in ("sympy", "mpmath") or name.startswith(("sympy.", "mpmath.")))


# The only code here that reads the table of loaded modules: what it gives
# and takes are SymPy's and mpmath's alone. scripts/check_bridge.sh holds
# both functions to the text they have here.
def loaded():
    return {name: module for name, module in sys.modules.items() if ours(name)}


def drop(names):
    for name in names:
        if ours(name):
            del sys.modules[name]


def read(getter, *arguments):
    try:
        return getter(*arguments)
    except (AttributeError, ValueError):
        return ABSENT


def cell_value(cell):
    return cell.cell_contents


def same(now, then):
    return len(now) == len(then) and all(map(is_, now, then))


class State:
    """A record of the state, made by walking it."""

    def __init__(self):
        found = loaded()
        self.names = set(found)
        self.dicts, self.classes, self.lists, self.arrays, self.sets = [], [], [], [], []
        self.cells, self.slots, self.caches = [], [], []
        self.slots_of = {}
        seen = set()
        self.todo = list(found.values())
        while self.todo:
            item = self.todo.pop()
            if type(item) not in ATOMS and id(item) not in seen:
                seen.add(id(item))
                self.visit(item, type(item))

    def visit(self, item, kind):
        if isinstance(item, types.ModuleType):
            if ours(item.__name__):
                self.add_dict(vars(item))
        elif isinstance(item, type):
            if ours(item.__module__):
                self.add_class(item)
        elif kind is types.FunctionType:
            if ours(item.__module__) or item.__module__ == "functools":
                self.add_function(item)
        elif kind is CACHE:
            self.caches.append(item)
            self.todo.append(item.__wrapped__)
        elif kind in (staticmethod, classmethod):
            self.todo.append(item.__func__)
        elif kind is property:
            self.todo += (item.fget, item.fset, item.fdel)
        elif kind is types.MethodType:
            self.todo += (item.__self__, item.__func__)
        elif isinstance(item, functools.partial):
            self.todo += (item.func, item.args, item.keywords)
        else:
            self.add_contents(item)
            if ours(kind.__module__) or kind in WEAK:
                self.add_attributes(item, kind)

    def add_contents(self, item):
        if isinstance(item, dict):
            self.add_dict(item)
        elif isinstance(item, (list, deque)):
            self.lists.append((item, tuple(item)))
            self.todo += item
        elif isinstance(item, array):
            self.arrays.append((item, item[:]))
        elif isinstance(item, set):
            self.sets.append((item, frozenset(item)))
            self.todo += item
        elif isinstance(item, (tuple, frozenset)):
            self.todo += item

    def add_dict(self, item):
        keys, values = tuple(dict.keys(item)), tuple(dict.values(item))
        self.dicts.append((item, keys, values))
        self.todo += keys
        self.todo += values

    def add_class(self, item):
        # Python keeps its own notes on a class under names like __doc__.
        attributes = {name: value for name, value in vars(item).items()
                      if name not in COUNTERS and not name.startswith("__")}
        self.classes.append((item, attributes))
        self.todo += vars(item).values()
        self.todo += item.__mro__
        self.todo.append(type(item))

    def add_function(self, item):
        for cell in item.__closure__ or ():
            value = read(cell_value, cell)
            self.cells.append((cell, value))
            self.todo.append(value)
        self.todo += item.__defaults__ or ()
        self.todo.append(item.__kwdefaults__)
        self.add_dict(item.__dict__)

    def add_attributes(self, item, kind):
        if kind not in self.slots_of:
            self.slots_of[kind] = [member for base in kind.__mro__ for member in vars(base).values()
                                   if type(member) is types.MemberDescriptorType]
            self.todo.append(kind)
        for member in self.slots_of[kind]:
            value = read(member.__get__, item)
            self.slots.append((item, member, value))
            self.todo.append(value)
        if isinstance(item, local):
            # A thread's own attributes, such as SymPy's global_parameters,
            # which only the object's own lookup gives.
            self.add_dict(vars(item))
            return
        attributes = read(object.__getattribute__, item, "__dict__")
        if attributes is not ABSENT:
            self.add_dict(attributes)

    def restore(self):
        for cache in self.caches:
            cache.cache_clear()
        for item, keys, values in self.dicts:
            if not (same(dict.values(item), values) and same(dict.keys(item), keys)):
                kind = OrderedDict if isinstance(item, OrderedDict) else dict
                kind.clear(item)
                kind.update(item, zip(keys, values))
        for item, then in self.classes:
            now = {name: value for name, value in vars(item).items()
                   if name not in COUNTERS and not name.startswith("__")}
            if not (same(now.values(), then.values()) and now.keys() == then.keys()):
                for name in now.keys() - then.keys():
                    type.__delattr__(item, name)
                for name, value in then.items():
                    if now.get(name, ABSENT) is not value:
                        type.__setattr__(item, name, value)
        for item, then in self.lists:
            if not same(item, then):
                item.clear()
                item.extend(then)
        for item, then in self.arrays:
            if item != then:
                item[:] = then
        for item, then in self.sets:
            if item != then:
                item.clear()
                item.update(then)
        for cell, then in self.cells:
            if read(cell_value, cell) is not then:
                if then is ABSENT:
                    del cell.cell_contents
                else:
                    cell.cell_contents = then
        for item, member, then in self.slots:
            if read(member.__get__, item) is not then:
                if then is ABSENT:
                    member.__delete__(item)
                else:
                    member.__set__(item, then)
        drop(loaded().keys() - self.names)


STATE = None


def record():
    """Records the state, while nothing is running."""
    global STATE
    STATE = State()


def restore():
    """Puts back the state recorded, after a request that did not run to its
    end. Does nothing if none was recorded."""
    if STATE is not None:
        STATE.restore()


def keep():
    """After a request that ran to its end: records again if it loaded a
    module of SymPy or mpmath, so a later restore does not drop it."""
    if STATE is not None and set(loaded()) != STATE.names:
        record()
