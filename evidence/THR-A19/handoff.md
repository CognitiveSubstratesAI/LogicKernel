# THR-A19: collector-thread signals, cgc_thread_stats, affinity list, CpuCount (edit-only, nothing run) - CODE, TEST, MUTANTS COMMITTED, NOTHING RUN

Worktree ~/code/lk-lane-thra3, branch wip/thra3. No Julia, no push, no daemon, lanes.conf untouched.
Hand-back forced at the 150k cap (hook). Commits over fd3754a81: b41d51842 (UPSTREAM: code + manifest rows). Nothing else committed.

## State (final for this piece, edit-only, nothing run)
- TEST commit: test/core_lang/test_thr_a19_swipl.jl (`_formal` shows an integer child as "int:N"; the [-1], [0,-3], [n], [100000], [0,100000,-1] rows and the two r06 rows
  name the integer culprit), tools/mutants/THR-A19.py (54 rows A19-M1..M54, TARGETS = the A19 test only; mutchk: bad 0, union==TARGETS; the `n - 1 == 100`
  variants, `Cint(83)` and the `tail = affinity` copy are listed as NOT LISTED in the file header), cost rows (a GUESS, 2.0) in test/pkgtest_costs.tsv and test/unit_costs.tsv.
- The gate agent runs: fmt (re-fit any mutant `old` it rewraps, then mutchk again), check, test_thr_a19 on three term types, test_type_discipline.jl,
  `tools/pkgtest_way.sh test/core_lang/test_thr_a19_swipl.jl`; push mutants/THR-A19 and gate at the same SHA. Risk spots (a)-(f) below are untested.
- Left for later pieces: the list under "Dedup / skipped".
- Commits over fd3754a81: b41d51842 (UPSTREAM code + manifest), a10bbe4b8 (DOC, first test draft), 9f8467564 (TEST: final test, 54 mutants, cost rows).
- pubscan `fd3754a81..HEAD thra19` (before this DOC commit): private-id-lines 0, wording-lines 0, the D-0164-terms count 2, both in a10bbe4b8
  test/core_lang/test_thr_a19_swipl.jl: upstream constant names only (the request-word constant of the collector, test lines 118 and 175 at HEAD);
  the lines that name the PL-prefixed signal constant are filtered out by the scan. D-1399's waiver covers only four help-text lines, so these
  two are listed here for the audit.

## What was written (b41d51842)
src/os/pl-os.jl: `CpuCount()::Int` (pl-os.c:381, `sysconf(_SC_NPROCESSORS_ONLN)` = 84).
src/pl-thread.jl, section "THR-A19" just before `PL_predicates_from_thread`: `cgc_stats` (mutable struct, 4 Int fields, zero constructor
`cgc_stats()`; pl-incl.h:1585), `signalGCThread(ld, sig)`, `isSignalledGCThread(ld, sig)`, `_acquire_ldata(ld, info)` (ORIGINAL helper: `info.thread_data`,
else `ld` when `ld.thread_info === info`), `cgc_thread_stats(ld, stats)`, `get_cpuset(ld, affinity)::Union{Nothing,BitSet}`, `set_affinity(ld, affinity)::Int`
(0 or `EINVAL`, the const of src/os/pl-stream.jl:1872). `raiseSignal` = `raiseGcSignal!`, `PL_pending` = `pendingGcSignal` (any virtual signal bit
`sig - SIG_PROLOG_OFFSET`). Manifest: 7 rows (6 after clear_low_c_stack with a THR-A19 comment, `CpuCount` after `CpuTime`).
No existing struct changed, no constructor site: the daemon restart is only for the new struct (a new definition, not a changed one).
Merge note: `cgc_stats` is new and has no twin on the other lines; nothing in src/pl-incl.jl was touched this piece.

## Dedup / skipped (checked with git grep -nw over HEAD and wip/lane-thrk1 wip/threads-j1 wip/thr-sig1 wip/thr-t18 wip/thr-sup1b wip/stacka)
Ported names exist on no ref as code: signalGCThread (only the THR-A18 header comment), isSignalledGCThread, cgc_thread_stats, get_cpuset, set_affinity, CpuCount.
The gapscan defs.pkl is stale (it still lists the A17/A18 names). Left, with reasons:
- thread_handle group (write_thread_handle, release_thread_handle, save_thread, load_thread, gc_thread, thread_gc_loop, start_thread_gc_thread, discard_thread):
  wip/threads-j1 defines `thread_handle{T}` in src/pl-global.jl (11 fields incl. `serial`, interactor fields) and `thread_state` differently; a second
  definition here would be a redefinition at the merge. discard_thread/gc_thread also call `destroy_interactor` (absent on this line). A faithful port needs
  the dispatcher to pick which struct this line adopts; recommendation: wait for the merge of wip/threads-j1, then port the 8 functions on top of its struct.
