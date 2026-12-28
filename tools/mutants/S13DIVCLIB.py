# ORIGINAL: S13DIVCLIB's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVCLIB.py — the mutation battery of S13DIVCLIB (packages/clib against the C at the pin).
# Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T_PROC = ["test/library/test_s13cproc_swipl.jl"]
T_SOCK = ["test/library/test_s13gl1_wb.jl", "test/library/test_s13csock2_swipl.jl"]
TARGETS = T_PROC + T_SOCK
P = "packages/clib/process.jl"
N = "packages/clib/nonblockio.jl"

MUTANTS = [
    dict(id="DC-P1 a start that fails in exec raises in the parent", file=P, targets=T_PROC,
         old="    if method != PCREATE_SPAWN && rc != 0 && rc != ENOMEM && rc != EAGAIN ", new="    if false "),
    dict(id="DC-P2 the reason of a failed chdir is not looked for", file=P, targets=T_PROC,
         old="_PROC_X_OK) == 0 ||\n            return Int(Libc.errno())", new="_PROC_X_OK) == 0 ||\n            return 0"),
    dict(id="DC-P3 a file passes for a directory", file=P, targets=T_PROC,
         old="flags = _PROC_O_PATH | _PROC_O_DIRECTORY | _PROC_O_CLOEXEC", new="flags = _PROC_O_PATH | _PROC_O_CLOEXEC"),
    dict(id="DC-P4 a rebound user stream is not the child's", file=P, targets=T_PROC,
         old="        if fd >= 0 && fd != n\n", new="        if false\n"),
    dict(id="DC-P5 the halt ends no child", file=P, targets=T_PROC,
         old="    info.detached || register_process(_query_gd(ld), pid)\n", new=""),
    dict(id="DC-P6 a detached child ends with the database", file=P, targets=T_PROC,
         old="    info.detached || register_process(_query_gd(ld), pid)\n", new="    register_process(_query_gd(ld), pid)\n"),
    dict(id="DC-P7 a child waited for stays in the list", file=P, targets=T_PROC,
         old="        deleteat!(processes, i)\n", new=""),
    dict(id="DC-N1 a blocking socket does not dispatch", file=N, targets=T_SOCK,
         old="        in === nothing || return PL_dispatch(gd, ld, in, PL_DISPATCH_WAIT)\n", new=""),
    dict(id="DC-N2 dispatch(false) still dispatches", file=N, targets=T_SOCK,
         old="    if ((@atomic s.flags) & PLSOCK_DISPATCH) != 0\n        gd = ", new="    if true\n        gd = "),
    dict(id="DC-N3 a closed socket can be waited for", file=N, targets=T_SOCK,
         old="    VALID_SOCKET(s) || return -1\n    return wait_socket(ld, s) ? 0 : -1\n", new="    return wait_socket(ld, s) ? 0 : -1\n"),
]
