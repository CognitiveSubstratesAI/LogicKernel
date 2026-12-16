# PROF1 table: the 12 gap names of src/pl-prof.c (swipl-devel 18168e629eab)

`SCRATCH=~/backups/lk-reports/gapscan python3 -I ~/code/lk-lane-next1/evidence/NEXT9/gapscan.py gaps src/pl-prof.c` listed
(name:line at the pin): invariant_tsc:111 check_thread_cycles:243 callTimer:664 stopItimer:701 sig_profile:736 stopItimer:800
free_relatives:1118 prof_release_def:1345 prof_clear_environments:1444 prof_clear_choicepoints:1465 prof_clear_stacks:1474 node_name:1622.
Dedup: `git grep -nw` over HEAD (wip/read1, 5b2cd5aea): only comments of src/pl-prof.jl (file-wide 3 and 5, the DIVERGES lines of
freeProfileNode and resetProfiler); the gapscan identifier set covers every ref (a definition or a `# PORT:` marker nowhere). The
refs wip/stacka and wip/sl1r2 carry d86bbc0e5 (a comment-only note 6 on three of the names); the same text is in this branch.

The rest of pl-prof.c is already in src/pl-prof.jl (call-node accounting, sumProfile, the `$prof_*` predicates, profiler/2,
`$profile`/4, the charge functions): the gap names are what is left, and every one is platform, memory or debug code except
`sig_profile`.

| C function | file:line | decision | replacement / reason |
|---|---|---|---|
| sig_profile | pl-prof.c:736 | PORT (in-thread half) | `sig_profile(ld, sig)` in src/pl-prof.jl: while `ld.profile.active != PROF_INACTIVE` it ticks `profile!(ld, thread_prof_ticks(ld))` (the clock is the named refusal). The `pthread_kill` forwarding to `GD->profile.thread` is dropped (file-wide 2: one engine, no signals); `GD->profile.thread` is non-NULL exactly while `activateProfiler` made `active` non-zero, so `WITH_LD_IF_PROFILING()` is that test. |
| callTimer | pl-prof.c:664 | no-twin-platform | inside `#ifdef __WINDOWS__` (the `timeSetEvent` callback); body = the tick of `sig_profile`, which is ported |
| check_thread_cycles | pl-prof.c:243 | no-twin-platform | `#ifdef __WINDOWS__` (QueryThreadCycleTime calibration); the Linux pin never compiles it |
| stopItimer (Windows) | pl-prof.c:701 | no-twin-platform | `#ifdef __WINDOWS__`: `timeKillEvent` on the MM timer |
| stopItimer (POSIX) | pl-prof.c:800 | no-twin-platform | `setitimer(itimer, 0)`; the static `itimer` is set only by `startProfiler`, which is refused, so `itimer != -1` never holds and the body is empty; `stopProfiler`'s refusal covers its one call |
| invariant_tsc | pl-prof.c:111 | no-twin-platform | `PROF_CLOCK_TSC` x86 CPUID leaf 0x80000007; Julia has no CPUID; its readers (activateProfiler, prof_clock) are refusals |
| prof_clear_environments | pl-prof.c:1444 | no-twin (frames) | walks `fr->parent` setting `FR_MARKED` and clearing `fr->prof_node`; the kernel's frames carry no `prof_node` (file-wide 3); `LD->gc._local_frames` is not kept |
| prof_clear_choicepoints | pl-prof.c:1465 | no-twin (frames) | same walk over `ch->parent`; `LD->gc._choice_count` is not kept |
| prof_clear_stacks | pl-prof.c:1474 | no-twin (frames) | the loop over query frames (`qf->saved_environment`, `saved_bfr`) around the two above; `resetProfiler` has the DIVERGES |
| free_relatives | pl-prof.c:1118 | PORTED (third piece) | `free_relatives(refs)` empties the Vector chain, called after the unifications of `$prof_procedure_data`/8 as C does (file-wide 5; supersedes the first reading) |
| prof_release_def | pl-prof.c:1345 | PORTED (third piece) | `prof_release_def(gd, ld, def)` = `releaseModule` of the definition's module; `profCall` now takes the reference (`acquireModulePtr`, :1731) and `freeProfileNode` gives it back for each child (:1925); `acquireModulePtr`/`releaseModule` were ported in pl-modul.jl after the first reading (supersedes it) |
| node_name | pl-prof.c:1622 | no-twin (debug) | `#ifdef O_DEBUG` only, for `DEBUG(MSG_PROF_CALL, ..)` lines; the build has no O_DEBUG (note 6) |

Observable from Prolog: none of the twelve. swipl 10.1.20 cannot answer the rows of `sig_profile`/`profile`, so
test/core_lang/test_prof1_swipl.jl is hand-written from the C (its header says so); the Prolog-visible profiler state is
test_prof_swipl.jl's .out.
