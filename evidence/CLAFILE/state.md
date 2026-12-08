# CLAFILE state: class-A rows of src/os/pl-file.c (audit D-1304 (2)c, D-1305)

Branch wip/cla-file at origin/main 6ef67204; pin 18168e62 (C read from `git show 18168e62:src/os/pl-file.c`).
EDIT-ONLY: nothing below was run (no Julia, no daemon). Queue: `PORT_QUEUE.md` rows `A` of src/os/pl-file.c (26).

## Rows (26)

CODED (src/os/pl-file.jl unless named):
| C name | Julia name | where |
| setFileNameStream_unlocked | setFileNameStream_unlocked (setFileNameStream now calls it; openStream calls it, as C pl-file.c:4368) | pl-file.jl:35-65 |
| symbol_not_a_stream | symbol_not_a_stream | after symbol_no_stream |
| getExistingStreamContext | getExistingStreamContext | before aliasStream |
| referenceStandardStreams, unreferenceStandardStreams | same | before restoreStandardStream |
| PL_release_stream_noerror | PL_release_stream_noerror | after streamStatus |
| PL_acquire_stream | PL_acquire_stream (+ method getStream(::Nothing)) | after getStream |
| PL_get_stream_from_blob | PL_get_stream_from_blob (+ consts SH_NOPAIR, SH_TRYLOCK here, SIO_TRYLOCK in pl-stream.jl) | after get_stream_handle |
| _PL_streams, _PL_stream | same | before unify_stream_ref |
| PL_current_input, PL_current_output | same | before getStreamWithPosition |
| put (put/1, put/2: put1, put2) | pl_put1_va, pl_put2_va + table entries "put" 2, "put" 1 in PL_predicates_from_file (upstream order: after put_char) | after put_code1 |

SKIPPED (exist on main by logic):
- `$pop_input_context`, `$push_input_context`: pl_pop_input_context0_va / pl_push_input_context1_va (pl-file.jl, via pop_input_context, push_input_context).
- `$set_source_location`: pl_set_source_location2_va.
- getBinaryInputStream, getBinaryOutputStream: pl-file.jl getBinaryInputStream, getBinaryOutputStream.
- get_char, get_code, peek_byte, peek_char, peek_code: get_char1/2, get_code1/2, peek (+ peek_*1/2_va) in pl-file.jl; the queue key `get_char` is the PRED_IMPL pred name, the C functions are get_char1/get_char2 etc.
- open: pl_open3_va, pl_open4_va (open3, open4).
- newline_domain_error: pl-file.jl newline_domain_error.

BLOCKED / NEEDS RULING: none.

## Declared divergences and the D-1303 (3) sentence (second thread, GC)
- `_PL_streams` returns the engine's `IO_streams` vector (upstream: `&Suser_input`, the head of that array): a second thread's engine has its own `ld.IO_streams` as upstream's per-thread `LD->IO.streams`, so it sees its own array, and the vector is an ordinary reference the GC keeps alive as long as the caller holds it (no dangling pointer as in C). `_PL_stream`: same; no NULL-engine case (`ld` is the argument).
- getExistingStreamContext returns the table number (0 = NULL), file-wide divergence of the stream table (`gd.stream_table`): a second thread reads an entry another thread may be writing, with no lock (file-wide "no locks" divergence, pl-file.jl header); entries are only appended or set to nothing, and the GC keeps a table entry's stream alive while it stays there.
- referenceStandardStreams / unreferenceStandardStreams: `Sacquire`/`Srelease` count `s.references` with a plain (non-atomic) increment: two threads racing on one stream can lose an update (file-wide divergence, pl-stream.jl Sreference); the count frees nothing, the GC owns the stream.
- PL_acquire_stream, PL_current_input, PL_current_output: no stream lock (`getStream`): a second thread can use the stream at the same time; GC keeps the stream alive while the caller holds it.
- PL_get_stream_from_blob: SH_TRYLOCK is computed and passed, `get_stream_handle` ignores it (no locks): on a second thread a contended stream does not fail the call. SH_NOPAIR likewise ignored: a stream pair is refused by name (`NotPortedError`), a standing divergence of get_stream_handle.
- setFileNameStream_unlocked / setFileNameStream: `gd.stream_filenames` (Dict, shared) is written without a lock; the Dict holds the stream strongly, so a stream with a recorded name is not collected until `freeStream` removes it; no atom registration (no atom GC).
- PL_release_stream_noerror: no locks, so `releaseStream` fails only when the unbuffered write-out of `Sunlock` fails.
- put/1,2: S2A's handoff moved them to R3 ("dict-function names"); swipl at the pin defines them as the Edinburgh predicates (`predicate_property(system:put(_), built_in)` is true, live swipl), they are class-A queue rows, so they are registered. Behaviour = put_code/1,2.

