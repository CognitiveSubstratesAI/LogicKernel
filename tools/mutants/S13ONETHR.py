# ORIGINAL: S13ONETHR's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13ONETHR.py - the locks of the C that "one thread" had left out. NOT RUN (edit-only).
TB = "test/core_lang/test_s13onethr_wb.jl"
TT = [TB]
TARGETS = [TB, "test/core_lang/test_functor_table.jl"]
F = "src/pl-funct.jl"
EV = "src/pl-event.jl"
TE = [TB, "test/core_lang/test_proc6_swipl.jl", "test/core_lang/test_struct_d.jl", "test/core_lang/test_s13defld_wb.jl"]
OS = "src/os/pl-os.jl"
TO = [TB, "test/files/test_tmp_files_swipl.jl"]


def m(i, file, old, new, targets):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m('OT-F1 isCurrentFunctor misses without looking again under the lock (KILL: the absent one waits)', F,
      '    f === nothing || return f.functor\n    lock(functors.lock)', '    return f === nothing ? UInt64(0) : f.functor\n    lock(functors.lock)', TARGETS),
    m('OT-F2 the fast walk of lookupFunctorDef finds nothing (KILL: an existing functor does not wait)', F,
      'FUNCTOR_IS_VALID(f.flags) && return f\n', 'false && return f\n', TARGETS),
    m('OT-T1 transaction/3 does not take its mutex (KILL: the constraint does not own it)', "src/pl-transaction.jl",
      '                    rc = PL_mutex_lock(ld, mutex)\n                    locked = rc\n', '', TT),
    m('OT-T2 the committed transaction keeps the mutex (KILL: count stays 1)', "src/pl-transaction.jl",
      'transaction_commit(gd, ld)\n                locked && PL_mutex_unlock(ld, mutex::pl_mutex{T})\n', 'transaction_commit(gd, ld)\n', TT),
    m('OT-P1 pop_prolog_flag/1 walks the table without L_PLFLAG (KILL: it does not wait)', "src/os/pl-prologflag.jl",
      'locked = PL_LOCK_unheld(gd, L_PLFLAG)\n    try\n        f, tab = _local_or_global_flag(gd, ld, w)\n        if f === nothing || f.pushed',
      'locked = false\n    try\n        f, tab = _local_or_global_flag(gd, ld, w)\n        if f === nothing || f.pushed', TT),
    m('OT-O1 TemporaryFile enters the name without L_OS (KILL: it does not wait)', OS,
      '        PL_LOCK(gd, L_OS)\n        try\n            gd.os_tmp_files[temp] = kind            # addNewHTable(GD->os.tmp_files, tname, kind)\n        finally\n            PL_UNLOCK(gd, L_OS)\n        end\n',
      '        gd.os_tmp_files[temp] = kind\n', TO),
    m('OT-O2 DeleteTemporaryFile removes a file that is not in the registry (KILL: true the second time)', OS,
      'return kind != 0 && free_tmp_name(name, kind)', 'return free_tmp_name(name, TMP_FILE)', TO),
    m('OT-O3 RemoveTemporaryFiles leaves the registry (KILL: not empty)', OS,
      '        empty!(gd.os_tmp_files)\n        taken\n', '        taken\n', TO),
    m('OT-E1 get_event_list! makes the list without L_EVHOOK (KILL: it does not wait)', EV,
      '    PL_LOCK(gd, L_EVHOOK)\n    try\n        l = event_list_at', '    try\n        l = event_list_at', [TB]),
    m('OT-E2 link_event changes the list without its lock (KILL: it does not wait)', EV,
      '    @lock list.lock begin                       # LOCK_LIST(list)\n        if last', '    begin\n        if last', TE),
    m('OT-E3 call_event_list walks without the lock (KILL: it does not wait)', EV,
      '        @lock list.lock begin                   # LOCK_LIST(list), held over the calls', '        begin', TE),
    m('OT-S1 setRandom adds 1 whatever the thread is (KILL: the draws of thread 5)', OS,
      '    seed += PL_thread_self() % UInt32', '    seed += UInt32(1)', [TB]),
]

# Every file a mutant above names is run by the baseline (the target rule of tools/mutate_ci.py).
TARGETS = TARGETS + [
    "test/files/test_tmp_files_swipl.jl",
    "test/core_lang/test_proc6_swipl.jl",
    "test/core_lang/test_struct_d.jl",
    "test/core_lang/test_s13defld_wb.jl",
]
