# ORIGINAL: S13GCLIFT2's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13GCLIFT2.py - the atom collector beside threads that run. NOT RUN (edit-only).
TARGETS = [
    "test/core_lang/test_s13t1_wb.jl",
    "test/core_lang/test_s13g1a_wb.jl",
    "test/core_lang/test_s13b1a_wb.jl",
    "test/thread/test_s13gct7_swipl.jl",
    "test/thread/test_s13gct12_wb.jl",
    "test/thread/test_queue_timeout_class_a_swipl.jl",
]
F = "src/pl-fli.jl"
P = "src/pl-thread.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('GCL2-M1 a thread in its exit hooks is not marked (KILL one attached to a thread that runs)', P,
      '                (info.status == PL_THREAD_RUNNING || info.in_exit_hooks)\n                tld = _acquire_ldata(ld, info)\n                if tld !== nothing\n                    lock(',
      '                info.status == PL_THREAD_RUNNING\n                tld = _acquire_ldata(ld, info)\n                if tld !== nothing\n                    lock('),
    m('GCL2-M2 the queues of created threads are not marked (KILL created and does not run)', F,
      '            markAtomsCreatedThreads(ld)                 # see DIVERGES (2)\n', ''),
    m('GCL2-M3 every queue counts as that of a created thread (KILL created and does not run: SUCCEEDED)', P,
      '        (info === nothing || info.status != PL_THREAD_CREATED) && continue\n',
      '        info === nothing && continue\n'),
    m('GCL2-M4 a message queued while a collection runs is not marked (KILL a message queued)', P,
      '    (@atomic ld.atoms.gc_active) && markAtomsRecord(ld, msgp.message::record{T})\n', ''),
]
