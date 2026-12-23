# REMGAP2 handoff (edit-only; nothing run; forced hand-back at the 150k cap before the test file was written)

Worktree /home/shivaji1012/code/lk-lane-remgap2, branch wip/remgap2 from 202366c80. Pin 18168e629eab. List:
lk-lane-prof1 evidence/GAPS2/real_gaps2.tsv (REAL-GAP rows of src/pl-tabling.c and src/os/pl-file.c, 7 names each).

## Done and committed
- f6949952e ADDED: pl-file.c dieIO and mbsnrtowcs; PRED_IMPL-name markers (src/os/pl-file.jl, test/static_analysis_manifest.jl).

## pl-file.c (7 names)
- (b) written: `dieIO(ld)` (src/os/pl-file.jl after closeFiles; no caller, PL_cleanup keeps its flush because PL_halt re-halts over the
  same streams; DIVERGES says so; `noprotocol` not called, Sprotocol stays nothing), `mbsnrtowcs(::Nothing, src::Ref{Ptr{UInt8}}, nms, len, ps)`
  (libc fallback over `mbrtowc`; no caller, the one upstream caller is read_pending_input's ENC_ANSI case, which is on another branch).
  Manifest rows added for both (`# REMGAP2`).
- (a) markers renamed to the PRED_IMPL name, `as <jl>` kept: `$stream_property`, `$stream_properties`, `$streams_properties`, `$alias_stream`
  (precedent `# PORT: pl-prims.c $term_id as pl_term_id2_va`). The old marker names were the C function names (dstream_property ...), which
  coverage_credits (tools/port_check.jl:838) already credits; GAPS2 did not see that. Two markers cannot stack on one definition (the first
  would be MARKER-ORPHAN, tools/port_check.jl:1322), so the C-name marker was replaced, not duplicated. Merge note: wip/file1 and wip/stream2 carry the
  old marker lines (one-line conflicts).
- (c) candidate: `controlWrappedIO` (pl-file.c:6030-6044). Replaced by: `wrapIO` leaves `handle`/`functions` in place (src/os/pl-stream.jl
  wrappedIO DIVERGES), and the control-path requests read the stream itself: `_std_fileno` (src/os/pl-file.jl, file_no/1) and `Ssetenc`
  (src/os/pl-stream.jl:421). The note at src/os/pl-file.jl (search `controlWrappedIO`) names it. PROBE: evidence/REMGAP2/probe_fileno.pl/.out
  (swipl 10.1.20: file_no of user_input 0 before and after set_prolog_IO). TEST: no test yet (the testset is in the draft below).
- Slock/StryLock/S__wait: not touched (Slock and StryLock are WRITTEN-ON-BRANCH wip/lane-leftrows14, wip/stack-lanes2; they are pl-stream.c, not in
  this list; S__wait is a separate step).

## pl-tabling.c (7 names): no code written
- sdg_init: (c) candidate. Replaced by `mk_sym(T, :positive)` etc. (interned at first use, src/pl-tabling.jl:10878, :10788) and the functors looked up
  where built; note src/pl-tabling.jl:10657. TEST: existing rows `$tbl_sdg` in test/core_lang/test_tabling_sdg_swipl.jl (tsg01-03) and
  test/core_lang/test_tabling_restraint_wb_swipl.jl (line 122-224, answers vs swipl); no new test written.
- register_waiting, unregister_waiting, thread_waits_for_trie, is_deadlock, stat_deadlock, wait_for_table_to_complete: `#ifdef O_PLMT`, the wait-for graph of
  threads of SHARED tables (pl-tabling.c:12073-12230). They need `trie.tid` (field absent from `trie{T}`, src/pl-incl.jl:3507, one constructor site src/pl-trie.jl:147),
  a `waiting` array in the global data (`PL_global_data`, positional constructor src/pl-setup.jl:740; fields near src/pl-global.jl:263) and a condition
  variable. wip/tabgap1 (evidence/TABGAP1/handoff.md) skipped them for the same reason (owner TH1); `claim_answer_table` refuses a shared table by name.
  (b) is possible after TH1 adds `trie.tid`, `gd.tabling_waiting`, `gd.tabling_cvar`; I did not add them: both structs are positional, other lanes edit the
  same lines. Decision for the audit: add the two fields now (tabling lane), or leave to TH1. The pl-thread.c `register_waiting`/`unregister_waiting` are different functions.

## Platform / not written
- pl-file.c `poll`: Windows branch (class column), not mine.

## Owed (next agent; this one hit the context cap)
1. test/core_lang/test_remgap2.jl: draft in evidence/REMGAP2/test_remgap2.jl.draft (copy it there, `git mv`-free: `cp`). Testsets: dieIO, mbsnrtowcs (ASCII rows plus C.UTF-8 rows
   guarded by setlocale), PRED_IMPL-name rows ($alias_stream, $stream_property, $stream_properties vs probe_alias.out), controlWrappedIO. Unrun; Julia parse unchecked.
   `PL_get_stream(ld, t, flags)` takes a UInt32, `lk_sym(_RG, :name)` for atoms, as test_file_leftrows11.jl does.
2. tools/mutants/REMGAP2.py (format of tools/mutants/LEFTROWS11.py): rows on dieIO (drop `closeFiles(ld, true)`, drop `empty!(gd.stream_aliases)`, drop `empty!(gd.stream_table)`,
   `s.context = 0` removed, `ld.IO_initialised = false` removed, guard `if ld.IO_initialised` inverted), mbsnrtowcs (`count += 1` -> `count += 2`; `src[] = us` dropped at the end;
   the -2 branch `return count` -> `return count + 1`; the -1 branch return); TARGETS = ["test/core_lang/test_remgap2.jl"] plus the older tests that call closeFiles
   (test/core_lang/test_file_leftrows11.jl) and stream-property tests. Never mutate the `while us < es` condition (mbrtowc returning 0 for a NUL byte does not advance: upstream
   behaviour, copied; a test must not feed NUL).
3. Run: `warm.sh fmt`, `check` (Aqua on `mbsnrtowcs(::Nothing, ...)`, JET on the two manifest rows), the test file on all three term types, test_type_discipline.jl,
   `tools/pkgtest_way.sh test/core_lang/test_remgap2.jl`, port_check (the four renamed markers and the `$` names), term scan over diff and messages (run by REMGAP3: clean after rewording).
4. Cost rows owed: test/pkgtest_costs.tsv and test/unit_costs.tsv, one row each for test/core_lang/test_remgap2.jl (never hand-edited by me; ~3 s guess).
5. docs/port_inventory.md is not regenerated.

## Private-register note (neutral)
pl-file.c mbsnrtowcs: `mbrtowc` returns 0 for a NUL byte, `us += skip` then does not advance; a NUL inside the bytes would keep the loop on the same byte. Copied as is.

Hand-back: functions written (b): 2.

## DONE block (REMGAP3, edit-only agent; nothing run)
- bac039bba test/core_lang/test_remgap2.jl (the draft, checked against src/os/pl-file.jl: names and signatures found; `sin.functions ===`
  instead of `==`). 9495824d7 tools/mutants/REMGAP2.py (20 rows, 1 declared equivalent: D10; `python3 -I tools/mutate_ci.py plan` exits 0,
  `python3 -I tools/test_mutate_ci.py` OK) and a test edit: the dieIO row gives `sout` an alias and a file name (a standard stream is not
  closed, so its alias stays for dieIO's own drops; without it `empty!(stream_aliases)` is already covered by closeFiles' unaliasStream).
- Written code: none (b = 0). The draft's Julia parse is unchecked; the C.UTF-8 rows of mbsnrtowcs are skipped (with an @info) when libc has
  no such locale, then M2, M4, M5, M6, M7, M10 survive for that reason alone: whether the CI image has C.UTF-8 is unchecked.
- Owed gates (none run): `tools/warm.sh fmt`, `check` (Aqua on `mbsnrtowcs(::Nothing, ...)`, JET on the two manifest rows),
  `warm.sh file test/core_lang/test_remgap2.jl` on all three term types, test/test_type_discipline.jl,
  `tools/pkgtest_way.sh test/core_lang/test_remgap2.jl`, push `mutants/REMGAP2` at the WIP SHA, branch-gate, term scan, then `gate/remgap2`
  and `mutants/REMGAP2` at the same SHA; port_check for the four renamed markers; docs/port_inventory.md regenerate.
- Cost rows owed: test/pkgtest_costs.tsv and test/unit_costs.tsv, one row each for test/core_lang/test_remgap2.jl (generated by the
  runners, never hand-edited; ~3 s guess).
- Decisions for the audit: (1) pl-tabling.c wait-for graph (6 names): add `trie.tid`, `gd.tabling_waiting`, `gd.tabling_cvar` now or leave to
  TH1; (2) the controlWrappedIO, sdg_init candidates as declared-equivalent (c); (3) merge note: wip/file1 and wip/stream2 carry the old marker
  lines (one-line conflicts).
- Handoff text above ("Hand-back: functions written (b): 2") is the earlier agent's count; this step wrote 0.
