# ORIGINAL: the mutant list of S13GCT10/S13GCT11 (the scan lock, the lock order of the clause GC signal, the copied database without a
# collector, the halt with a collection requested or running) — LK-ONLY.
# Format: tools/mutate_drive.py's `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. Written, not run.
TH = "src/pl-thread.jl"
PR = "src/pl-proc.jl"
GT = "src/gd_template.jl"
WB = "test/thread/test_s13gct10_wb.jl"
T6 = "test/core_lang/test_s13gct6_swipl.jl"
T7 = "test/thread/test_s13gct7_swipl.jl"
TA = "test/core_lang/test_thr_a15_swipl.jl"
TB = "test/core_lang/test_thr_a18_swipl.jl"
TC = "test/core_lang/test_cgc_consider_swipl.jl"
TG = "test/db/test_gd_template.jl"
TARGETS = [WB, T6, T7, TA, TB, TC, TG]


def m(i, file, targets, old, new):
    return dict(id="S13GCT10-" + i, file=file, targets=targets, old=old, new=new)


SCAN = """                    lock(tld.scan_lock)                     # simpleMutexLock(&ld->thread.scan_lock)
                    try
                        func(tld, ctx)
                    finally
                        unlock(tld.scan_lock)
                    end
"""

MUTANTS = [
    m("M1 the scan does not take the engine's scan lock (KILL w01)", TH, [WB, T6, TA], SCAN, "                    func(tld, ctx)\n"),
    m("M2 the scan passes over every other engine (KILL w01)", TH, [WB, T6, TA], "        if i != me\n            info = ts.infos[i]\n            if info !== nothing &&\n                (info.status == PL_THREAD_RUNNING || info.in_exit_hooks)\n", "        if i == me\n            info = ts.infos[i]\n            if info !== nothing &&\n                (info.status == PL_THREAD_RUNNING || info.in_exit_hooks)\n"),
    m("M3 the signal comes before L_TABLE is taken (KILL w02)", PR, [WB, TC], "        ddi = ddi_new(def)\n        PL_LOCK(gd, L_TABLE)\n", "        ddi = ddi_new(def)\n        ld === nothing || signalGCThread(ld, SIG_CLAUSE_GC)\n        PL_LOCK(gd, L_TABLE)\n"),
    m("M4 the signal is given while L_TABLE is held (KILL w02, the gc_mutex row)", PR, [WB, TC], "                set(def, P_DIRTYREG)\n                ATOMIC_ADD(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))\n", "                set(def, P_DIRTYREG)\n                ATOMIC_ADD(gd, Val(:clauses_dirty), Int(def.impl_clauses.number_of_clauses))\n                ld === nothing || signalGCThread(ld, SIG_CLAUSE_GC)\n"),
    m("M5 a retract registers before L_PREDICATE is taken (KILL w02)", PR, [WB, TC], "    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1673-1687)\n", "    registerDirtyDefinition!(gd, ld, def)\n    PL_LOCK(gd, L_PREDICATE)                            # LOCKDEF(def) (pl-proc.c:1673-1687)\n"),
    m("M6 no collection is asked for (KILL w02)", PR, [WB, TC], "        considerClauseGC!(gd, ld)\n        signalGCThread(ld, SIG_CLAUSE_GC)\n", "        considerClauseGC!(gd, ld)\n        nothing\n"),
    m("M7 the copy takes over GC_id (KILL w04, w06)", GT, [WB, TG], "        elseif !(f in (:gc_id, :gc_starting, :gc_initialized, :gc_requests))\n", "        elseif !(f in (:gc_starting, :gc_initialized, :gc_requests))\n"),
    m("M8 the copy takes over a start under way (KILL w04, w06)", GT, [WB, TG], "        elseif !(f in (:gc_id, :gc_starting, :gc_initialized, :gc_requests))\n", "        elseif !(f in (:gc_id, :gc_initialized, :gc_requests))\n"),
    m("M9 the copy takes over the requests (KILL w04)", GT, [WB, TG], "        elseif !(f in (:gc_id, :gc_starting, :gc_initialized, :gc_requests))\n", "        elseif !(f in (:gc_id, :gc_starting, :gc_initialized))\n"),
    m("M10 the copy says its mutex was made (KILL w04, w06)", GT, [WB, TG], "        elseif !(f in (:gc_id, :gc_starting, :gc_initialized, :gc_requests))\n", "        elseif !(f in (:gc_id, :gc_starting, :gc_requests))\n"),
    m("M11 the copy keeps the alias gc (KILL w04, w06)", GT, [WB, TG], "            tid == stand.pl_tid && delete!(y.thread_table, k)\n", "            nothing\n"),
    m("M12 the copy's slot keeps the stand-in (KILL w04, w06)", GT, [WB, TG], "        y.infos[stand.pl_tid] = nothing\n", ""),
    m("M13 the handle keeps the stand-in (KILL w04)", GT, [WB, TG], "            h.info === stand && (h.info = nothing)\n", "            nothing\n"),
    m("M14 highest_id is not lowered (KILL w04, w06)", GT, [WB, TG], "        y.highest_id -= 1\n", "        break\n"),
    m("M15 an ended collector is not recognised (KILL w04 ended)", GT, [WB, TG], "    (info.pl_tid == ts.gc_id || info.cancel === cancelGCThread) && return true\n", "    info.pl_tid == ts.gc_id && return true\n"),
    m("M16 a collector that starts is not recognised (KILL w04 starting)", GT, [WB, TG], "    return ts.gc_starting && alias !== nothing && sym_text(alias::T) == \"gc\"\n", "    return false\n"),
    m("M17 every thread with the alias gc is a collector (KILL w05)", GT, [WB, TG], "    return ts.gc_starting && alias !== nothing && sym_text(alias::T) == \"gc\"\n", "    return alias !== nothing && sym_text(alias::T) == \"gc\"\n"),
    m("M18 the collector does not count as ended (KILL w04 running, starting)", GT, [WB, TG], "            y.statistics_threads_finished += 1\n", "            nothing\n"),
    m("M19 a collector that gave its local data back counts twice (KILL w04 ended)", GT, [WB, TG], "        if info !== nothing && _is_collector(ts, info) && info.thread_data !== nothing\n", "        if info !== nothing && _is_collector(ts, info)\n"),
    m("M20 the copy says a clause GC runs (KILL w04)", GT, [WB, TG], "clauses_cgc_time=0.0, clauses_cgc_active=false,\n", "clauses_cgc_time=0.0, clauses_cgc_active=true,\n"),
    m("M21 the local data that awaits its free is copied (KILL w04)", GT, [WB, TG], "            f in (:ld_free_list, :host_engines) && continue\n", "            f === :host_engines && continue\n"),
    m("M22 `$gc_clear` takes the stop request back too (KILL w08)", TH, [WB, T7, TB], "        ts.gc_requests &= ~mask\n", "        ts.gc_requests = 0\n"),
    m("M23 the cancel function sends no request (KILL w07, w08)", TH, [WB, T7, TB], "    signalGCThreadCond(gd, tid, SIG_PLABORT)\n    return PL_THREAD_CANCEL_MUST_JOIN\n", "    return PL_THREAD_CANCEL_MUST_JOIN\n"),
]
