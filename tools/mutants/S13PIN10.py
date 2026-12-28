# ORIGINAL: S13PIN10's mutant list: no swipl-devel counterpart.
# Mutation battery of three things several threads use: a zipper's lock (src/pl-zip.jl), the lingering cells of a definition (src/pl-alloc.jl; the
# rest is STRUCTC.py) and the clause references of a supervisor (src/pl-supervisor.jl, src/pl-wrap.jl). Format: tools/mutate_drive.py's. Run once, in CI.
# NOT RUN: every KILL is an EXPECTATION read off the test rows, none observed.
# NOT LISTED: a fence left out, a compare-and-swap made a plain write (killed only when two threads meet: not certain).
Z = "src/pl-zip.jl"
SUP = "src/pl-supervisor.jl"
WRP = "src/pl-wrap.jl"
ZT = [
    "test/core_lang/test_zip_close_s13zipc.jl",
    "test/core_lang/test_zip1.jl",
    "test/core_lang/test_zip1_swipl.jl",
]
ST = [
    "test/core_lang/test_supgap1.jl",
    "test/core_lang/test_struct_c.jl",
    "test/core_lang/test_thr_t14_class_a_swipl.jl",
    "test/core_lang/test_wrap_swipl.jl",
]
TARGETS = ZT + ST
MUTANTS = [
    dict(id="S13PIN10-Z1 zown takes no lock (KILL `waits(z, t)` of the zacquire rows)", file=Z, targets=ZT,
         old="        sys_mutex_lock(z.lock)                      # simpleMutexLock(&z->lock)\n        z.owner = tid\n    end\n",
         new="        z.owner = tid\n    end\n"),
    dict(id="S13PIN10-Z2 zlock takes no lock (KILL `waits(z, t)` of the zlock rows)", file=Z, targets=ZT,
         old="        sys_mutex_lock(z.lock)                      # simpleMutexLock(&z->lock)\n        z.owner = tid\n        z.lock_count = 1\n",
         new="        z.owner = tid\n        z.lock_count = 1\n"),
    dict(id="S13PIN10-Z3 zdisown keeps the lock (KILL `done(c) && done(t)`)", file=Z, targets=ZT,
         old="        z.owner = 0\n        sys_mutex_unlock(z.lock)                    # simpleMutexUnlock(&z->lock)\n",
         new="        z.owner = 0\n"),
    dict(id="S13PIN10-Z4 zunlock keeps the lock (KILL `done(t) && (z.owner, z.lock_count) == (5, 1)`)", file=Z, targets=ZT,
         old="            sys_mutex_unlock(z.lock)                # simpleMutexUnlock(&z->lock)\n",
         new=""),
    dict(id="S13PIN10-S1 a replaced supervisor lingers without its clause references (KILL `supervisor_crefs(gd, one, c1) === t1`)", file=SUP, targets=ST,
         old="LINGER_FREE_CODES_PTR, supervisor_table(codes, crefs))",
         new="LINGER_FREE_CODES_PTR, supervisor_table(codes, ClauseRef{T}[]))"),
    dict(id="S13PIN10-S2 the lingering supervisors are not searched (KILL `supervisor_crefs(gd, one, c1) === t1`)", file=WRP, targets=ST,
         old="    table.codes === codes && return table\n    found = _lingering_supervisor_table(def, codes)\n",
         new="    table.codes === codes && return table\n    found = nothing\n"),
    dict(id="S13PIN10-S3 any lingering supervisor is the one asked for (KILL `supervisor_crefs(gd, one, c1) === t1`: c2 lingers before it)", file=WRP, targets=ST,
         old="object isa supervisor_table{ClauseRef{T}} && object.codes === codes && return object",
         new="object isa supervisor_table{ClauseRef{T}} && return object"),
    dict(id="S13PIN10-S4 unwrap lingers the wrapper without its clause (KILL `supervisor_crefs(gd, def, wcodes) === wtable`)", file=WRP, targets=ST,
         old="            freeSupervisor(gd, def, codes, true, nothing, crefs)\n",
         new="            freeSupervisor(gd, def, codes, true)\n"),
    dict(id="S13PIN10-S5 the installed supervisor's predecessor does not linger (KILL `supervisor_crefs(gd, one, c2) === t2`)", file=SUP, targets=ST,
         old="        freeSupervisor(gd, def, old, true, ld, oldrefs)\n",
         new="        freeSupervisor(def, old, true)\n"),
]
