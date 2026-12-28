# ORIGINAL: S13DIVCLIB4's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVCLIB4.py — the mutation battery of S13DIVCLIB4 (packages/clib against the C, fourth part) and of the
# repairs of S13DIVCLIB3 that had no row. Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T_PR = ["test/library/test_s13cproc_swipl.jl"]
T_SH = ["test/library/test_s13csha_swipl.jl"]
T_NB = ["test/library/test_s13rest1_wb.jl"]
T_TS = ["test/library/test_s13clibc3_tipc_stream.jl"]
T_PK = ["test/library/test_s13rows12_pk_wb.jl"]
TARGETS = T_PR + T_SH + T_NB + T_TS + T_PK
P = "packages/clib/process.jl"
S = "packages/clib/sha.jl"
N = "packages/clib/nonblockio.jl"
K = "packages/clib/socket.jl"
C = "packages/tipc/tipc.jl"
A = "packages/archive/archive4pl.jl"

MUTANTS = [
    dict(id="DF-P1 the directory keeps no closing zero (t06)", file=P, targets=T_PR,
         old="        info.cwd = vcat(cwd, 0x00)\n", new="        info.cwd = vcat(cwd, 0x78, 0x00)\n"),
    dict(id="DF-P2 environment/1 replaces the environment (t57)", file=P, targets=T_PR,
         old="    if pass\n        count0 = count\n", new="    if false\n        count0 = count\n"),
    dict(id="DF-P3 a name twice in the environment (env/1 of the packages' white-box rows)", file=P, targets=T_PK,
         old="            already_in_env(eb, count0, e) || add_ecbuf(eb, e)\n", new="            add_ecbuf(eb, e)\n"),
    dict(id="DF-P4 a second environment option is taken (t56)", file=P, targets=T_PR,
         old="    isempty(eb) || return PL_error(\n", new="    true || return PL_error(\n"),
    dict(id="DF-P5 a text with a zero code is taken (t56)", file=P, targets=T_PR,
         old="    r = PL_get_chars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION | REP_FN))\n", new="    r = PL_get_nchars(ld, arg, UInt32(CVT_ATOMIC | CVT_EXCEPTION | REP_FN))\n    r = r === nothing ? r : r[2]\n"),
    dict(id="DF-P6 environment([]) is an empty environment (t57)", file=P, targets=T_PR,
         old="    pass && count == 0 && return true  ", new="    pass && count == 0 && (info.envp = eb; return true)  "),
    dict(id="DF-P7 priority -21 is allowed (t60)", file=P, targets=T_PR,
         old="(info.priority < -20 || info.priority > 19)", new="(info.priority < -21 || info.priority > 19)"),
    dict(id="DF-P8 timeout(infinite) is a type error (t62)", file=P, targets=T_PR,
         old="_proc_atom_is(a, :infinite)", new="_proc_atom_is(a, :forever)"),
    dict(id="DF-S1 sha224 starts as sha256", file=S, targets=T_SH,
         old="    sha224_begin(cx)\n", new="    sha256_begin(cx)\n"),
    dict(id="DF-S2 sha384 answers 64 bytes", file=S, targets=T_SH,
         old="    return sha_end2(cx, 48)\n", new="    return sha_end2(cx, 64)\n"),
    dict(id="DF-S3 derive_key: each round starts with the salt", file=S, targets=T_SH,
         old="            _hmac_copy!(c3, c1)\n", new="            _hmac_copy!(c3, c2)\n"),
    dict(id="DF-S4 derive_key: a round hashes four bytes", file=S, targets=T_SH,
         old="            k = size\n", new="            k = 4\n"),
    dict(id="DF-S5 derive_key: the block number is that of the first", file=S, targets=T_SH,
         old="        uu[4] = (i + 1) % UInt8\n", new="        uu[4] = 0x01\n"),
    dict(id="DF-S6 the copy of an HMAC state keeps its count", file=S, targets=T_SH,
         old="    to.ctx.count = from.ctx.count\n", new=""),
    dict(id="DF-S7 the copy of an HMAC state keeps its block", file=S, targets=T_SH,
         old="    copyto!(to.ctx.wbuf, from.ctx.wbuf)\n", new=""),
    dict(id="DF-N1 closeSocket of a closed record is 0", file=N, targets=T_NB,
         old='s.id, Int(PLSOCK_CMAGIC)\n        )\n        Libc.errno(EINVAL)\n        return -1\n',
         new="s.id, Int(PLSOCK_CMAGIC))\n        Libc.errno(EINVAL)\n        return 0\n"),
    dict(id="DF-N2 the debug level is not looked at", file=N, targets=T_NB,
         old="    (ld === nothing || NBIO_DEBUGGING[] < level) && return nothing\n", new="    ld === nothing && return nothing\n"),
    dict(id="DF-N3 need_retry says nothing", file=N, targets=T_NB,
         old='        _nbio_dprintf(ld, 1, "need_retry(%d): %s\\n", error, Libc.strerror(error))\n', new=""),
    dict(id="DF-N4 the socket of accept is allocated without a line", file=N, targets=T_NB,
         old="s = allocSocket(slave, master.domain, ld)", new="s = allocSocket(slave, master.domain)"),
    dict(id="DF-N5 accept says nothing before the call (S13DIVCLIB3)", file=N, targets=T_NB,
         old='"[%d] calling accept(%d)\\n"', new='""'),
    dict(id="DF-N6 accept shows the descriptor it listens on (S13DIVCLIB3)", file=N, targets=T_NB,
         old='            Int(fd),\n            Int(slave)\n', new="            Int(fd),\n            Int(fd)\n"),
    dict(id="DF-N7 a receive that must not wait runs the event hook until there is input (S13DIVCLIB3)", file=N, targets=T_PK,
         old="        (flags & MSG_DONTWAIT) == 0 && !wait_socket(ld, s) && return -1\n", new="        !wait_socket(ld, s) && return -1\n"),
    dict(id="DF-C1 a tipc read handles the signals of the opener's engine (S13DIVCLIB3)", file=C, targets=T_TS,
         old="return nbio_read(ld, h.socket,", new="return nbio_read(h.ld, h.socket,"),
    dict(id="DF-C2 a tipc write handles the signals of the opener's engine (S13DIVCLIB3)", file=C, targets=T_TS,
         old="return nbio_write(ld, h.socket,", new="return nbio_write(h.ld, h.socket,"),
    dict(id="DF-K1 install_socket registers no blob type (S13DIVCLIB3)", file=K, targets=T_TS,
         old="    PL_register_blob_type(gd.atoms, socket_blob)\n", new=""),
    dict(id="DF-A1 install_archive4pl registers no blob type (S13DIVCLIB3)", file=A, targets=T_TS,
         old="    PL_register_blob_type(gd.atoms, archive_blob)\n", new=""),
]
