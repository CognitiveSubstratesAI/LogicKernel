# ORIGINAL: S13DIVCLIB3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVCLIB3.py — the mutation battery of S13DIVCLIB3 (packages/archive and packages/clib against the C, third
# part). Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T_AR = ["test/library/test_s13arch_swipl.jl"]
T_AW = ["test/library/test_s13atref2_wb.jl"]
T_SK = ["test/library/test_s13csock2_swipl.jl"]
T_TS = ["test/library/test_s13clibc3_tipc_stream.jl"]
T_NB = ["test/library/test_s13rest1_wb.jl"]
TARGETS = T_AR + T_AW + T_SK + T_TS + T_NB
A = "packages/archive/archive4pl.jl"
K = "packages/clib/socket.jl"
N = "packages/clib/nonblockio.jl"

MUTANTS = [
    dict(id="DE-A1 a collected archive keeps its record", file=A, targets=T_AW,
         old="    gd.archives[ar.serial] = nothing\n", new=""),
    dict(id="DE-A2 a closed archive prints another name", file=A, targets=T_AR,
         old='"<archive>(%p)", ar.serial)', new='"<archive>(%p)", Int(ar.symbol))'),
    dict(id="DE-A3 a link target without text is a type error", file=A, targets=T_AR,
         old="        if atom === nothing\n            ar_set", new="        if atom === nothing || PL_atom_wchars(ld, atom) === nothing\n            ar_set"),
    dict(id="DE-K1 a socket read raises in the opener's engine", file=K, targets=T_SK,
         old="return nbio_read(ld, h.socket,", new="return nbio_read(h.ld, h.socket,"),
    dict(id="DE-K2 a socket write raises in the opener's engine", file=K, targets=T_SK,
         old="return nbio_write(ld, h.socket,", new="return nbio_write(h.ld, h.socket,"),
    dict(id="DE-K3 a receive that must not wait raises itself", file=N, targets=T_TS,
         old="                    Libc.errno(err)\n                    return -1\n", new="                    nbio_error(ld, err)\n                    return -1\n"),
    dict(id="DE-K4 the debug level is not kept", file=N, targets=T_NB,
         old="        NBIO_DEBUGGING[] = level\n", new=""),
    dict(id="DE-K5 tcp_debug accepts any term", file=K, targets=T_SK,
         old="(dbg === nothing || !(typemin(Cint) <= dbg <= typemax(Cint))) && return FFALSE", new="dbg === nothing && return FTRUE"),
]
