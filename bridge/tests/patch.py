"""Replaces an attribute or an entry for the length of a `with` block.
unittest.mock imports asyncio, and with it socket, which the interpreter the
app embeds leaves out, so the tests patch with this instead."""

import contextlib

_MISSING = object()


@contextlib.contextmanager
def attribute(owner, name, value):
    old = getattr(owner, name)
    setattr(owner, name, value)
    try:
        yield
    finally:
        setattr(owner, name, old)


@contextlib.contextmanager
def entry(table, key, value):
    old = table.get(key, _MISSING)
    table[key] = value
    try:
        yield
    finally:
        if old is _MISSING:
            del table[key]
        else:
            table[key] = old


@contextlib.contextmanager
def routes_alone():
    """Solve with its own method left out (bridge/stands.py), for a test of what a route of solve refuses or
    says of the names: the method would give its solutions in the refusal's place, and what they ask in the
    place of the remark. A list of SymPy's then stands, as nothing says whether it lacks some."""
    from bridge import operations, stands
    with attribute(stands, "solutions", lambda *_: None), attribute(stands, "asked_of", lambda *_: None), \
            attribute(stands, "has_more_at_a_point", lambda *_: False), \
            attribute(operations, "_in_place_of", lambda *_: None):
        yield
