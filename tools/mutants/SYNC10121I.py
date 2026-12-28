# ORIGINAL: the mutant list of the local clause GC of the upstream sync 10.1.20 -> 10.1.21 (swipl-devel V10.1.21, pl-proc.c, pl-setup.c, pl-thread.c); the
# list itself is the kernel's own. tools/mutants/SYNC10121I.py: each id names the testset that kills it. NOTHING was run when this list was written.
# No row: sync_local_definitions and local_defs_mutex (a wait for another thread's walk), `created` of assertDefinition (another thread's retract), the
# status test of '$thread_local_clause_count'/3 and '$thread_local_predicate_size'/3 (a thread that ends meanwhile).
# Of the thread handles: the locks, the second look of create_thread_handle, the wait for `inheriting`.
TARGETS = [
    "test/core_lang/test_sync10121_handle.jl",
    "test/core_lang/test_thra23_swipl.jl",
    "test/core_lang/test_thr_t12_class_a_swipl.jl",
    "test/core_lang/test_sync10121_localcgc.jl",
    "test/core_lang/test_s13gct8_swipl.jl",
    "test/core_lang/test_cgc_consider_swipl.jl",
    "test/core_lang/test_erased_clauses_swipl.jl",
    "test/core_lang/test_proc6_swipl.jl",
    "test/thread/test_s13gct10_wb.jl",
]
P = 'src/pl-proc.jl'
S = 'src/pl-setup.jl'
T = 'src/pl-thread.jl'


