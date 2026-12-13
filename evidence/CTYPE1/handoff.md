# CTYPE1 — pl-ctype.c: the functions without a marker (edit-only; branch wip/ctype1 from main 90454472c)

Written 2026-12-13 by the CTYPE1 coder (Sonnet). NOTHING of this was run: no julia, no warm.sh, no tests, no push.

## The measure differs from the brief (read first)

The brief said 43 functions, 17 with a marker on wip/port-q2, 26 with none. On main 90454472c the count is different:
the C names `workflows/lk_progress.py` extracts from pl-ctype.c at 18168e629eab (its own `upstream_names`, 43 names) are
37 marked on main already (src/os/pl-ctype-pred.jl, src/os/pl-ctype.jl, src/pl-sys.jl) and SIX without a marker:
`mkctype`, `initUnicodeAtoms`, `initEncoding`, `initCharTypes`, `iswctype`, `modify_case_latin_1_to_wide`.
So the 26 are a stale count; all six are written. (I did not re-check the 37 marked functions against the C text one by
one: they are CT1b/CT1c, landed and tested; the brief's check-against-the-C applies to what is reused from port-q2, which
is two functions, below.)

## Commits (branch wip/ctype1)

| function | commit | where | notes |
|---|---|---|---|
| `mkctype` | a1746c75f | src/os/pl-ctype.jl (end) | Julia macro `@mkctype`, text from wip/port-q2 e57ca3042, checked vs pl-ctype.c:88-91: expansion `(PL_ctype_flags(chr) & mask) != 0`. DIVERGES: the 13 `f_is_*` stay written out in pl-ctype-pred.jl. |
| `initUnicodeAtoms` | a1746c75f | src/os/pl-ctype.jl (end) | text from port-q2, checked vs pl-ctype.c:1040-1048. DIVERGES: no `unicode_atoms` field in the local data, answers the no-LD default `S_UATOMS_ACCEPT`. |
| `modify_case_latin_1_to_wide` | 0b38277fd | src/os/pl-ctype-pred.jl | takes the code points and the direction, returns the UTF-8 `PL_chars_t` (not canonical). It is the former inline variable-output branch of `modify_case_atom`, now called from it (same behaviour; upstream's Latin-1 and `wchar_t` branches are one here because `PL_get_text` gives UTF-8). |
| `iswctype` (as `pl_iswctype2_va`) | 0b38277fd | src/os/pl-ctype-pred.jl | `#if 0` upstream: written with libc `wctype`/`iswctype` by `ccall`, NOT registered (as upstream). |
| `initEncoding` | 0b38277fd | src/os/pl-ctype-pred.jl, after `init_locale` | `LD->encoding` = one process cell `_ld_encoding` (`Ref(ENC_UNKNOWN)`), no struct change. Apple `putenv` branch kept under `Sys.isapple()`. |
| `initCharTypes` | 0b38277fd | same | calls `initEncoding()`, returns `nothing`. |
| test | a5e63043f (+ the c03 env cases in the next commit) | test/core_text/test_ctype1_swipl.jl | six testsets c01-c06, `# TERM TYPES PER CHUNK: REFERENCE`. |
| evidence | a5e63043f | evidence/CTYPE1/probe_case.pl, probe_case.out | swipl 10.1.20 probe: case maps, error terms, `unicode_atoms` default. |
| mutants | next commit | tools/mutants/CTYPE1.py | 22 rows, `python3 -I tools/mutate_ci.py plan` exits 0, every `old` occurs once (checked by a script). TARGETS: test_ctype1_swipl.jl and test_ctype_text_swipl.jl (the latter runs the case predicates, D-0238). |

Manifest rows (test/static_analysis_manifest.jl): `initUnicodeAtoms` (alloc-free true), `@mkctype` (macro exclusion row),
`pl_iswctype2_va` (per-T block), `initEncoding`, `initCharTypes`, `modify_case_latin_1_to_wide` (no-T block).

## Risks

1. MERGE with wip/port-q2: its e57ca3042 adds the same `@mkctype` and `initUnicodeAtoms` text to the end of
   src/os/pl-ctype.jl (and moves the 13 class tests there). The text is identical here, but the hunks sit in different
   surroundings: expect a trivial conflict (keep one copy of each). Its manifest rows (`initUnicodeAtoms`, `@mkctype`)
   and its test file test_ctype_class_a_swipl.jl overlap with mine (c01, c02); drop mine or its, not both.
2. `initEncoding` reads/writes a process-wide cell; the test saves and restores LC_CTYPE/LC_TIME/LC_COLLATE and the cell.
   c03 uses `withenv("LC_ALL" => ...)` and expects `ENC_ANSI` for `LC_ALL=C`; the `C.UTF-8` leg accepts `ENC_UTF8` or
   `ENC_ISO_LATIN_1` (a host without that locale).
3. `pl_iswctype2_va`: `wctype_t` taken as `Culong`, `wint_t` as `Cuint` (glibc x86_64). Not registered, so no predicate
   reaches it; only the test calls it.
4. `modify_case_atom` was edited (the variable-output branch now calls `modify_case_latin_1_to_wide`): its existing
   tests (test_ctype_text_swipl.jl) must still pass; behaviour is meant to be identical.

## Unverified claims (nothing was compiled)

- That `PL_get_char_ex(ld, A1, false)`, `_ctype_chars`, `unicode_atoms_to_atom`, `LK.IOENC`, `LK.LC_CTYPE` etc. resolve as
  written in the test (read from the source, never run).
- That `_refs(ld, ...)` (consecutive refs from `PL_new_term_refs`, slot `ref + 1`) matches the comp3 idiom for two arguments.
- That a pending exception after `call(ch('a'), _v())` is `instantiation_error` (swipl's `PL_get_chars` with `CVT_EXCEPTION`;
  the kernel's `_ctype_chars` doc says so; not probed because upstream compiles the predicate out).
- The `C.UTF-8` leg of c03 and the `ENC_ANSI` for `LC_ALL=C` (from `enc_from_locale("C")`, read not run).

## Gate steps owed (an agent with julia and a free daemon)

1. `tools/warm.sh fmt`, then `tools/warm.sh check` (includes the Pkg.test-way run, D-0222).
2. test/core_text/test_ctype1_swipl.jl and test/core_text/test_ctype_text_swipl.jl on all three term types
   (`tools/warm.sh file <f>`), then `tools/pkgtest_way.sh test/core_text/test_ctype1_swipl.jl` (one at a time).
3. test/test_type_discipline.jl; test/test_manifest_entries.jl if the check does not cover it.
4. Push `mutants/CTYPE1` at the WIP SHA, branch-gate, the term-scan scan (D-0164), then `gate/ctype1` and
   `mutants/CTYPE1` at the SAME SHA.
5. Re-fit any `old` string of tools/mutants/CTYPE1.py that fmt rewraps.
6. Decide the merge with wip/port-q2 (risk 1) before landing either.

Daemon status: this step ran no julia and used no daemon; lanes.conf untouched.
