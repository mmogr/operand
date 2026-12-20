"""The results SymPy and mpmath remember from one request to the next, emptied
before a warm run so that it is worked out afresh.
"""

import sys

from sympy.core.cache import clear_cache


def clear_caches():
    """Empties what SymPy and mpmath keep of the results they have worked out:
    every cache SymPy registers, every functools cache at the top level of a
    module of either, and mpmath's top-level dictionaries and remembered
    digits of pi and the like. What they build once for any request, such as
    the modules and tables an operation loads when it first runs, is kept."""
    clear_cache()
    for name, module in list(sys.modules.items()):
        if name.split(".")[0] not in ("sympy", "mpmath"):
            continue
        for key, value in list(vars(module).items()):
            if type(value).__name__ == "_lru_cache_wrapper":
                value.cache_clear()
            elif name.startswith("mpmath.") and key.endswith("_cache") and isinstance(value, dict):
                value.clear()
            for cell in getattr(value, "__closure__", None) or () if name.startswith("mpmath.") else ():
                if hasattr(cell.cell_contents, "memo_prec"):
                    cell.cell_contents.memo_prec = -1
