# THR-A4 handoff (edit-only, NOTHING RUN; forced hand-back at the 150k cap)

Worktree ~/code/lk-lane-thra3, branch wip/thra3. Full state also in ~/backups/lk-reports/thra4_handoff.md (sections Task 1, Task 2+3, SKIPPED).

## Commits
- 358c6fec5 FIXED: piece-1 test fixes (`_TRUE`/`_FALSE`, r04 comment, cost line in test/pkgtest_costs.tsv, `git rm evidence/THR-A3/commit_msg.txt`, two long test lines broken)
- 7e67d316e ADDED: `tid` field, system_thread_id, thread_tid_property, tprop_list, _thread_get_prop_def, advance_state, pl_thread_property2_va, pl_is_thread1_va,
  manifest rows, `pl-thread.jl ccall` allowlist row; r06/r07 `_formal` expectations now ["type_error","bool","foo"].

## UNCOMMITTED in the working tree (the cap hit before the commit): test/core_lang/test_thr_a3_class_a_swipl.jl
Header comment + helpers (`_CTX`, `_put!`, `_call`, `_all`, `_TP`, `_IST`, `_th`, `_pn`) + `_threads_db()` + testsets THR-A4 r09-r15 (tid, tprop_list/get_prop_def, advance_state and
the state code, thread_property/2 of one thread, of every thread, errors/retry state/cut, is_thread/1). Expected values from swipl 10.1.20 are in the header.
KNOWN FIXES STILL TO MAKE BEFORE COMMITTING IT (found on re-read):
1. `_f(x::Float64) = lk_gnd(_P, x)` is used (r14, r15) and NOT defined: add it after `_i(n::Int) = ...`.
2. r14, the `w6` rows: `_call(ld, _TP, _a(:w6), _v())` must be `_call(ld, _TP, _a(:w6), _c(:id, _v()))` (both calls): with an unbound property the first answer is a retry code and `_call` asserts FTRUE/FFALSE.
3. r13 comment "a thread given as a variable that is bound again..." is wrong: the row is a named thread (w7) with every property (7 answers).
4. r14 comment "a cut and an unknown control": only the cut is tested.
5. Hand-format any `@test` line over 92 columns in the new testsets (the formatter was not run).
Then `git add` + commit (message via the Write tool, `git commit -F`).

## NOT DONE
- `tools/mutants/THR-A3.py` (task 4): not written. Format of an existing tools/mutants/*.py (e.g. THR-T7.py); TARGETS must name EVERY test file that exercises the mutated code:
  core_lang/test_thr_a3_class_a_swipl.jl, test_thr_t2/t3/t4/t7 (+ any file that builds a PL_global_data and reads thread infos). Candidate mutants, each caught by a row above:
  `set_system_thread_id` without the tid (r09, r12 system_thread_id(N)); `thread_tid_property` ignoring has_tid (r09); `advance_state` not skipping RESERVED (r11, r13) or UNUSED/nothing slots;
  `advance_state` not wrapping p to 1 (r11); `tprop_list` entry swapped (r10, r12 order); `_tpenc` dropping `ep` (r14 state code); `_thread_get_prop_def` arity test removed (r10 id(_,_)),
  domain_error -> type_error (r10, r14); `pl_thread_property2_va` first-call branch not calling get_thread (r14 existence_error), `et` branch not unifying the thread (r13),
  `pl_is_thread1_va` warn=true (r15: error pending), FRG_CUTTED returning FFALSE (r14).
- Not run: fmt, check, the three term types, test_type_discipline, pkgtest_way (needs the warm slot), JET/AllocCheck for the new manifest rows (the Bool third element is `false` everywhere).
- Not registered in `PL_predicates_from_thread` (boot-image/r2 pins not touched).
- Known differences pinned in tests: `thread_property(main, size(_))` fails (swipl: size(N)), main has no `class(console)`.

## Unverified
- `ccall((:gettid, LIBC), Cint, ())` in `_os_gettid` (LIBC is defined in src/os/pl-os.jl, included after pl-thread.jl: resolved at run time).
- `initPrologThreads!` now calls `set_system_thread_id(info)` (defined later in the same file).
- `PL_get_name_arity` on an atom answers arity 0 (the T7 queue rows rely on the same).
- Struct change (PL_thread_info gained `tid`): warm daemon restarts by itself; boot_image/r2 pins expected unchanged.
