# ADR 0001: The app opens no network connection and collects nothing

- **Status:** Accepted.
- **Date:** 2026-12-19
- **Depends on:** nothing
- **Supersedes:** nothing
- **Superseded by:** nothing

## Context

The app is free and its source is public. It has no account, no
subscription, no analytics and no advertising, so nothing it does needs a
server. Every feature in [the spec](../spec.md), the language features
included, is specified to run on the device.

A calculator is also used for things people do not expect to leave their
phone: coursework, a budget, a photograph of a page of working.

## Decision

**The app opens no network connection, and stores nothing outside its own
container on the device.**

- No Swift file under `Sources` or `App` imports `Network`, `CFNetwork`,
  `WebKit` or `FoundationNetworking`, or names `URLSession`,
  `NSURLSession`, `NSURLConnection`, `NWConnection`, `NWListener`,
  `NWBrowser`, `WKWebView` or `AsyncImage`, or calls a socket function
  (`socket`, `connect`, `bind`, `listen`, `accept`, `getaddrinfo`,
  `gethostbyname`, `sendto`, `recvfrom`) free, or as a member of a
  capitalised name or of `os`, a module or a type. The folders the package
  and the app compile hold only Swift.
- The embedded interpreter is built without its networking modules where
  the build allows, and the bridge imports none of them: `bridge/` holds
  only Python, and no file in it imports `socket`, `_socket`, `ssl`,
  `_ssl`, `http`, `urllib`, `ftplib`, `smtplib`, `poplib`, `imaplib`,
  `nntplib`, `telnetlib`, `xmlrpc`, `socketserver`, `webbrowser`,
  `asyncio`, `logging.handlers`, `multiprocessing.connection`, `requests`,
  `urllib3`, `httpx` or `aiohttp`; nor does it import or run code by a name
  it computes, through `__import__`, `__builtins__`, `exec`, `eval`,
  `compile`, `importlib`, `imp`, `runpy`, `pkgutil`, `zipimport`, `ctypes`,
  `builtins`, `code`, `timeit` or `pydoc`.
- The App Store privacy label is "Data Not Collected", and the privacy
  manifest declares no collected data and no tracking.

## What holds it, and what does not yet

At acceptance, `scripts/check_no_network.sh`, in `make enforce`, fails the
build on each import, name and call in the first two bullets, and on a file
under `bridge/` that is not Python; `scripts/check_boundaries.sh` fails it
on a file that is not Swift in a folder the package or the app compiles.
Both read the files git lists. The network check does not read the tests or
the engine trial in `Trial/`, which are not shipped. It parses Python as
Python 3.9, and a file that does not parse fails. The app embeds no
interpreter and `bridge/` does not exist, so no Python is read yet.

The check finds names, so it does not see a connection opened another way:

- a Foundation call that opens one under a name not listed, such as
  `Data(contentsOf:)` or `String(contentsOf:)` given a remote URL,
  `URL.lines` or `Stream.getStreamsToHost`;
- a class or a function reached by a string, as `NSClassFromString`,
  `dlsym` and Python's `getattr` do;
- a socket function named without a call, called as a member of an
  instance, or reached through a typealias.

Nothing yet holds how the app's interpreter is built, the privacy manifest
and label (the app has neither), or that the app stores nothing outside its
own container.

## Evidence and its scope

This is a decision about what the app is, not a finding. The evidence is
only that nothing in the spec needs a connection: each feature there names
how it works on the device.

## Kill criterion

The decision is revisited when a feature listed in the spec cannot be built
without failing `scripts/check_no_network.sh`. The reading is that script's
exit status on the change that builds the feature. An exemption is a new
ADR that names the one host, what is sent to it, and why nothing on the
device can do the job.

## Amendment, 2026-12-21

The folders the package compiles hold one kind of file besides Swift: data a
target copies into its bundle unchanged. The first is the editor's maths
font, `Sources/Editor/Resources/STIXTwoMath-Regular.otf`, with its licence,
`OFL.txt` beside it. A font is read by Core Text and runs no code of its own.
`scripts/check_boundaries.sh` allows each such file by its path, in its
`RESOURCES`, and fails on any other file that is not Swift. The editor loads
the font from its bundle's file URL with
`CTFontManagerCreateFontDescriptorsFromURL`, not with a call that also takes
a remote URL.

## Amendment, 2026-12-26

The app has a privacy manifest, and so has each library in it that uses an API
Apple asks a reason for. `scripts/check_privacy.sh`, in `make enforce`, fails on one
that says data is collected or that anything is tracked, and
`scripts/check_engine_bundle.sh` holds the built app's to what its code imports.
[release.md](../release.md) has the answers for the App Store's label, which is not
filled in anywhere yet. Nothing yet holds that the app stores nothing outside its
own container.