## Tests written (UNRUN)
- test/files/test_open_close_swipl.jl: rows p01-p07 in `_CASES` (put/1,2 against live swipl through the program differential; the `_CASES[end]` guard "e09" is kept last) and two new testsets at the end of the file: "CLAFILE: symbol_not_a_stream ..." and "CLAFILE: PL_get_stream_from_blob ...; setFileNameStream_unlocked".
- Queue for the warm slot: `tools/warm.sh file test/files/test_open_close_swipl.jl` on all three term types; `tools/pkgtest_way.sh test/files/test_open_close_swipl.jl`; test/test_type_discipline.jl; `tools/warm.sh check`.
- Not covered by a test: the FAILING branch of PL_release_stream_noerror (needs a Julia IO whose flush throws under an unbuffered output stream; success branch and the pending exception are covered); SH_NOPAIR/SH_TRYLOCK pass-through is unobservable (get_stream_handle ignores both): equivalent-mutant candidates.

## Manifest rows (test/static_analysis_manifest.jl), copied from neighbours, NOT run
symbol_not_a_stream, PL_get_stream_from_blob (UInt32 flags), getExistingStreamContext, referenceStandardStreams, unreferenceStandardStreams, _PL_streams, _PL_stream, PL_current_input, PL_current_output, PL_release_stream_noerror, setFileNameStream_unlocked (T, Nothing), pl_put2_va, pl_put1_va, getStream(Nothing), PL_acquire_stream (IOSTREAM, Nothing).

## Commits
NONE YET (agent hit the 150k cap before the commit). Index holds src/os/pl-file.jl, src/os/pl-stream.jl,
test/static_analysis_manifest.jl and this file (staged); test/files/test_open_close_swipl.jl is MODIFIED BUT NOT STAGED
(the commit hook refuses a partial index). Next agent: `git add test/files/test_open_close_swipl.jl`, then ONE commit
alone in its own Bash call (subject `ADDED: pl-file.c class-A rows: ...`, Co-Authored-By line); if the test-evidence hook
blocks, leave it staged and report. Then: re-read the diff once (nothing was run), and the remaining class-A rows
are all coded or skipped (see the table): the step is complete after the commit and the queued runs.

## RUN LOG (CLAFILE-RUN agent, second daemon, 2026-12-08)
- Commit 0c6cc8990 exists (the earlier "NONE YET" note is stale).
- Daemon start (LOGICKERNEL_WARM_SECOND=1, fresh worktree): ~35 min cold precompile, ready pid 821294.
- (1) fmt vs origin/main by snippet: rewrote src/os/pl-file.jl, test/files/test_open_close_swipl.jl (line wrapping only).
- (2) `warm.sh check` #1: FAIL in 1198s. Causes: (a) home/ not built -> the inert Pkg.test-way run of test_open_close_swipl.jl errored 12 testsets
  ("home/boot/init.pl is missing"; 969 s wasted): home/ built via tools/build_home.jl through warm.sh send; (b) port_check: INVENTORY-DRIFT, COVERAGE-DRIFT,
  R2-STATUS-DRIFT (put/1,2 now ported: `warm.sh inventory` regenerates) and R2-OWNER-STALE docs/r2_owners.tsv pred:put/1, pred:put/2 (rows removed).
  The two JuliaFormatter ParseError warnings (evidence/F1B, evidence/F2 templates) are pre-existing.
- (3) `warm.sh file test/files/test_open_close_swipl.jl` (all 3 term types; the file is term-generic): client TIMEOUT at 1800 s (exit 2, no output printed),
  the daemon finished the run at 65m28s: Pass 2208/2208 (736 each: reference 18m22s, alt 23m53s, alt_interned 23m12s); grep SKIP/Warning/broken in the run's output: 0.
  The "q2:1:3: Syntax error: End of file in quoted atom" lines are swipl's stderr of an existing differential row (not a test failure).
  New rows p01-p07 (put/1,2) and the two CLAFILE testsets passed on all three. NO source fix was needed so far.
