# STREAM2-F handoff (edit-only, nothing run, no daemon touched)

Worktree ~/code/lk-lane-stream2, branch wip/stream2. Code commit: 0981b8d78 `ADDED: STREAM2-F — Sprintf family of pl-stream.c (nothing run)`
(src/os/pl-stream.jl + 22 rows in test/static_analysis_manifest.jl). The pin text was read with `git show 18168e629eab:src/os/pl-stream.c` (lines 2415-2985).

## Ported (end of src/os/pl-stream.jl, section "STREAM2-F")
Svfprintf (Vector{UInt8} and String format), Sfprintf, SfprintfX, Sprintf, Svprintf, Svsprintf, Ssprintf, Svsnprintf, Ssnprintf, SsnprintfX,
Svdprintf, Sdprintf, SdprintfX; constants TMPBUFSIZE, INT_INT..INT_PTRDIFF_T; ORIGINAL helpers `SvaArg` (the typed argument union:
Nothing, Int64, UInt64, Float64, String, Vector{UInt8}, Vector{Int32}), `_SVF_A_LEFT/_SVF_A_RIGHT` (A_RIGHT is taken by pl-comp.jl),
`_sva_next/_sva_int/_sva_double/_sva_cstr`, `_svf_text_chars` (text_next_char over a vector, ORIGINAL), `_svf_int`, `_svf_float`
(over pl-fmt.jl's `_fmt_c_printf_float`). `Soutput`/`Serror` are the arguments `soutput`/`serror`. Header comment of the file updated (the old
"Sfprintf and the other formatted output" is no longer listed as not ported).
Named refusals (NotPortedError): `%As` (writeAtomText is pl-write.c) and `%#g`. To do later: Sdprintf_ex (O_DEBUG only), Svfscanf (`#if 0`).
Already ported on the five refs: none (grep of Svfprintf/Sfprintf/Sprintf/Ssprintf/Ssnprintf/Svsprintf/Svsnprintf/Sdprintf/Svdprintf/Svprintf on
wip/ar1-pin, wip/ar1-pin2, wip/b1-preds, wip/compext-int, wip/d387: only the header comment line 28 matched); so nothing was skipped.
Design notes: SLOCK/SUNLOCK are empty macros upstream (no mutex), so no locking calls; Svdprintf keeps `Sunlock` (the NBUF flush step) and drops `Slock`.
A format byte >= 0x80 is a negative C `char` and fails with -1 (as upstream on x86-64). `Any` is avoided (test_type_discipline): the argument vector is `Vector{SvaArg}`.
Svsprintf uses `Sopen_buffer(buf, length(buf))`: an overflow is -1 (upstream: no limit). `@assert false` stands for upstream's `assert(0)` in the right-aligned
`%Ls`/NULL-`%s` width (GUESS in the tests: a release build pads).

## Tests: test/files/test_stream2f_functions.jl EXISTS BUT IS UNCOMMITTED, with THREE KNOWN FIXES to apply first (the cap hook stopped my edit)
1. Delete the line `@test _s2f("%d", 1.5e0 > 1 ? 7 : 0) == (1, "7")` (nonsense, in the %f testset).
2. Replace `@test LK.Svprintf(s, "q") == 1 skip = false` by `@test LK.Svprintf(s, "q", LK.SvaArg[]) == 1`.
3. `@test _s2f("%3d|%-3d|", 1, 2) == (9, "  1|2  |")` must be `(8, ...)`.
Then commit it as `TEST: STREAM2-F tests and mutant rows (nothing run)` together with the mutant rows.
Unchecked in the test file: `Base.Ryu.writefixed(3.0, 0)` having no `.` (the `%#.0f` row), `Sflush` of a Julia IOBuffer stream writing straight into the IOBuffer
(the Sdprintf rows), `Sunlock` flushing the NBUF Julia stream (marked GUESS), glibc `nan` vs `-nan`.

## STILL TO DO
- Apply the three fixes, `git add` and `git commit` the test (separate calls).
- tools/mutants/STREAM2.py: `STR2F-*` rows, `TARGETS_F = ["test/files/test_stream2f_functions.jl"]`, add to `TARGETS`. Candidate rows (each `old` must occur ONCE
  in src/os/pl-stream.jl; count with `python3 -I`): flag chars (`-` to A_RIGHT, `0` pad), the `*` width, `.` precision default, INT_INT `% Int32` truncation, `%u`
  UInt32 width, `#o` zero prefix, `#x` prefix, `%X` uppercase, `%p` prefix `0x`, `%c` utf8, `%s` NULL text, `%s` width bytes vs chars (ANSI/UTF-8/WCHAR), `%Ws` NUL stop,
  tmpbuf removal (`S__removebuf` at the end), the backslash escape, `%%`, `printed` counting before the put, Svsprintf's NUL write, Svsnprintf's Sclose_buffer, Svdprintf's
  Sflush-to-(-1) and Sunlock, SIO_NBUF test of `s.buffer == 0`. Targets: TARGETS_F; the Svsprintf/Svsnprintf/tmpbuf rows have no other caller in src (only this file).
  `python3 -I tools/mutate_ci.py plan tools/mutants/STREAM2.py` must exit 0; ids unique. The two existing rows STR2-13 and STR2-52 refit is NOT affected (I appended at the file end).
