# ORIGINAL: white-box rows of S13DIVWAM: the lines b_throw_debug (pl-vmi.c:5085-5089) and dbg_except_start_tracer (pl-wam.c:2867) of the
# pin 18168e629eab write to the error stream when print_message/2 raises. The pending ball and the query are the engine's own state, which
# no Prolog query can set alone; the first text is swipl 10.1.20's answer (named at the row), the second is read off the C.
# NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the run loop's helpers ride the term layer: src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DWP = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot, a foreign frame open."
function _dwp_engine()
    gd = LK.setupProlog(_DWP)
    ld = LK.PL_local_data{_DWP}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"The text `f()` writes to the engine's error stream (a memory stream for the call)."
function _dwp_stderr(f, ld)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    b = bufp[]
    return b === nothing ? "" : String(b[1:sizep[]])
end

# `print_message(_, _) :- throw(unwind(abort))`, and the ball `error('S13 a', b)` pending: printMessage answers false (one that merely
# fails counts as printed, pl-error.c:1054-1057) and the more urgent of the two balls stays pending: the abort
function _dwp_failing_print!(gd, ld)
    pr = gd.procedures_print_message2
    head = LK.mk_expr(
        _DWP,
        _DWP[
            LK.mk_sym(_DWP, :print_message),
            lk_var(_DWP, UInt64(1)),
            lk_var(_DWP, UInt64(2))
        ]
    )
    # an abort: its class is above the pending error/2's, so it replaces it in `exception_bin` (pl-fli.c PL_raise_exception,
    # `cn >= co`), and it is the one ball the inner query does not print in its turn (pl-wam.c:2243 print_unhandled_exception)
    abort = LK.mk_expr(_DWP, _DWP[LK.mk_sym(_DWP, :unwind), LK.mk_sym(_DWP, :abort)])
    body = LK.mk_expr(_DWP, _DWP[LK.mk_sym(_DWP, :throw), abort])
    cl = LK.compileClause(gd, ld, head, body, pr, LK.MODULE_system(gd))
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    fid = LK.PL_open_foreign_frame(ld)              # a handle is in a frame (pl-fli.c:240 check_term_t)
    ex = LK.PL_new_term_ref(ld)
    ball = LK.mk_expr(
        _DWP,
        _DWP[
            LK.mk_sym(_DWP, :error), LK.mk_sym(_DWP, Symbol("S13 a")), LK.mk_sym(_DWP, :b)
        ]
    )
    LK.putSlotValue!(ld, ex + 1, ball, LK.PutVarMap())
    LK.PL_raise_exception(ld, ex)
    LK.PL_close_foreign_frame(ld, fid)
    return nothing
end

@testset "an exception print_message/2 cannot print is written to the error stream" begin
    gd, ld = _dwp_engine()
    ld.GD = gd
    proc = LK.lookupProcedure(LK.mk_sym(_DWP, Symbol("true")), 0, LK.MODULE_system(gd))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, 0)
    fr = ld.queries[LK.QueryFromQid(ld, qid)].frame
    _dwp_failing_print!(gd, ld)
    argp = LK.argp_t{_DWP}(
        LK.ARGP_SLOT, LK.argFrameP(ld.frames[fr].base, 0), ld.placeholder
    )
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    n = length(ld.messages)
    start = Ref(true)
    text = _dwp_stderr(ld) do
        start[] = LK._vmh_b_throw_debug!(ld, qid, fr, argp, LK.code[], _DWP[], 1, 0)
    end
    # as swipl 10.1.20 writes it for PL_call_predicate(NULL, PL_Q_NORMAL, call/1, throw(error('S13 a',b))) with this print_message/2
    @test text == "Could not print message for exception:\n\tunwind(abort)\n"
    @test !start[]
    @test length(ld.messages) == n                                                  # not collected
    @test LK.PL_same_term(ld, ld.exception_printed, ld.exception_term)

    text = _dwp_stderr(() -> (start[] = LK.dbg_except_start_tracer(ld)), ld)
    @test text == "Failed to print exception message\n"
    @test start[]
    @test ld.critical == 0
end
