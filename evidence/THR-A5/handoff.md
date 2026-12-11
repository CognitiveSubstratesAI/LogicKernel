# THR-A5 handoff (edit-only, NOTHING RUN; forced hand-back at the 150k cap)
Worktree ~/code/lk-lane-thra3, branch wip/thra3.

## Commits
- a886ee37f FIXED: task 1, the four known faults of test/core_lang/test_thr_a3_class_a_swipl.jl (the `_f` float helper, `w6` rows with `_c(:id, _v())`, the r13/r14 comments, @test lines over 92 columns broken: r11 length line, r12 three, r13 one).
- (next commit) ADDED: tools/mutants/THR-A3.py, 56 mutants (A3-M1..M56) of THR-A3 and THR-A4; TARGETS = the A3 test + test_thr_t2, t3, t4, t7. Every `old` was counted exactly once in src/pl-thread.jl (python, no Julia); a python load of the file passes. Mutants M25-M27 target all five files, the rest the A3 file.
- Task 3 (code, committed with this handoff if the commit hook allows it; else UNCOMMITTED in the tree: `git status`): see below.

## Task 3: code written, NO TESTS YET
Files: src/pl-incl.jl (`thread_state` gained `const debug_classes::Dict{Symbol, Bool}`, constructor + DIVERGES comment), src/pl-thread.jl (block before `BeginPredDefs as PL_predicates_from_thread`), test/static_analysis_manifest.jl (THR-A5 block after pl_is_thread1_va), test/test_type_discipline.jl (`pl-thread.jl ccall` 1 -> 3).
C name -> Julia name:
- (ORIGINAL helper) `_thread_ld(ld, info)`: info.thread_data, or `ld` for the calling engine's own record (main has no thread_data), else nothing
- debug_thread_class (helper) -> `debug_thread_class(ld, class::Symbol)::Bool`
- update_debug_mode_from_class -> `update_debug_mode_from_class(ld, old::Union{Nothing,Ref{Bool}})`
- set_thread_class -> `set_thread_class(ld, info, class::Union{Nothing,Symbol})` (ld is an extra argument, DIVERGES)
- `$debug_thread_class`/4 -> `pl_debug_thread_class4_va`; debug_reset_from_class/0 -> `pl_debug_reset_from_class0_va`; set_thread/2 -> `pl_set_thread2_va`; thread_setconcurrency/2 -> `pl_thread_setconcurrency2_va` (ccall pthread_getconcurrency / pthread_setconcurrency in LIBC, glibc 2.39 here)
None is registered in `PL_predicates_from_thread` (pins not touched).
NOT PORTED / skipped: thread_detach/1 (pthread_detach, `joining_by`, `symbol` unported), is_engine/1 (get_interactor), thread_affinity/3 (sched_getaffinity of the pid: possible with ccall, not done), thread_join, thread_statistics/3, mutex_statistics/0, thread_signal etc.; `update_debug_mode_from_class(LD)` at thread start (pl-thread.c:2206, not added to the thread-start code); `info->in_exit_hooks` in `$debug_thread_class`.

## TESTS TO WRITE (next agent) in test/core_lang/test_thr_a3_class_a_swipl.jl (rows r16-r19), expected values QUERIED FROM swipl 10.1.20 (the oracle runs: /home/shivaji1012/.local/bin/swipl; a script is in /tmp/claude-1000/s/999818198650/scratchpad/q.pl, may be gone):
thread_setconcurrency/2 (use the process's level `old = ccall((:pthread_getconcurrency,"libc.so.6"),Cint,())`, restore it at the end): (X,0)->X=old; (Y,3)->Y=old and level 3; (Z,3)->Z=3; (5,3) SUCCEEDS (no set, no error); (W,W)->W=3; (_,a) returns true with `type_error(integer,a)` PENDING (swipl prints "did not clear exception", the C returns succeed; `_call` accepts FTRUE, then `_formal(ld) == ["type_error","integer","a"]`); not queried: (X,-1) (EINVAL -> system_error), query it first.
set_thread/2 (swipl): `set_thread(main, debug(false))` yes, thread_property(main, debug(false)); debug(true) back; `set_thread(self, debug(foo))` type_error(bool,foo); `debug(_)` instantiation_error; `set_thread(nosuch, debug(true))` existence_error(thread,nosuch); `set_thread(main, foo(1))` domain_error(thread_property, foo(1)); `set_thread(main, foo)` type_error(property, foo); `set_thread(main, _)` instantiation? NO: swipl gives instantiation_error for a variable second argument but the C would give type_error(property,_): check what `PL_get_name_arity` does on a variable here and pin the kernel's answer with swipl's in a comment (known-difference rule); `set_thread(main, alias(x))` permission_error('re-alias', thread, main) (main has an alias); `alias(_)` instantiation_error; `alias(1)` type_error(atom,1); `set_thread(self, class(user))` yes and thread_property(main, class(user)); `class(foo)` yes; `class(1)` type_error(atom,1); `class(_)` instantiation_error; `set_thread(_, class(a))` instantiation_error; `set_thread(1.5, class(a))` type_error(thread,1.5); `debug_mode(foo)` type_error(bool,foo). (swipl lines for the instantiation_error of an unbound atom come from PL_get_atom_ex / PL_get_bool_ex: check the kernel's `PL_get_atom_ex`, `PL_get_stdbool_ex` raise the same.)
`$debug_thread_class(Class, Bool, Matching, Set)` (swipl, main has class foo and debug mode false): (foo,true,A,B) -> A=1,B=1; again (foo,true,..) -> true, A and B stay UNBOUND (no change); (foo,false,A,B) -> 1,1; (nosuch,true,A,B) -> 0,0; (1,true,..) type_error(atom,1); (_,true,..) instantiation_error; (foo,_,..) instantiation_error; (foo,1,_,_) is TRUE in swipl (PL_get_stdbool_ex accepts 1): see the kernel's PL_get_stdbool_ex before pinning. `debug_reset_from_class` yes.
RISK: a true debug mode calls `debugmode` -> `printMessage`, which in the bare `_gd_ld()` database may fail (no print_message/2, streams): put the debug(true)/debug_mode(true)/$debug_thread_class(_, true, ...) rows into their OWN testset so one error does not hide the rest; the rows with class and debug false are safe (debugmode(false) on a mode already false only calls setPrologRunMode!).
Main's `ld` is the engine whose `thread_info` is the main record (`_gd_ld`); `_threads_db()` gives main + w7 + a reserved + an exited thread (none has thread_data except via alloc: check `i2.thread_data` before relying on it).
Also owed: mutant rows for task 3 (THR-A3.py or a THR-A5.py): `old` strings to count first; manifest rows exist.

## Not run (everything): fmt, check, the three term types, test_type_discipline (the ccall row count 3 and the `_thread_ld`/new manifest rows are unverified), pkgtest_way, JET/AllocCheck, the python-checked mutants against Julia.
## Unverified guesses in the new code
- `ld.thread_info === info` in `_thread_ld`; `sym_key(a::T)` on `PL_get_atom` results; `ccall((:pthread_getconcurrency, LIBC), ...)` resolves in libc.so.6 on glibc 2.39 (merged libpthread).
- `PL_get_bool_ex` returns Union{Nothing,Bool} and raises on error (pl-error.jl:752); `PL_compare` returns Int (pl-fli.jl:1938).
- `_query_gd(ld)` is used on an untyped `ld::PL_local_data` (no `{T}`) in `debug_thread_class`/`update_debug_mode_from_class`; if JET objects add `{T}`.
- Struct change (thread_state): the warm daemon restarts by itself.
