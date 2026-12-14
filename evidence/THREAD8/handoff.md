# THREAD8 handoff (partial: step 1 done, steps 2 to 4 owed; forced hand-back at the 150k cap)

Worktree /home/shivaji1012/code/lk-lane-s02, branch wip/s02-thread. Start 9a5643e0e. Nothing pushed. lanes.conf and the channel untouched.
Functions written (b): 0.

## Commits after 9a5643e0e (oldest first)
- 8efb7694f  comma missing after the thread.waiting_for argument of the PL_local_data constructor call (src/pl-global.jl): the file did not parse.
- 54cc539ae  pl_statistics_ld(ld, k, value) as a `function ... end` (the one-line `::Bool where {T} =` form left T unbound: did not load).
- e5318dd10  Blue formatting: 8 src files, 22 test files, test/static_analysis_manifest.jl; 5 mutant rows re-fitted by evidence/THREAD8/tools/refit.py.
- 8da91d69f  test_thra29_swipl.jl second formatter pass (the first pass was not idempotent).
- 4d37d59f5  port_check findings: pl-read.jl four helper markers (digit_chars, mpz_from_digits, scan_decimal_mpz, scan_number_mpz) turned into
  ORIGINAL comments (names are not in pl-read.c at the pin); pl-thread.jl UPSTREAM lines for pl-mutex.h, pl-incl.h, SWI-Prolog.h and
  `thread_affinity as pl_thread_affinity3_va`; pl-trace.jl `helpTrace as _TRACE_COMMANDS`, `helpInterrupt as _HELP_INTERRUPT_TEXT`;
  docs/r2_owners.tsv: 5 rows dropped ($sig_unblock/0, set_thread/2, thread_create/3, thread_join/2, thread_statistics/3); docs/architecture.md
  upstream columns of three rows; docs/port_inventory.md regenerated (`warm.sh inventory`); the architecture row of src/pl-mutex.jl no longer says
  the mutex table is missing.
- 1bc9f8921  manifest: pl_prolog_skip_level2_va row was listed twice (THR-A9 copy dropped).
- e4ef1849f  manifest rows: _mark_record_nothing, _no_destroy_interactor, _thread_handle_bytes, _thread_queue.
- 6fdacf7be  manifest rows: default-argument forms markAtomsMessageQueue(queue), markAtomsThreadMessageQueue(ld), markAtomsMessageQueues(gd),
  wakeupThreadsModule(ld, m).
- tip: the commit that adds this handoff (see `git log -1`).

## Step results
| step | result |
| 1 fmt | done through `warm.sh send` of a format snippet on the 31 files `check` named (`warm.sh fmt` sees only uncommitted files: every file here is committed) |
| 1 check | PASS in 282 s at 6fdacf7be (format, port_check, manifest, term scopes, meta files, inert guard, source greps), 9 runs in all, each failure different |
| 1 Pkg.test-way inside check | over budget (estimate 2340 s): left; owed as `tools/pkgtest_way.sh <file>` ONE at a time for each changed test file |
| 2 per-file x3 | NOT RUN. evidence/THREAD8/tools/runfiles.sh and the list evidence/THREAD8/tools/files.txt (39 files, test_type_discipline first) are ready; start it in a capped scope |
| 3 `_BI_KERNEL_MISSING_FOREIGN` | NOT RUN (value in the file is still 132, line 291 of test/db/test_boot_image_swipl.jl) |
| 4 reword | NOT DONE. Messages to reword: 54a6711c3 (the zero-count phrase in the last body line) and 2b0d974ea (quotes "abort"). The hashes before the commits above are unchanged; do the filter-branch BEFORE any further commit so refs/original handling stays simple, or after, over the whole range 202366c80..HEAD |
| pubscan | NOT RUN |

## Daemon
The daemon of this worktree is RUNNING (started by `check` with LOGICKERNEL_WARM_SECOND=1: another lane's daemon, lk-lane-recb5, ran beside it; two daemons).
Every `warm.sh` call of this lane needs `LOGICKERNEL_WARM_SECOND=1` in front. A daemon of this lane is idle between calls; it exits by itself after 3600 s without a request.
`check` restarted the daemon itself once (stale old signatures of re-signed functions), as its own routine.

## Open items
- 45 mutant rows no longer find their `old` text after the formatter (mutcheck: `python3 -I evidence/THREAD2/tools/mutcheck.py` prints them): MUTEX1 (about 15, rows built by helper calls `mu(...)` and constants SV_WARN etc.),
  MUTEX3 3, MUTEX4 4, A18 2 (M21, M22), A3 2 (M42, M43), A7 2 (M22, M25), A9 1 (M103), REST1 3, T15 3, T9 5, THRA23 4, THRA24 2, THRA26 6.
  Re-fit by hand (the new text of each quoted line is in the file at the place the id names); refit.py fixed 5 and left these because the edit crosses a rewrapped line.
- Pkg.test-way run of each changed test file (pkgtest_way.sh), one at a time (~3 GB).
- Per-file x3 of the 38 test files plus test_type_discipline; read each for Warning/SKIP.
- The 21 names without a PORT marker and the th1-clean names are not this step (THREAD7 list).
- Gate list still owed after those: mutants push at the WIP SHA, branch-gate-free evidence per D-1127 (dispatcher), term grep, gate/<step> + mutants at the same SHA.
- Banned-word scan of this step's own commit bodies: none of them uses the listed words (checked by eye); pubscan will say.
