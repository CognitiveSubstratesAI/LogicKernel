"""Mutants of S13UPFIX2 (the rest of upstream's fixes after V11.1.2 adopted on the 11.1.0 line)."""

UF = "test/core_lang/test_s13upfix.jl"
GE = "test/core_lang/test_s13tgtm_gengc_wb.jl"
AP = "test/core_lang/test_s13r1110l_argp_wb.jl"
TARGETS = [UF, GE, AP]

MUTANTS = [
    dict(id="S13UPFIX2-M1 I_EXITFACT keeps the head's ARGP while the tracer runs (KILL: the saved pointer is the top of the local stack)",
         file="src/pl-wam.jl", targets=[AP],
         old="        ARGP = argp_t{T}(ARGP_SLOT, argFrameP(ld.lTop, 0), ph)      # ARGP = argFrameP(lTop, 0)\n        if ld.debugstatus_debugging",
         new="        if ld.debugstatus_debugging"),
    dict(id="S13UPFIX2-M2 mode/1 after the clauses keeps the indexes and the supervisor (KILL: mode_change)",
         file="src/pl-proc.jl", targets=[UF],
         old="                unbound_changed = true\n",
         new="                unbound_changed = false\n"),
    dict(id="S13UPFIX2-M3 a retract leaves the deep indexes of a dynamic predicate as they are (KILL: retract_deep)",
         file="src/pl-index.jl", targets=[UF],
         old="        (agenda === nothing || isempty(agenda)) && break\n",
         new="        break\n"),
    dict(id="S13UPFIX2-M4 a minor GC appends the roots to the remembered set",
         file="src/pl-gcdriver.jl", targets=[UF],
         old="        keep && gen_forget(ld)\n",
         new="",
         equivalent="the set then also holds old cells that point young no longer; gen_compact_remembered, called after the loop, when the set is "
                    "full and before a minor GC (src/pl-gcdriver.jl), leaves one entry a cell: an extra root is visited, none is missed"),
    dict(id="S13UPFIX2-M10 the remembered set keeps its duplicates (KILL: the array does not grow)",
         file="src/pl-gcdriver.jl", targets=[GE],
         old="    r = ld.gc.remembered\n    n = r.count\n\n    if n > 1\n",
         new="    r = ld.gc.remembered\n    n = r.count\n\n    if false\n"),
    dict(id="S13UPFIX2-M5 the delay of a non-ground moded answer has no skeleton (KILL: wfs_moded_residual)",
         file="src/pl-tabling.jl", targets=[UF],
         old="        if skeleton != 0 && !is_ground_trie_node(tr, nid)",
         new="        if skeleton == -1 && !is_ground_trie_node(tr, nid)"),
    dict(id="S13UPFIX2-M6 a deleted non-ground delay counts as a term of the condition (KILL: wfs_deleted_nonground)",
         file="src/pl-tabling.jl", targets=[UF],
         old="            d.answer == DA_NONGROUND && (arity -= 1)    # SYNC: 11.1.3 419e3c077\n",
         new=""),
    dict(id="S13UPFIX2-M7 an autoloader's exception caches the predicate as undefined (KILL: retry_after_autoload_exception)",
         file="src/pl-proc.jl", targets=[UF],
         old="            if answer === nothing && ld.exception_term != 0\n",
         new="            if answer === nothing && ld.exception_term != 0 && false\n"),
    dict(id="S13UPFIX2-M8 a detached thread's exception is not recorded (KILL: detached_exception_status)",
         file="src/pl-thread.jl", targets=[UF],
         old="                info.return_value = PL_record(ld, ex)\n                info.status = PL_THREAD_EXCEPTION\n",
         new="                info.return_value = info.detached ? nothing : PL_record(ld, ex)\n                info.status = PL_THREAD_EXCEPTION\n"),
    dict(id="S13UPFIX2-M9 the debug choice point raises the determinism error itself (KILL: det_fail_idx_warning)",
         file="src/pl-wam.jl", targets=[UF],
         old="    # SYNC: 11.1.3 fe3dcb15f: if FR is det or SSU,",
         new="    (ld.frames[FR].flags & (FR_SSU_DET | FR_DET | FR_DETGUARD)) != 0 && db_c.frame == FR && ssu_or_det_failed(ld, FR)\n    # SYNC: 11.1.3 fe3dcb15f: if FR is det or SSU,"),
]
