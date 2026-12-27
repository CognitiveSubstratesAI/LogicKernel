# ORIGINAL: S13GL1's mutant list: nonblockio.c set_close_on_exec, its call in allocSocket, nbio_wait.
# tools/mutants/S13GL1.py; KILL: test/library/test_s13gl1_wb.jl.
F = "packages/clib/nonblockio.jl"
TARGETS = ["test/library/test_s13gl1_wb.jl", "test/library/test_s13csock2_swipl.jl"]


def m(id, file, old, new, targets):
    return dict(id=id, file=file, old=old, new=new, targets=targets)


MUTANTS = [
    m("S13GL1-CE1 allocSocket leaves the descriptor inherited (test_s13gl1_wb.jl: FD_CLOEXEC)", F,
      "    set_close_on_exec(fd)\n", "", TARGETS),
    m("S13GL1-CE2 set_close_on_exec clears the flag (test_s13gl1_wb.jl: FD_CLOEXEC)", F,
      "(flags | FD_CLOEXEC)::Cint", "(flags & ~FD_CLOEXEC)::Cint", TARGETS),
    m("S13GL1-W1 nbio_wait answers -1 for a ready socket (test_s13gl1_wb.jl: nbio_wait == 0)", F,
      "wait_socket(ld, s) ? 0 : -1", "wait_socket(ld, s) ? -1 : 0", TARGETS),
]
