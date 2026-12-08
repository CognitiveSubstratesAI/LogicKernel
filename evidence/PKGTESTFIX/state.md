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
