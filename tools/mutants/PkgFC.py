# ORIGINAL: PkgFC's mutant list — no swipl-devel counterpart.
# tools/mutants/PkgFC.py — the mutation battery of the fail-closed catch of the Pkg.test-way run's stale load (audit
# D-1311 (6), 2026-12-08): tools/pkgtest_way_load.jl used to answer `:normal` when `Revise.stale_load` threw AFTER the
# package was loaded (a `Revise.StaleCacheError`: another process rewrote the cache), with the OLD module still loaded
# and bound by the caller's `using`. Now that case runs the script again in a fresh process with
# LOGICKERNEL_PKGTEST_WAY_NO_STALE=1 and exits with its code, exactly as the refusal of another checkout's cache does;
# a throw BEFORE anything is loaded (no loadable cache, Revise unavailable) still answers `:normal`. Run ONCE, in CI
# (.github/workflows/mutation.yml; locally: tools/mutate.sh run). The format is tools/mutate_drive.py's: `id`, `file`,
# `old` (must occur EXACTLY once), `new`, optional `equivalent` and `targets`.
#
# Subject: a guard must be able to FAIL — FC1 is the old defect itself (the answer `:normal` with the old module loaded);
# the others are the ways the new branch is useless: it never runs, it runs for every failure (also when nothing is
# loaded), it runs nothing, it says nothing, or it compares the wrong thing (the package is "loaded" if it is known).
# TARGETS = EVERY test file that exercises the mutated code (D-0238): tools/pkgtest_way_load.jl runs for real only in
# test/test_gate_split.jl (the stub packages; section 6b of the pkgtest_way testset, modes revfail, revfailexit and
# revnocache of its driver).
#
# NOT listed on purpose: the child's override set to "" instead of "1" — the fresh process would take the same branch
# and start another one, forever (a fork loop in the mutant run; see PkgDir2.py).
TARGETS = ["test/test_gate_split.jl"]
T = TARGETS
L = "tools/pkgtest_way_load.jl"
MUTANTS = [
    # ── the verdict: is a module loaded after the throw? ──
    dict(id="FC1 the old defect: the throw after the load answers :normal (message printed, old module bound)", file=L, targets=T,
         old='''running again in a fresh process that loads normally"
            )
            pkgtest_way_reexec(script, args)''',
         new='''running again in a fresh process that loads normally"
            )
            return :normal'''),
    dict(id="FC2 the branch never runs (nothing counts as loaded)", file=L, targets=T,
         old='''        if pkgtest_way_loaded(pkgname)''',
         new='''        if false'''),
    dict(id="FC3 the branch runs for every failure (also when nothing is loaded)", file=L, targets=T,
         old='''        if pkgtest_way_loaded(pkgname)''',
         new='''        if true'''),
    dict(id="FC4 a package that is only KNOWN counts as loaded", file=L, targets=T,
         old='''    return id !== nothing && Base.root_module_exists(id)''',
         new='''    return id !== nothing'''),
    dict(id="FC5 an unknown package counts as loaded", file=L, targets=T,
         old='''    return id !== nothing && Base.root_module_exists(id)''',
         new='''    return id === nothing || Base.root_module_exists(id)'''),
    dict(id="FC6 the throw after the load runs nothing in a fresh process", file=L, targets=T,
         old='''running again in a fresh process that loads normally"
            )
            pkgtest_way_reexec(script, args)''',
         new='''running again in a fresh process that loads normally"
            )
            exit(0)'''),
    # ── the report ──
    dict(id="FC7 the throw after the load is not reported", file=L, targets=T,
         old='''"pkgtest-way: stale_load failed AFTER loading ", pkgname, " (",''',
         new='''"pkgtest-way: stale_load not possible (",'''),
    dict(id="FC8 the reason of the throw is not named", file=L, targets=T,
         old='''                Base.invokelatest(sprint, showerror, e),     # the world of the error's own showerror (Revise is loaded NOW)''',
         new='''                "?",'''),
    dict(id="FC11 the reason is shown in the caller's (older) world: Revise's showerror is not seen, the raw struct is printed", file=L, targets=T,
         old='''                Base.invokelatest(sprint, showerror, e),     # the world of the error's own showerror (Revise is loaded NOW)''',
         new='''                sprint(showerror, e),'''),
    # ── the shared fresh process (PkgDir2.py PD10-PD14 judge it on the refusal; here on the throw) ──
    dict(id="FC9 the fresh process's exit code is lost", file=L, targets=T,
         old='''    exit(run(ignorestatus(setenv(cmd, env))).exitcode)''',
         new='''    (run(ignorestatus(setenv(cmd, env))); exit(0))'''),
    dict(id="FC10 the fresh process gets no arguments", file=L, targets=T,
         old='''--startup-file=no $script $args`''',
         new='''--startup-file=no $script`'''),
]
