# ORIGINAL: S13CLGCHOST's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13CLGCHOST.py - the clause collector and the engines the host made. NOT RUN (edit-only).
# TARGETS: `pl_garbage_collect_clauses!` runs in many files, but only these have a second engine beside the collector.
# NOT LISTED, equivalent: without `visited && continue` an engine is marked twice, and `ddi_add_access_gen!` records a generation once;
# without `eld === ld` the caller is marked twice, the same.
TARGETS = [
    "test/core_lang/test_s13clgchost_wb.jl",
    "test/core_lang/test_s13gct6_swipl.jl",
    "test/core_lang/test_s13gct8_swipl.jl",
    "test/core_lang/test_cgc_consider_swipl.jl",
    "test/core_lang/test_thr_a15_swipl.jl",
]
P = "src/pl-thread.jl"
Q = "src/pl-proc.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('CLH-M1 the host engines are not marked (KILL a predicate reference; an open query; a transaction)', Q,
      '            markPredicatesHostEngines(gd, ld, tr_starts)    # DIVERGES: the engines no thread record names (see there)\n', ''),
    m('CLH-M2 an engine that has ended is marked (KILL an engine that has ended holds nothing)', P,
      '        (eld === ld || (@atomic eld.magic) != LD_MAGIC) && continue\n',
      '        eld === ld && continue\n'),
    m("CLH-M3 every engine of another's running record counts as visited (KILL an engine with a record of its own)", P,
      '            info.thread_data === eld && info !== ld.thread_info &&\n',
      '            info !== ld.thread_info &&\n'),
    m("CLH-M4 the engine the caller's record names counts as visited (KILL the shared record names the second engine)", P,
      '            info.thread_data === eld && info !== ld.thread_info &&\n',
      '            info.thread_data === eld &&\n'),
    m('CLH-M5 only the predicate references are marked (KILL an open query; a transaction; erased_skipped)', P,
      '            markPredicatesInEnvironments!(eld, gd, tr_starts)\n',
      '            markAccessedPredicates!(eld, gd)\n'),
    m('CLH-M6 the scan lock is not taken (KILL the collector waits)', P,
      '        lock(eld.scan_lock)                                 # simpleMutexLock(&ld->thread.scan_lock)\n        try\n            markPredicatesInEnvironments!(eld, gd, tr_starts)\n        finally\n            unlock(eld.scan_lock)\n        end\n',
      '        markPredicatesInEnvironments!(eld, gd, tr_starts)\n'),
    m('CLH-M7 cgc_thread_stats: the host engines are not counted (KILL the second engine)', P,
      'for eld in _host_engines(gd)                    # DIVERGES (3)', 'for eld in empty(_host_engines(gd))'),
    m('CLH-M8 cgc_thread_stats: an engine a record counted is counted again (KILL want)', P,
      'counted && continue                         # by the loop over the records', 'counted = false'),
    m('CLH-M9 cgc_thread_stats: the caller of an unnamed record is counted twice (KILL want)', P,
      'info.thread_data === eld || (info.thread_data === nothing && eld === ld)', 'info.thread_data === eld'),
    m('CLH-M10 cgc_thread_stats: the skipped clauses of a host engine are not added (KILL e0 + 5)', P,
      '                stats.erased_skipped += eld.clauses_erased_skipped\n', ''),
    m('CLH-M11 cgc_thread_stats: the host engine is read without its scan lock (KILL the counter waits)', P,
      '        lock(eld.scan_lock)\n        try\n            size = _used_stack(eld, :local)\n            if size > 0\n                stats.local_size += size\n                stats.threads += 1\n                stats.erased_skipped += eld.clauses_erased_skipped\n            end\n        finally\n            unlock(eld.scan_lock)\n        end\n',
      '        try\n            size = _used_stack(eld, :local)\n            if size > 0\n                stats.local_size += size\n                stats.threads += 1\n                stats.erased_skipped += eld.clauses_erased_skipped\n            end\n        finally\n            nothing\n        end\n'),
]
