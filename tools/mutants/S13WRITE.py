# ORIGINAL: S13WRITE's mutant list — the repairs found by reading src/pl-write.jl against pl-write.c; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
T = "test/core_lang/test_s13write_wb.jl"
P = "src/pl-write.jl"
TARGETS = [T]


def m(id, old, new, targets=None):
    return dict(id=id, file=P, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13WRITE-R1 writeAtom calls the write hook of a released blob (KILL 'is written <Type>(freed)')",
      "        if blob_name_is_null(at.type, at.length, at.name) ", "        if false "),
    m("S13WRITE-R2 scanLiveBlobs takes a released blob (KILL 'is no candidate of blob(resolve)')",
      "                    !blob_name_is_null(btype, at.length, at.name) && ", "                    true && "),
]
