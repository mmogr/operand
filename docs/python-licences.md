# What the pinned interpreter carries from other projects

`python.lock` gives each archive the licence of its own project: PSF-2.0 for
CPython. The binary modules of python.org's iOS XCframework of CPython
3.15.3 also carry code from other projects, built into them. This lists each
one, the binaries it is in, its version, and its licence, with where each
was read. It covers that archive only. It is brought up to date by hand in the
change that moves the python pin: the app's build fails while the version of
CPython it names is not `python.lock`'s.

## How it was found

In the `ios-arm64` slice of the installed framework, each binary
(`Python.framework/Python` and every module in
`lib-arm64/python3.15/lib-dynload`) was read three ways: `otool -L` for the
libraries it links, `nm` for the symbols it holds, and `strings -a` for
version strings and build paths. A module that links nothing but the
system's `libSystem` and `Python.framework`, yet holds a library's
functions, has that library built in. The markers in the table below (each
version string, the libraries' symbols, the system libraries linked) were
found the same in the arm64 half of the simulator slice. The versions of
the libraries CPython builds against for iOS are also named in CPython's
own build script,
[`Platforms/Apple/__main__.py` at v3.15.3](https://github.com/python/cpython/blob/v3.15.3/Platforms/Apple/__main__.py),
in its list of dependencies (`OpenSSL-3.5.10-1`, `libFFI-3.4.7-2`,
`XZ-5.6.4-2`, `mpdecimal-4.0.0-2`, `zstd-1.6.0-1`, `BZip2-1.0.8-2`), and
the versions of the code CPython keeps in its own tree in
[`Misc/sbom.spdx.json` at v3.15.3](https://github.com/python/cpython/blob/v3.15.3/Misc/sbom.spdx.json).

## Built in

| Project | In | Version | Version read from | Licence | Licence read from |
| --- | --- | --- | --- | --- | --- |
| OpenSSL | `_hashlib` | 3.5.10 | The string `3.5.10` and the build path `.../openssl-3.5.10/...` in the module; CPython's build script | Apache-2.0 | [`LICENSE.txt` at openssl-3.5.10](https://github.com/openssl/openssl/blob/openssl-3.5.10/LICENSE.txt) |
| libffi | `_ctypes` | 3.4.7 | CPython's build script; the module holds no version string | MIT | [`LICENSE` at v3.4.7](https://github.com/libffi/libffi/blob/v3.4.7/LICENSE) |
| liblzma, of XZ Utils | `_lzma` | 5.6.4 | The string `5.6.4` in the module; CPython's build script | 0BSD | [`COPYING` at v5.6.4](https://github.com/tukaani-project/xz/blob/v5.6.4/COPYING): "liblzma is under the BSD Zero Clause License (0BSD)" |
| libmpdec, of mpdecimal | `_decimal` | 4.0.0 | The string `4.0.0` in the module; CPython's build script | BSD-2-Clause | `COPYRIGHT.txt` in [mpdecimal-4.0.0.tar.gz](https://www.bytereef.org/software/mpdecimal/releases/mpdecimal-4.0.0.tar.gz) |
| Zstandard | `_zstd`, `_remote_debugging` | 1.6.0 | The string `1.6.0` in `_zstd`; CPython's build script | BSD-3-Clause OR GPL-2.0-only | [`README.md` at v1.6.0](https://github.com/facebook/zstd/blob/v1.6.0/README.md): "dual-licensed under BSD OR GPLv2" |
| Expat | `pyexpat` | 2.11.0 | The string `expat_2.11.0` in the module; CPython's SBOM | MIT | [`expat/COPYING` at R_2_11_0](https://github.com/libexpat/libexpat/blob/R_2_11_0/expat/COPYING) |
| HACL* | `_md5`, `_sha1`, `_sha2`, `_sha3`, `_blake2`, `_hmac` | commit `8ba599b2f6c9701b3dc961db895b0856a2210f76` | CPython's SBOM | MIT for its generated C, which is what CPython carries; Apache-2.0 for the rest of its repository | [HACL*'s `README.md` at that commit](https://github.com/hacl-star/hacl-star/blob/8ba599b2f6c9701b3dc961db895b0856a2210f76/README.md): "All the code in this repository is released under an Apache 2.0 license. The generated C code from HACL\* is also released under an MIT license." In CPython's copy, `Modules/_hacl` at v3.15.3, 40 of the 47 C files and headers open with the MIT licence; the other 7 carry no licence, two of them saying they are not part of a standard HACL source tree |
| mimalloc | `Python.framework/Python` | 2.5.2 | `MI_MALLOC_VERSION 20502` in CPython's [`Include/internal/mimalloc/mimalloc.h` at v3.15.3](https://github.com/python/cpython/blob/v3.15.3/Include/internal/mimalloc/mimalloc.h) | MIT | The same file's header, and the mimalloc section of CPython's [`Doc/license.rst` at v3.15.3](https://github.com/python/cpython/blob/v3.15.3/Doc/license.rst) |

## The notices the app carries

The app's `Acknowledgements` folder holds the licences of CPython, SymPy
and mpmath, taken from what `make app-engine` installed; the app's own; this
document; the files of `SymPyEngine/Notices`; and `carried.json`, the list of
them that `scripts/carried.py` writes and the app's Licences screen shows, with
the font's licence, which is beside the font. The names and versions of what is
built into CPython are the table's above. The notices of `SymPyEngine/Notices`
were each fetched once, from the tag of the version in that table, and
`SymPyEngine/Notices/sources.txt` gives each one's source, tag and sha256 as
fetched:

- OpenSSL's `LICENSE.txt`, libffi's `LICENSE`, Zstandard's `LICENSE` (its
  BSD licence, which the app takes of the two), Expat's `expat/COPYING`,
  and mimalloc's `LICENSE` at `v2.5.2`, each at its tag.
- XZ Utils' `COPYING.0BSD` at `v5.6.4`, the licence `COPYING` gives liblzma.
- HACL*'s `dist/LICENSE.txt` at the commit above, the MIT licence of its
  generated C.
- mpdecimal's `COPYRIGHT.txt`: mpdecimal has no repository with tags, so
  this is the file of that name in the release archive above.
- CPython's `Doc/license.rst` at `v3.15.3`, for the code CPython took into
  its own sources (the list under "Not listed here").

The archive's own `LICENSE.txt` carries none of these libraries' notices.
`Doc/license.rst` carries OpenSSL's, libffi's, libmpdec's and mimalloc's,
and Expat's only as a reference to a file in CPython's tree. Its copies of
libffi's and libmpdec's give earlier years than those libraries' own files
at the versions built in, so each library's own file is carried as well.
`scripts/check_engine_bundle.sh` fails the build when a notice of
`SymPyEngine/Notices` differs from its recorded sha256, or the app's copy
differs from it, when a project of the table has no notice there or one from
another version, or when a licence, a package, a font or a framework is carried
and not in the list.

## Linked from the system, not carried

`_bz2` links `/usr/lib/libbz2.1.0.dylib`; `zlib` and `binascii` link
`/usr/lib/libz.1.dylib`; `_sqlite3` links `/usr/lib/libsqlite3.dylib`.
CPython's build script lists BZip2 among its dependencies, but `_bz2` in
this archive links the system's.

## Not listed here

- Code CPython took into its own sources from elsewhere, such as the
  Mersenne Twister in `_random`, SipHash and `dtoa` in the interpreter, and
  the Unicode Character Database. Their notices are in "Licenses and
  Acknowledgements for Incorporated Software" in CPython's `Doc/license.rst`,
  which calls itself "an incomplete, but growing list". The archive's own
  `LICENSE.txt` says the licences "are listed with code falling under that
  license", and holds none of them.
- The pip wheel in `ensurepip`, whose vendored packages each carry a licence
  file inside the wheel. The app leaves `ensurepip` out.

None of these notices is copied into the trial's app.