- Owed gate steps (not run): fmt (the long lines in the new section may rewrap: re-fit rows), `tools/warm.sh check` with the Pkg.test-way run, the new file on all three term
  types + `tools/pkgtest_way.sh test/files/test_stream2f_functions.jl`, test/test_type_discipline.jl (the section has no `Any`; the `Union` in `SvaArg` is a const, not a field), test_gate_split.jl,
  test_static_analysis (22 manifest rows: the variadic methods are entered with one concrete signature each).
- pkgtest/unit cost TSVs: not touched ("never hand-edited"), the sibling STREAM2 files have no rows.

Lane status: no daemon touched or claimed by this step.

## STREAM2-G (edit-only, nothing run): mutant rows and a read of the test file
- tools/mutants/STREAM2.py: 111 rows `STR2F-1 .. STR2F-111` appended (total 226 <= 256, so no STREAM2F.py), `TARGETS_F = [test/files/test_stream2f_functions.jl]`
  added to `TARGETS`. Checked with `python3 -I`: every `old` occurs exactly once in src/os/pl-stream.jl, ids unique, old != new; `python3 -I tools/mutate_ci.py plan
  tools/mutants/STREAM2.py` exits 0 (count=226, 18 baseline targets). The rows were generated by a script (json-escaped strings); `tools/warm.sh fmt` rewrapping the section
  means RE-FIT of any `old` (the header comment says so).
- Hang check: no row removes `w += 1` / `w -= 1` or an `i +=` advance; the `<=`/`>=` loop rows still terminate.
- TEST FILE FIXES (the test file read once against the source): (1) `_s2f("%c", 0xe9)` and `"%3c"` passed a `UInt8`, which is not in `SvaArg`: now `Int64(0xe9)` (a MethodError
  otherwise). (2) New rows to kill rows that had no test: `%+5d`, `%10d`, `%.10f`, `%td` of 2^32+5, `%p` of 2^40, `%-3c|` of 0xe9, `%#f` 3.5, `%#.0e` 3.0, `%#f` Inf, `%A`, `%Ax`, `Ssprintf(buf, "")`
  and a new testset "Svfprintf into a full buffer" (8 formats into a 4-byte `Ssnprintf` buffer: each failing put is -1). Names, arities and fields used by the file (Sopen_buffer(buf,size),
  Sopen_julia_io(io,"w",false), Sferror, Sunlock, Sflush, S__removebuf, SIO_NL_DOS, s.mem/s.bufp, LK.NotPortedError, `_fmt_c_printf_float(f, how::Int, arg::Int)`) match the source. Nothing was run.
- STILL UNCHECKED (values I could not verify by reading): `%#.0e` 3.0 gives "3e+00" from `_fmt_c_printf_float(3.0, 'e', 0)` (so "3.e+00"); `%f` of Inf is "inf"; `Sputcode` of a negative
  code sets the error flag (the `Sferror(s) != 0` row); whether a fresh `Sopen_julia_io` stream has `s.buffer == 0` (the NBUF rows and STR2F rows "a buffered stream gets a temporary buffer" and
  "an unbuffered stream gets no temporary buffer removal" depend on it; if the buffer is allocated at open, the first is EQUIVALENT in the tests); the Sunlock row (marked GUESS in the file).
- EQUIVALENT / not written as rows: (a) the `fm[i] == UInt8('0') && (pad = Int('0'))` line of the width branch: the flag loop has eaten every leading `0`, so it never fires (dead code, as upstream's
  `if (*fm == '0') pad = '0'` is also shadowed there); (b) `fw < arg1` -> `fw <= arg1` (w = 0, the loop does nothing); (c) `TMPBUFSIZE = 256` to another size (the bytes are flushed either way, output
  identical); (d) INT_LONG/INT_LONG_LONG/INT_SIZE_T/INT_PTRDIFF_T swapped among themselves (`_svf_int` only tells INT_INT from the rest); (e) dropping `% Int32` on the `*` width/precision and `% Int32` on %c
  (only values >= 2^31 differ, and a width that large would allocate/hang: no test and no row); (f) `s.buffer == 0 &&` removed from the tmpbuf test (a stream with NBUF has no buffer).
- Lane status: no daemon touched or claimed by this step.
