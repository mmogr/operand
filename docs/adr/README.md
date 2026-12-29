# Decisions

Each decision worth revisiting, and the log of each arc, open or closed. The
header of each says whether it is accepted. A number is never reused, and
one listed only as a log has no decision yet. How one is written is in
[CONTRIBUTING.md](../../CONTRIBUTING.md#decisions). `make check-adrs` fails
when a file of this folder is not listed here by its own title.

- [ADR 0001: The app opens no network connection and collects nothing](0001-the-app-opens-no-network-connection.md)
- [ADR 0002: One symbolic engine, behind one interface](0002-one-symbolic-engine-behind-one-interface.md)
- [ADR 0003: The engine is SymPy, on an embedded CPython](0003-the-engine-is-sympy-on-embedded-cpython.md)
- [Log 0003: which symbolic engine](log-0003.md)
- [ADR 0004: A language model reads and words, and never computes](0004-a-language-model-reads-and-never-computes.md)
- [ADR 0005: Layout follows size classes and system containers, never a pose](0005-layout-follows-size-classes-and-system-containers.md)
- [ADR 0006: Curves are sampled natively, in floating point](0006-curves-are-sampled-natively.md)
- [ADR 0007: The app builds with Xcode 27.1 for iOS 27.1, on the `xcode-27` runner](0007-the-app-builds-with-xcode-27-1-for-ios-27-1.md)
- [ADR 0008: An expression is held as it was typed; its structure is read from it](0008-an-expression-is-held-as-it-was-typed.md)
- [ADR 0009: The sign SymPy gives a number from 2 digits is held to the number's decimals](0009-the-sign-sympy-gives-a-number-is-held-to-its-decimals.md)
- [ADR 0010: SymPy asks its facts in one order, so a request has one reply](0010-sympy-asks-its-facts-in-one-order.md)
- [ADR 0011: SymPy makes no power or factorial that takes long to make](0011-sympy-makes-no-power-or-factorial-that-takes-long-to-make.md)
- [ADR 0012: Solve is one method with rows, and how often it refuses is measured](0012-solve-is-one-method-with-rows.md)
- [ADR 0013: A line is built once as the app reads its powers](0013-a-line-is-built-once-as-the-app-reads-its-powers.md)