- (2b) `warm.sh inventory` -> docs/port_inventory.md + docs/architecture.md regenerated, port_check clean (437 files).
- (3b) test/test_type_discipline.jl 45/45 (11m38s, exit 0). Other files exercising the touched src (named by choice: they name put_code, getStream,
  get_stream_handle, openStream/setFileNameStream, PL_current_*; `branch-gate-files` list): test_manifest_entries 9/9, test_lint_globals 9/9,
  test_read_positions_swipl 141/141 (x3), test_lb5_swipl 417/417 (x3), test_s2a_swipl 474/474 (x3), test_byteio_swipl 348/348 (x3): all exit 0.
  grep SKIP/Warning/broken: 0 everywhere except test_s2a_swipl: 3 swipl "Singleton variables: [S]" warnings of the test's own temp s2a.pl (pre-existing, not a SKIP).
- (4) swipl re-verified by hand: put/1,2 rows p01-p07 (answers match the test's expectations incl. context put/1, put/2), `nl(1.5)` -> domain_error(stream_or_alias,1.5),
  predicate_property(system:put(_), built_in) true.  The differential rows also ran with LOGICKERNEL_REQUIRE_SWIPL=1.
- Commit 54ff35443 (FIXED: ...). Next: `warm.sh check` again (with home/ built), then the gate evidence.
- (2c) `warm.sh check` #2 (tree at 31133a159): the daemon's own run PASSED every stage it reached — Blue-clean (JuliaFormatter 2.14.0), port_check clean (437 files;
  2539 DIVERGES, 43 NOT PORTED), manifest covers every method (6917 entries), term scopes valid, meta files pass; source greps clean. The CLIENT reported FAIL exit 2
  because format_port_check exceeded its 1800 s client timeout (manifest_owned alone 2679 s on this loaded daemon, 2 other lanes' neighbours measured 500-700 s):
  a timeout, not a finding. The Pkg.test-way run was "over budget (estimate 5412s > 120s) — left to the branch-gate", so it was run by hand (below).
- (6) `tools/pkgtest_way.sh test/files/test_open_close_swipl.jl` #1: KILLED at its 3G cap during a fresh precompile of LogicKernel ("REFUSED the last cache of ANOTHER
  checkout ... building this checkout's own cache": peak 3072 MiB, oom_kill 1; not a test failure); #2 with LOGICKERNEL_INERT_MEM_MAX=5G: see the next line.
- (6b) pkgtest_way #2 (LOGICKERNEL_INERT_MEM_MAX=5G): "test_open_close_swipl.jl passed the way Pkg.test runs it", peak 3206 MiB (cap 5G, oom_kill 0), exit 0.
- (7) Gate evidence: `WARM_TIMEOUT_S=14400 bash ~/code/CognitiveSubstratesAI/workflows/lk_gate_evidence.sh ~/code/lk-cla-file` started after this commit (the
  default 1800 s client timeout cut the 65-minute x3 file run and the manifest stage on this daemon). Log: ~/code/lk-cla-file/.warm/gate_evidence.log.
- Nothing needed a src/test fix beyond formatting + inventory + r2_owners; no test weakened, no floor lowered. NOT run: static analysis (D-0220), mutants, bench.

## CLAFILE-R2FLOOR (2026-12-08)
- ci/clafile run 48049976950 (compile job) failed on test/test_r2_status.jl:578-579 only: the owned-row floor 144. CLAFILE registered put/1,2 and
  docs/r2_owners.tsv lost `pred:put/1` and `pred:put/2` (S2a); `git diff origin/main -- docs/r2_owners.tsv` shows exactly those two lines.
- MEASURED with r2_collect on this tree (warm daemon, tools/warm.sh send): 840 rows, 142 owned, 39 NO OWNER. Floor 144 -> 142 (commit a88cc6d7a), dated comment line added.
- Runs: `warm.sh file test/test_r2_status.jl` 128/128 (46 s; the file is not term-generic, one run), no SKIP/Warning/broken; `pkgtest_way.sh test/test_r2_status.jl` passed
  (peak 363 MiB); `warm.sh fmt` clean; `warm.sh check` PASS in 2255 s (manifest substage 2068 s on a loaded box).
- Scan of other floors/counts over owners/inventory/registrations in test/: only test_r2_status.jl has an owned-row floor; test_port_check.jl uses fixtures; no test
  defines a user predicate put/1 (the `put(` hits are Julia helpers). test_s2a_swipl, test_lb5_swipl, test_byteio_swipl, test_read_positions_swipl already ran green on the earlier tip.
- Daemon: started as the SECOND lane (only one other daemon, lk-cla-prims, was running; THIRD was refused by warm.sh).
- Gate evidence started after this commit; log ~/code/lk-cla-file/.warm/gate_evidence.log.
