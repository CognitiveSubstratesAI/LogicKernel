# ORIGINAL: S13DIVCLIB2's mutant list — no swipl-devel counterpart.
# tools/mutants/S13DIVCLIB2.py — the mutation battery of S13DIVCLIB2 (packages/clib against the C at the pin, second part).
# Format: tools/mutate_drive.py's.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T_PST = ["test/library/test_s13cpstr_swipl.jl"]
T_SHA = ["test/library/test_s13csha_swipl.jl"]
T_UX = ["test/library/test_s13cunix_swipl.jl"]
T_PR = ["test/library/test_s13cproc_swipl.jl"]
T_TM = ["test/library/test_s13ctime_swipl.jl"]
TARGETS = T_PST + T_SHA + T_UX + T_PR + T_TM
S = "packages/clib/prolog_stream.jl"
H = "packages/clib/sha.jl"
U = "packages/clib/unix.jl"
P = "packages/clib/process.jl"
M = "packages/clib/time.jl"

MUTANTS = [
    dict(id="DD-S1 the read handler runs in the opener's engine", file=S, targets=T_PST,
         old="    ld = _callback_ld(gd, ctx.ld)                    # LD\n    rc = -1\n",
         new="    ld = ctx.ld\n    rc = -1\n"),
    dict(id="DD-S2 the write handler runs in the opener's engine", file=S, targets=T_PST,
         old="    ld = _callback_ld(gd, ctx.ld)                    # LD\n\n    if ctx.pred_write",
         new="    ld = ctx.ld\n\n    if ctx.pred_write"),
    dict(id="DD-S3 the close handler runs in the opener's engine", file=S, targets=T_PST,
         old="    ld = _callback_ld(gd, ctx.ld)                    # LD\n    pred_close",
         new="    ld = ctx.ld\n    pred_close"),
    dict(id="DD-H1 a context keeps the message where the C has the schedule", file=H, targets=T_SHA,
         old="    ctx.hash[5] += e\n    sha_put_words(ctx.wbuf, w)\n", new="    ctx.hash[5] += e\n"),
    dict(id="DD-H2 bytes of no field are dropped", file=H, targets=T_SHA,
         old="    out = copy(old)\n", new="    out = zeros(UInt8, length(old))\n"),
    dict(id="DD-H3 sha2_len is not in the context", file=H, targets=T_SHA,
         old="    _sha_put(out, _SHA_CTX_LEN, 4, UInt64(c.sha2.sha2_len))\n", new=""),
    dict(id="DD-H4 a digest longer than the algorithm's is taken", file=H, targets=T_SHA,
         old="(dsize == 0 || _sha_get(b, _SHA_CTX_OPTS + 8, 8) != dsize)",
         new="(dsize == 0 || _sha_get(b, _SHA_CTX_OPTS + 8, 8) < dsize)"),
    dict(id="DD-H5 the encoding is at another offset", file=H, targets=T_SHA,
         old="    _sha_put(out, _SHA_CTX_OPTS + 24, 4, UInt64(c.opts.encoding))\n",
         new="    _sha_put(out, _SHA_CTX_OPTS + 28, 4, UInt64(c.opts.encoding))\n"),
    dict(id="DD-U1 the program of exec has Julia's signal mask", file=U, targets=T_UX,
         old="        _SIG_SETMASK, mask, old)\n", new="        _SIG_SETMASK, C_NULL, old)\n"),
    dict(id="DD-U2 a failed exec leaves the mask empty", file=U, targets=T_UX,
         old="        _SIG_SETMASK, old, C_NULL)\n", new="        _SIG_SETMASK, C_NULL, C_NULL)\n"),
    dict(id="DD-U3 the exit status is read one bit off", file=U, targets=T_UX,
         old="_unify_status(ld, Status, :exited, (st >> 8) & 0xff)", new="_unify_status(ld, Status, :exited, (st >> 9) & 0xff)"),
    dict(id="DD-U4 a signal is read as a stop", file=U, targets=T_UX,
         old="_unify_status(ld, Status, :signaled, st & 0x7f)", new="_unify_status(ld, Status, :stopped, st & 0x7f)"),
    dict(id="DD-P1 the child is waited for in the engine that made it", file=P, targets=T_PR,
         old="wait_for_process(_callback_ld(_query_gd(p.ld), p.ld), pc)", new="wait_for_process(p.ld, pc)"),
    dict(id="DD-P2 a process pipe refuses an encoding", file=P, targets=T_PR,
         old="    elseif action == SIO_SETENCODING || action == SIO_FLUSHOUTPUT\n        return 0\n    end\n    return -1\n",
         new="    end\n    return -1\n"),
    dict(id="DD-T1 time_debug keeps no level", file=M, targets=T_TM,
         old="    _query_gd(ld).time_schedule.debuglevel = n\n", new=""),
    dict(id="DD-T2 time_debug of an atom raises", file=M, targets=T_TM,
         old="    n = PL_get_integer(ld, PL__t0)\n", new="    n = PL_get_integer_ex(ld, PL__t0)\n"),
]