- resizeThreadMax: `alloc_thread` asserts `length(ts.infos) == i - 1`; a doubled array would break it.
- GCmain, PL_destroy_engine, activate_interactor, suspend_interactor (engine attach/detach, handle); procps cache + Sync*CPU (ThreadCPUTime is CLOCK_THREAD_CPUTIME_ID);
  recursiveMutex*/SimpleMutex wrappers (counting_mutex chain); markAtoms*MessageQueue* (no atom GC); link_mutexes/deleteMutexes (Windows critical sections; link_mutexes sets the next chain).

## Expected values (swipl 10.1.20, queried here)
thread_create(true, I, [affinity(L)]): `[a]` type_error(integer,a); `[-1]`, `[0,-3]` domain_error(not_less_than_zero,N); `[]` domain_error(cpu_affinity,[]);
`[100000]`, `[0,100000,-1]` existence_error(cpu,100000); `foo`, `[0|foo]` type_error(list,foo); `L` and `[0|_]` instantiation_error; `[0,0,1]` ok;
`L=[0|L]` type_error(list,L cyclic). current_prolog_flag(cpu_count) = 4 on this host.

## Mutant plan (rows to write; old strings are unique in src/pl-thread.jl unless noted)
signalGCThread: `if truePrologFlag(ld, PLFLAG_GCTHREAD) && !gd.bootsession` -> `||` / `!flag` / drop the `!` of bootsession; `if tid > 0 && signalGCThreadCond(gd, tid, sig)`
-> `tid >= 0 &&` and `||`; `return raiseGcSignal!(ld, sig)                  # raiseSignal(LD, sig)` -> `return true`; `tid = GCthread(gd)` -> `tid = gd.thread.gc_id`;
success branch also raises. isSignalledGCThread: `if gc_running(gd) != 0` -> `== 0` and `> 2`; `& gc_sig_request(sig)) != 0` -> `== 0` and `|`;
`return pendingGcSignal(ld, sig)` -> `false` / negated. _acquire_ldata: `return ld.thread_info === info ? ld : nothing` -> `nothing` / `ld`; the `tld === nothing ||` line.
cgc_thread_stats: `1:ts.highest_id` -> `2:`; `if info !== nothing` -> `true`; `if tld !== nothing` -> `true`; `if size > 0` -> `>= 0`; `+= size` -> `= size`; `+= 1` -> `= 1`;
`:local` -> `:global`; the cgc_active test -> `if false` / negated / `&& i > 1`; final `return true` -> `false`. get_cpuset: `if i < 0` -> `<= 0`; `if i >= cpu_count` -> `>` and
`>= cpu_count - 1`; `push!(set, i)` -> `i + 1`; `!is_acyclic_cells(` -> positive; `PL_type_error(ld, "list", tail)` -> domain_error; `PL_get_nil_ex(ld, tail) || return nothing`
-> drop; `if n == 0` -> `== 1`; the `cpu_affinity` string; the culprit `head` -> `affinity` (only killed after the "int:N" rows). `n - 1 == 100`: every variant is
equivalent or a TIMEOUT (a cyclic list loops): do not list. set_affinity: `=== nothing && return EINVAL` -> `return 0`; final `return 0` -> `return EINVAL`. CpuCount: `Cint(84)` -> 85;
result `+ 1`. Run `python3 -I ~/backups/lk-reports/mutchk.py tools/mutants/THR-A19.py`: bad must be 0. Drop any mutant whose failure is a hang.

## Risk spots for the first run
(a) `_ref_cyclic` unifies a list cell with its own tail variable (expects no occurs check); (b) `n == Sys.CPU_THREADS` in r01 (fails only on a host where libuv and sysconf
disagree: a test slip); (c) `[]`'s `sym_text` is "[]" in `_formal`; (d) r04 sets `ld.lTop` and `i2.thread_data.lTop` directly (8 bytes per position; `_used_stack`);
(e) `PL_get_list_ex` on an unbound term must give instantiation_error (as THR-A18's r08 note says); (f) `i4.thread_data = ld` assigns the engine's own local data to another record.
## For the gate agent
fmt, check, test_thr_a19 on three term types, test_type_discipline.jl, `tools/pkgtest_way.sh test/core_lang/test_thr_a19_swipl.jl`; no other test file builds the new code.
Daemon state: none used; lanes.conf not touched.
