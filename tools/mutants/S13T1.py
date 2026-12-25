# ORIGINAL: S13T1's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S13T1.py - the atom collector beside other threads. NOT RUN (edit-only).
# The rows of the hold of waiting threads went with it (S13GCLIFT2); the rows of the lifted form are in S13GCLIFT2.py.
TARGETS = [
    "test/core_lang/test_s13t1_wb.jl",
    "test/core_lang/test_s13g1a_wb.jl",
    "test/core_lang/test_s13b1a_wb.jl",
    "test/thread/test_s13gct7_swipl.jl",
    "test/thread/test_s13gct12_wb.jl",
    "test/thread/test_queue_timeout_class_a_swipl.jl",
]
F = "src/pl-fli.jl"


def m(i, file, old, new):
    return dict(id=i, file=file, targets=TARGETS, old=old, new=new)


MUTANTS = [
    m('S13T1-M2 the other threads are not marked (KILL stack)', F,
      '            forThreadLocalDataUnsuspended(ld, (e, _) -> markAtomsOnStacks(e), nothing)\n', ''),
    m('S13T1-M8 a second collector is let in (KILL one collector)', F,
      '    (@atomicreplace gd.atoms.gc_active false => true).success\n',
      '    (@atomicswap gd.atoms.gc_active = true) !== nothing\n'),
]
