# PORT-E1 handoff (written at the context cap, 2026-12-02)

Worktree ~/code/lk-porte1, branch wip/port-e1, base 8a0efc81. Nothing pushed, no Julia run.

## Committed
- af77c1f8 ADDED: PORT-E1 (1,2): `$notrace/1`, trace/0, notrace/0, tracing/0 (code + manifest rows)
  - src/pl-pro.jl `pl_notrace1_va` (pl-pro.c:392-410), registered in PL_predicates_from_pro after `$restore_trace`
  - src/pl-trace.jl `pl_trace`, `pl_notrace`, `pl_tracing` (pl-ext.c:140-142), registered in src/pl-ext.jl `foreigns` after `$fail`
  - test/static_analysis_manifest.jl rows for the four
- d0b6249d tests: test/core_lang/test_notrace1_swipl.{pl,out,jl} (47 rows, .out printed by swipl 10.1.20 through the bisim driver;
  not run in the kernel; no pkgtest_costs row needed: "a file missing counts as the median")

## Item 3 stream_pair/3: designed, NOT edited yet (no uncommitted change in the tree)
Findings. The kernel already has `stream_ref(read, write)` (table numbers), `_stream_ref_of`, `_stream_of`, `_stream_blob_term`,
`unify_stream_ref`, `PL_unify_stream_or_alias`, `set_stream` with a pair branch, `symbol_stream_pair_not_allowed`
(src/os/pl-file.jl:3341), the flag PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR. What it lacks, all in src/os/pl-file.jl:
1. `const SH_NOPAIR = Int(0x20)` (pl-file.c:104; SH_TRYLOCK 0x40 is also left out).
2. `get_stream_handle` (line ~325): the pair branch throws NotPortedError. Port pl-file.c:830-880: pair + SH_OUTPUT -> write;
   + SH_INPUT -> read; + SH_NOPAIR -> flag set: `symbol_stream_pair_not_allowed(ld, a)` and return nothing, else
   `printMessage(ld, :warning, _message_term(ld, :ambiguous_stream_pair, _err_atom(ld, a)))` (false -> return nothing) and use read;
   neither flag -> read ("dubious"); a single-sided ref as now. `_stream_of(...) === nothing || s.erased` is the noent case.
3. `pl_close` (line ~1286): the pair throws NotPortedError. Port pl-file.c:4702-4745: pair: close write if not erased, then read if
   not erased (`rc = do_close(...) && rc`), rc starts true (both erased -> true); a missing/erased side is `_stream_of(...) === nothing`.
4. New `pl_stream_pair3_va` (pl-file.c:1231-1290), PL_FA_VARARGS, flags 0, register in `PL_predicates_from_file` (upstream puts it
   at pl-file.c:6400; check the neighbours there). Mode +Pair: blob -> unify A2 with read via PL_unify_stream_or_alias if
   `!erased` (nothing in the table = erased), A3 with write likewise; non-blob atom: `get_stream_handle(ld, a, SH_ERRORS|SH_ALIAS|SH_UNLOCKED)`,
   `SIO_INPUT` flag -> unify A2 else A3; otherwise `PL_error(ld, "", 0, "", ERR_TYPE, mk_sym(T, :stream_pair), A1)`. Mode -Pair:
   `getInputStream(ld, A2, S_DONTCARE)` then `getOutputStream(ld, A3, S_DONTCARE)`; `ref = stream_ref(getStreamContext(gd,in), getStreamContext(gd,out))`;
   `PL_unify_atom(ld, A1, _stream_blob_term(ld, ref))`; then `releaseStream` of each non-nothing stream (`rc = releaseStream(s) && rc`).
5. The sites that stand for upstream's `PL_get_stream_handle` / `PL_get_stream(..., 0)` take `SH_NOPAIR`: pl-file.jl:1770, :1852(?),
   :1942, :3332 and pl-write.jl:2789 (their comments say "no SH_NOPAIR: get_stream_handle refuses a pair by name": update them).
   PL_get_stream_from_blob adds SH_NOPAIR when neither SIO_INPUT nor SIO_OUTPUT is asked.
6. Update the file-header "NOT PORTED ... stream_pair/3" lines (pl-file.jl:28-30, :317, :598-601) and the comment at
   `PL_predicates_from_file`. Manifest rows: pl_stream_pair3_va `Tuple{LD, Int, Int, LK.control_t{T}}, false`.
6b. Rows (a trio like test_notrace1_swipl, oracle swipl 10.1.20; hand-take the answers from swipl): the three test_io stream_pair
   tests (single x2, close), +Pair on a pair (both sides, after close of one side), -Pair with non-stream args (type/existence errors),
   `stream_pair(foo, A, B)` -> type_error(stream_pair, ...), write(Pair, x) after close -> existence_error, close(Pair) twice -> true (pair, both erased).
   Mutants: tools/mutants/ file with TARGETS listing test_notrace1_swipl.jl (items 1,2) and the new stream_pair test + test_io-style files
   that call pl_close / get_stream_handle (D-0238).

## Predicted upstream files that move (labelled predictions, not measured)
- test_pio (23): `$notrace/1` existence_error removed; the baseline note on the older line says NotPortedError ENC_UTF16BE (open/4), so
  test_pio may still stop there: prediction only that the first failure moves.
- test_debug: `edinburgh:notrace/0` gone; foreign_choice (`debug, nodebug, !`) should pass; the older baseline names
  prolog_frame_attribute:none#1: other tests in the file may still fail.
- test_io: stream_pair rows need item 3 (not yet edited).

## Left to do (next agent): item 3 edits above, then end-of-step checks:
`git diff --check`; `bash ~/backups/lk-tools/pubscan.sh 8a0efc81..HEAD` (0/0/0); `python3 -I tools/test_mutate_ci.py`.
These last three have NOT been run for the two commits above either.
