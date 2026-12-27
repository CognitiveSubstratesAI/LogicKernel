# ORIGINAL: S13WRITE4's mutant list — writeAtom's blob branch and the functions compared with pl-write.c, pl-fmt.c; no swipl-devel counterpart.
# NOTHING here has run on the kernel: each KILL names the testset expected to kill it.
T = "test/core_lang/test_s13write4_wb.jl"
D = "test/core_text/test_blob_dead_swipl.jl"
C = "test/core_text/test_write_class_a_swipl.jl"
P = "src/pl-write.jl"
TARGETS = [T, D, C]


def m(id, old, new, targets=None, file=P):
    return dict(id=id, file=file, old=old, new=new, targets=targets or [T])


MUTANTS = [
    m("S13WRITE4-A1 the zipper has no write hook (KILL 'a zipper is written')",
      "    nothing,\n    write_zipper,\n    acquire_zipper,\n", "    nothing,\n    nothing,\n    acquire_zipper,\n", file="src/pl-zip.jl"),
    m("S13WRITE4-A2 a blob of a type without a hook is a candidate of blob(resolve) (KILL the bd_nohook rows)",
      "btype !== ATOM_TYPE_INVALID && hook !== nothing &&", "btype !== ATOM_TYPE_INVALID &&", [D]),
]