def m(id, file, old, new):
    return dict(id=id, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('SYI-R1 every predicate is counted locally (KILL lc01)', P,
      'ld !== nothing && (def.flags & P_LOCALISED) != 0 && (def.flags & P_DIRTYREG) == 0', 'ld !== nothing && (def.flags & P_DIRTYREG) == 0'),
    m('SYI-R2 a registered definition is counted locally (KILL lc01)', P,
      '(def.flags & P_LOCALISED) != 0 && (def.flags & P_DIRTYREG) == 0', '(def.flags & P_LOCALISED) != 0'),
    m('SYI-R3 no first threshold (KILL lc01)', P, '        cl.threshold == 0 && (cl.threshold = LOCAL_CGC_MIN)\n', ''),
    m('SYI-R4 one clause is counted for all (KILL lc02)', P, '        cl.erased += n\n', '        cl.erased += 1\n'),
    m('SYI-R5 the signal comes one clause late (KILL lc02)', P, '        cl.erased >= cl.threshold && raiseSignal(', '        cl.erased > cl.threshold && raiseSignal('),
    m('SYI-D1 due without a threshold (KILL lc02)', P, '    ld.clauses_local.threshold != 0 && ld.clauses_local.erased', '    ld.clauses_local.erased'),
    m('SYI-W1 postponing does not double (KILL lc02)', P, 'ld.clauses_local.threshold = ld.clauses_local.erased * 2', 'ld.clauses_local.threshold = ld.clauses_local.erased'),
    m('SYI-M1 predicate references are not marked (KILL lc04)', P,
      '        local_add_access_gen(ddis, dref.predicate, dref.generation)\n', ''),
    m('SYI-L1 runs in a transaction (KILL lc05)', P, '    if ld.transaction.generation != 0 || cl.active\n', '    if cl.active\n'),
    m('SYI-L2 runs while it runs (KILL lc05)', P, '    if ld.transaction.generation != 0 || cl.active\n', '    if ld.transaction.generation != 0\n'),
    m('SYI-L3 takes a definition registered globally (KILL lc06)', P, '            (def.flags & (P_DIRTYREG | P_ERASED)) == 0 &&\n', ''),
    m('SYI-L4 takes the definition being walked (KILL lc04)', P, '            if def === walking\n', '            if false\n'),
    m('SYI-L5 what is left is not counted (KILL lc04)', P,
      '                left += Int(def.impl_clauses.erased_clauses)\n                live', '                live'),
    m('SYI-L6 the threshold may fall under the minimum (KILL lc03)', P, 'words ÷ LOCAL_CGC_SCAN_RATIO, LOCAL_CGC_MIN)', 'words ÷ LOCAL_CGC_SCAN_RATIO)'),
    m('SYI-L7 the reclaimed clauses are not counted (KILL lc03)', P, '    cl.reclaimed += removed\n', ''),
    m('SYI-G1 the global clause GC skips the local one (KILL lc06)', P, '    ld.clauses_local.erased != 0 && localClauseGC(gd, ld)   # SYNC', '    # SYNC'),
    m('SYI-G2 a clause erased at the start generation is kept (KILL lc10)', P, '    if erased > start\n', '    if erased >= start\n'),
    m('SYI-C1 a critical section leaves the signal alone (KILL lc07)', S, '            criticalClauseGC(ld)\n', '            nothing\n'),
    m('SYI-C2 a listener does not postpone it (KILL lc08)', S,
      'event_location{T}(PLEV_ERASED_CLAUSE, nothing)) !== nothing', 'event_location{T}(PLEV_ERASED_CLAUSE, nothing)) === missing'),
    m('SYI-C3 the signal is cleared with dirty predicates (KILL lc07)', S, '    if gcByGCThread(ld) || ndirty == 0\n', '    if true\n'),
    m('SYI-C4 the signal is never cleared (KILL lc07)', S, '    if gcByGCThread(ld) || ndirty == 0\n', '    if gcByGCThread(ld)\n'),
    m('SYI-H1 the handler ignores the gc thread (KILL lc09)', S,
      '    if gcByGCThread(ld)\n        localClauseGCDue(ld) && gcCodeLevel(gd.modules.gc_sync) != GC_CODE_FALSE &&\n            localClauseGC(gd, ld)\n', '    if false\n        localClauseGCDue(ld) && gcCodeLevel(gd.modules.gc_sync) != GC_CODE_FALSE &&\n            localClauseGC(gd, ld)\n'),
    m('SYI-H2 the handler does not ask whether it is due (KILL lc09)', S,
      '        localClauseGCDue(ld) && gcCodeLevel(gd.modules.gc_sync) != GC_CODE_FALSE &&\n            localClauseGC(gd, ld)\n', '        localClauseGC(gd, ld)\n'),
    m('SYI-T1 gcByGCThread does not ask whether one runs (KILL lc09)', T, ' && !gd.bootsession && gc_running(gd) > 0\n', ' && !gd.bootsession\n'),
    m('SYI-K1 the keys are swapped (KILL lc11)', P, '    elseif key == "collections"\n        cl.collections\n', '    elseif key == "collections"\n        cl.reclaimed\n'),
    m('SYI-E1 a second caller gets the handle unregistered (KILL ha01)', T,
      '    registerAtomIfLive(gd.atoms, symbol) && return th\n', '    return th\n'),
    m('SYI-E2 a detached thread holds no registration (KILL ha02)', T,
      '                PL_register_atom(gd.atoms, w)       # see free_thread_info()\n', '        nothing\n'),
    m('SYI-E3 a freed thread gets a handle (KILL ha03)', T, 'info.status == PL_THREAD_UNUSED ||\n            (!owner', '        (!owner'),
    m('SYI-E4 unify_thread_id keeps the registration (KILL ha01)', T,
      '        PL_unregister_atom(_query_gd(ld).atoms, blob_handle(th.symbol::T), ld)  # see', '        # see'),
    m('SYI-E5 a second discarded handle is queued too (KILL ha04)', T, '        if info.discarded !== nothing               # a re-created', '        if false               # a re-created'),
    # alone on the file of r07: with all of TARGETS the run was cut at the job limit
    dict(id='SYI-X1 a thread that ends keeps its mutexes (KILL THR-T12 r07)', file=T, targets=['test/core_lang/test_thr_t12_class_a_swipl.jl'],
         old='            unlock_mutexes_of_thread(ld)\n', new='            nothing\n'),
    m('SYI-X2 inherit_from a thread that ended is accepted (KILL ha05)', T,
      '                elseif oinfo.status == PL_THREAD_RUNNING\n                    found', '                else\n                    found'),
]
