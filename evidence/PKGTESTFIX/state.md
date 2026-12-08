# PKGTEST-FIX (audit D-1311 (6)), state 2026-12-08 — EDIT-ONLY, NOTHING RUN

Branch `wip/pkgtest-failclosed` (worktree ~/code/lk-pkgtest-fix, base origin/main 6ef672048). Local only, not pushed.

## The defect
`tools/pkgtest_way_load.jl` `pkgtest_way_load`: `Revise.stale_load(pkg; throw=true)` loads the module, registers it
(Base.register_root_module) and only THEN revises it (`queue_changed_files!`, `revise(; throw)`: the Revise
StaleCacheError of another process' rewritten cache, a failed evaluation, "Revise could not obtain the file list").
The catch answered `:normal` for EVERY throw, also those after the load: the old module stayed loaded and the caller's
`using` bound it. A guard that compares the wrong thing (the run was judged on a module that was never checked against
this checkout's source).

## Decision: really reload, in a fresh process (not a bare error)
Recommended and implemented: after a throw, if the package's root module IS loaded (`pkgtest_way_loaded`), run the
script again in a fresh process with LOGICKERNEL_PKGTEST_WAY_NO_STALE=1 and exit with its code — the same way out the
foreign-cache refusal already takes (shared helper `pkgtest_way_reexec`). Why not a bare error: the situation is
recoverable by construction (a fresh process builds this checkout's own cache) and an error turns a transient cache race
into a failed `check`/gate step, which the tool exists to avoid; the refusal path set the idiom. Why it cannot loop:
the child returns `:normal` on the first line (override), before any try. A throw BEFORE anything is loaded (no loadable
cache, Revise unavailable, package unidentified) still answers `:normal`: nothing is loaded, the caller's `using`
builds the cache.

## Changes
- tools/pkgtest_way_load.jl: new `pkgtest_way_loaded`, `pkgtest_way_reexec` (the old tail of the refusal path moved
  there, text unchanged: PkgDir2.py PD10/PD12/PD13/PD14 still match exactly once), the catch branch, docstring, header.
- test/test_gate_split.jl, testset "pkgtest_way: a cache from another checkout is refused..." : driver modes
  `revfail`, `revfailexit` (Revise.revise redefined to throw a StaleCacheError after stale_load loaded the module),
  `revnocache` (Revise.stale_load(::PkgId) redefined to throw before loading), `guardedmissing`; driver prints
  `NOSTALE <value>` (which process printed RESULT); `pd` returns failedafter / notpossible / nostale / nresults;
  section 6b (new checkout C; its source edited so stale_load has something to revise).
- tools/mutants/PkgFC.py: FC1-FC10, TARGETS = [test/test_gate_split.jl] (the only test that runs the loader for real).

## The mutant that restores the defect (FC1)
File tools/pkgtest_way_load.jl, the catch: replace `pkgtest_way_reexec(script, args)` (inside `if pkgtest_way_loaded(pkgname)`)
by `return :normal`. Expected failing assertions in test/test_gate_split.jl 6b: `@test r.nresults == 1 && r.nostale == "1"`
(the RESULT is printed by the parent, NOSTALE is empty), `@test r.kind == "normal" && r.marker == "C2"` (the old module
says marker C), and, for revfailexit, `@test r.code == 3 && ...` (the parent exits 0). FC2 (`if false`) fails the
`r.failedafter` assertion too.

## UNVERIFIED (never run; first things to read in the first run)
1. Core.eval(revise, :(revise(; throw::Bool=false) = ...)) really replaces Revise's method (Revise 3.17.1
   packagedef.jl:2042 `revise(; throw::Bool=false) = frozen(_revise; throw)`: same signature) and stale_load, called
   through `invokelatest`, calls the new one. If the throw does not happen, `r.failedafter` fails in 6b: then check
   `Base.invokelatest` world and that the edit made `queue_changed_files!` return true (source differs from cache).
2. `stale_load` of checkout C loads C's own cache (newest of any checkout: built by the `plain` run just before).
3. `showerror` text of StaleCacheError matches the `occursin` in 6b (types.jl:490 of Revise 3.17.1).
4. FC5 (`id === nothing || ...`) is killed only by `guardedmissing`; FC4 only by `revnocache`.

## QUEUED RUNS (warm slot; none run). From ~/code/lk-pkgtest-fix:
    tools/warm.sh fmt
    tools/warm.sh check
    tools/warm.sh file test/test_gate_split.jl          # the changed test file; (no term type: it builds none)
    tools/pkgtest_way.sh test/test_gate_split.jl        # Pkg.test-way, ONE at a time (~3 GB peak), before any gate push
    tools/mutate.sh run tools/mutants/PkgFC.py test/test_gate_split.jl     # every mutant must be KILLED
    tools/mutate.sh run tools/mutants/PkgDir2.py test/test_gate_split.jl   # regression: the old list must stay green

## RUN LOG (PKGTEST-FIX-RUN, 2026-12-08, agent a3ea418e7bec794fd) — updated as it goes
- warm daemon: started (cold precompile ~16 min in the fresh worktree), home/ built via warm.sh send.
- `warm.sh fmt`: "no changed .jl file" (it looks only at files differing from HEAD; the change was committed). `check` named
  test/test_gate_split.jl and tools/pkgtest_way_load.jl NOT Blue-formatted; formatted through the daemon (JuliaFormatter, same
  snippet fmt uses): commit 411652e11. `check` then PASS (611s; one earlier run hit the 1800s daemon timeout on seq=12,
  the daemon finished it late; rerun clean).
- `warm.sh file test/test_gate_split.jl` run 1: 884 pass, 1 FAIL (open point 3): the reason text assertion. Cause: the catch's
  `sprint(showerror, e)` ran in the caller's OLD world (Revise is loaded at run time), so Revise's showerror method was
  not seen and the raw struct `Revise.StaleCacheError(Base.PkgId(...))` was printed. A real defect of the new message (and of
  the older "not possible" one): fixed with `Base.invokelatest(sprint, showerror, e)` in both (cfb598c26). All other
  assertions of 6b passed on the first run: open points 1 (the Core.eval of Revise's revise really replaces it: failedafter,
  nresults == 1, marker C2), 2 (C's own cache). Run 2: 885/885 (8m36s).
- PkgFC.py: FC7/FC8 anchors moved with the formatter's line split; FC11 added (the old call without invokelatest).
- `tools/pkgtest_way.sh test/test_gate_split.jl`: exit 0, "passed the way Pkg.test runs it", peak 836 MiB (cap 3G, oom_kill 0).
- `mutate.sh run` (separate worktree): REFUSED at its daemon start (two other daemons: lk-cla-file's and mine; a third is
  refused). Worktree removed again. `mutate.sh run-in-tree tools/mutants/PkgFC.py test/test_gate_split.jl` on my own
  daemon: baseline exit 0, FC1 TIMEOUT (900 s limit MUTATE_LIMIT_S; the file run takes 8.6 min idle, up to 18 min under
  load: NOT a verdict, FC1 is neither killed nor survived), the driver's restart of the timed-out daemon left no daemon,
  FC2-FC11 INVALID(3) (no daemon), final baseline exit 3: the verdicts prove nothing. The tree was restored (git status
  clean, no sentinel).
- NOT RUN, BLOCKED: restarting my daemon needs LOGICKERNEL_WARM_SECOND=1 (lk-cla-file's daemon holds the first slice
  now); the auto-mode classifier denied that start. Open: PkgFC.py (all 11 mutants, with MUTATE_LIMIT_S=2400 so
  a loaded-box file run does not time out), PkgDir2.py (regression), lk_gate_evidence.sh.

## FINISH RUN (PKGTEST-FIX-FINISH, 2026-12-08) — updated as it goes
- own daemon started with LOGICKERNEL_WARM_SECOND=1 (unit logickernel-warm-82a976d3, beside lk-cla-file's first-slice daemon); accepted, exit 0.
- anchors: PkgFC.py 11 mutants, PkgDir2.py 20 mutants: every `old` occurs exactly once in HEAD's tree, old != new, TARGETS = [test/test_gate_split.jl] (exists).
- `tools/warm.sh check` run 1: FAIL only by TIMEOUT 1800 s at stage format_port_check (seq=28; cold daemon in a fresh start, box loaded; the daemon was still working, no code verdict). Run 2 (daemon warm): PASS (format Blue-clean, port_check clean 437 files, manifest 6900 entries, term scopes, meta files, inert guard, source greps) in 1574 s, exit 0. "Pkg.test-way run: no changed test file" (the change is committed; the earlier `tools/pkgtest_way.sh test/test_gate_split.jl` exit 0 stands, same code).
- No code or test change in this run, so `warm.sh file test/test_gate_split.jl` NOT re-run: the 885/885 run (8m36s) is of the same code (tip 84ccd65ad sources unchanged).
- NOT RUN here by decision (D-1311 (6) dispatcher): mutants PkgFC.py / PkgDir2.py (the dispatcher pushes mutants/PkgFC in CI).
