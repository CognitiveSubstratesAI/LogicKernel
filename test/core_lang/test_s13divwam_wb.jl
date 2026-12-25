# ORIGINAL: white-box rows of S13DIVWAM, what src/pl-wam.jl had left out of pl-wam.c and pl-vmi.c at the pin 18168e629eab: the
# `ALERT_EXITREQ` arm of updateAlerted (pl-wam.c:226), the two calls at the end of resumeAfterException (pl-wam.c:1981-1985), and
# A_IS's CHECK_WAKEUP on the binding path only (pl-vmi.c:4302-4303 against :4310-4333), and the lines b_throw_debug (pl-vmi.c:5085-5089)
# and dbg_except_start_tracer (pl-wam.c:2867) write to the error stream when print_message/2 raises. The states are the engine's own (a mark, a
# queued signal, a pending wakeup), which no Prolog query can set alone, so the expected values are read off the C text.
# NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the run loop's helpers ride the term layer: src/pl-wam.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _DW = lk_term_type(Union{Int64, Float64, String})

"A fresh engine without a boot, a foreign frame open."
function _dw_engine()
    gd = LK.setupProlog(_DW)
    ld = LK.PL_local_data{_DW}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_dw_alerted(ld) = @atomic ld.alerted

@testset "updateAlerted: ALERT_EXITREQ while the thread is asked to exit" begin
    _, ld = _dw_engine()
    LK.updateAlerted(ld)
    @test (_dw_alerted(ld) & LK.ALERT_EXITREQ) == 0
    ld.thread_exit_requested = LK.EXIT_REQ_THREAD
    LK.updateAlerted(ld)
    @test (_dw_alerted(ld) & LK.ALERT_EXITREQ) == 0x008              # pl-incl.h:1041
    ld.thread_exit_requested = 0
    LK.updateAlerted(ld)
    @test (_dw_alerted(ld) & LK.ALERT_EXITREQ) == 0
end

@testset "resumeAfterException: the low C stack mark and the queued thread signals" begin
    _, ld = _dw_engine()
    ld.thread_info.c_stack_low = true
    LK.resumeAfterException(ld, false, nothing)
    @test !ld.thread_info.c_stack_low                                # clear_low_c_stack()
    @test !LK.is_signalled(ld)                                       # no signal is queued: none is raised
    ld.thread_sig_head = LK.thread_sig{_DW}(nothing, 1, nothing, true)
    LK.resumeAfterException(ld, false, nothing)
    @test !LK.is_signalled(ld)                                       # a blocked one is not raised
    ld.thread_sig_head.blocked = false
    LK.resumeAfterException(ld, false, nothing)
    @test LK.is_signalled(ld)                                        # updatePendingThreadSignals()
    LK.clearGcSignal!(ld, LK.SIG_THREAD_SIGNAL)
    ld.thread_sig_head = nothing
end

"The text `f()` writes to the engine's error stream (a memory stream for the call)."
function _dw_stderr(f, ld)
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

# `print_message(_, _) :- fail`, and the ball `error('S13 a', b)` pending: printMessage answers false and the more urgent ball stays
function _dw_failing_print!(gd, ld)
    pr = gd.procedures_print_message2
    head = LK.mk_expr(
        _DW,
        _DW[LK.mk_sym(_DW, :print_message), lk_var(_DW, UInt64(1)), lk_var(_DW, UInt64(2))]
    )
    # it fails: a ball of a lower class than the pending error/2 would not replace it in `exception_bin` (pl-fli.c
    # PL_raise_exception, `cn >= co`), and the inner query would print the same error again, OK_RECURSIVE deep
    body = LK.mk_sym(_DW, :fail)
    cl = LK.compileClause(gd, ld, head, body, pr, LK.MODULE_system(gd))
    LK.assertDefinition!(gd, pr.definition, cl, LK.CL_END)
    fid = LK.PL_open_foreign_frame(ld)              # a handle is in a frame (pl-fli.c:240 check_term_t)
    ex = LK.PL_new_term_ref(ld)
    ball = LK.mk_expr(
        _DW,
        _DW[LK.mk_sym(_DW, :error), LK.mk_sym(_DW, Symbol("S13 a")), LK.mk_sym(_DW, :b)]
    )
    LK.putSlotValue!(ld, ex + 1, ball, LK.PutVarMap())
    LK.PL_raise_exception(ld, ex)
    LK.PL_close_foreign_frame(ld, fid)
    return nothing
end

@testset "an exception print_message/2 cannot print is written to the error stream" begin
    gd, ld = _dw_engine()
    ld.GD = gd
    proc = LK.lookupProcedure(LK.mk_sym(_DW, Symbol("true")), 0, LK.MODULE_system(gd))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, 0)
    fr = ld.queries[LK.QueryFromQid(ld, qid)].frame
    _dw_failing_print!(gd, ld)
    argp = LK.argp_t{_DW}(LK.ARGP_SLOT, LK.argFrameP(ld.frames[fr].base, 0), ld.placeholder)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_DEBUG_ON_ERROR)
    n = length(ld.messages)
    start = Ref(true)
    text = _dw_stderr(ld) do
        start[] = LK._vmh_b_throw_debug!(ld, qid, fr, argp, LK.code[], _DW[], 1, 0)
    end
    @test text == "Could not print message for exception:\n\terror('S13 a',b)\n"       # PL_WRT_QUOTED|PL_WRT_NEWLINE
    @test !start[]
    @test length(ld.messages) == n                                                  # not collected
    @test LK.PL_same_term(ld, ld.exception_printed, ld.exception_term)

    text = _dw_stderr(() -> (start[] = LK.dbg_except_start_tracer(ld)), ld)
    @test text == "Failed to print exception message\n"
    @test start[]
    @test ld.critical == 0
end

@testset "m_qualify_argument: no room for Context:Arg is a stack overflow (pl-wam.c:1795-1801)" begin
    gd, ld = _dw_engine()
    ld.GD = gd
    a = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, a, LK.mk_sym(_DW, :foo))
    proc = LK.lookupProcedure(LK.mk_sym(_DW, :call), 1, LK.MODULE_system(gd))
    qid = LK.PL_open_query(gd, ld, nothing, LK.PL_Q_NORMAL, proc, a)
    fr = ld.queries[LK.QueryFromQid(ld, qid)].frame
    slot = LK.argFrameP(ld.frames[fr].base, 0) + 1
    arg = LK.argFrameP(ld.frames[fr].base, 0) - LK.varFrameP(ld.frames[fr].base, 0)     # VAROFFSET(0)
    w = ld.slots[slot]
    limit = ld.stacks_limit
    ld.stacks_limit = 1                                                                 # no growth is within the limit
    while ld.gTop + 3 <= LK._globalMax(ld)
        LK.allocGlobalCells!(ld, 1)
    end
    @test !LK.m_qualify_argument(gd, ld, fr, arg)
    @test LK.PL_exception(ld, 0) != 0 && LK.resourceException(ld, ld.exception_term) != 0
    @test ld.slots[slot] == w                                                           # the argument is as it was
    ld.stacks_limit = limit
    LK.PL_clear_exception(ld)
    LK.resumeAfterException(ld, true, ld.outofstack)
    @test LK.m_qualify_argument(gd, ld, fr, arg)
    @test LK.is_qualified(ld, -slot)
end

@testset "the combined stack as LD->outofstack" begin
    _, ld = _dw_engine()
    @test LK._outofstack_gc(ld, :stack)                              # GD->combined_stack.gc = true, pl-setup.c:128
    for s in (nothing, :local, :global, :trail, :stack)
        @test LK._stack_name(LK._stack_code(s)) === s                # saveWakeup and restore_exception keep it apart
    end
    ld.statistics.inferences = ld.gc.inferences + 1                  # else considerGarbageCollect takes the used size (pl-gc.c:3858)
    ld.gc.global_policy.gced_size = 7
    ld.gc.trail_policy.gced_size = 8
    LK.resumeAfterException(ld, true, :stack)
    @test ld.gc.global_policy.gced_size == 0 && ld.gc.trail_policy.gced_size == 0    # pl-wam.c:1966-1969
end

@testset "A_IS: CHECK_WAKEUP after a binding, not after a compare" begin
    _, ld = _dw_engine()
    mode = LK.fegetround()
    # the status of `A_IS` with 3 on the arithmetic stack and the left side in slot `t`, a wakeup pending or not
    function is3(t, pending::Bool)
        n = LK._number_alloc!(ld)
        n.type = LK.V_INTEGER
        n.i = 3
        old = _dw_alerted(ld)
        pending && (@atomic ld.alerted = old | LK.ALERT_WAKEUP)
        top = ld.arith_top
        st = LK._vmi_a_is!(ld, t, mode)
        @test ld.arith_top == top - 1                                # popArgvArithStack(1)
        @atomic ld.alerted = old
        return st
    end
    bound = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, bound, 3)
    other = LK.PL_new_term_ref(ld)
    @test LK.PL_put_integer(ld, other, 4)
    @test is3(bound, false) == LK._TS_NEXT
    @test is3(bound, true) == LK._TS_NEXT                            # NEXT_INSTRUCTION, the wakeup waits
    @test is3(other, true) == LK._TS_BODY_FAILED
    free = LK.PL_new_term_ref(ld)
    @test is3(free, true) == LK._TS_CHECK_WAKEUP                     # a_is_ok: CHECK_WAKEUP
    @test LK.PL_get_integer(ld, free) == 3
    free2 = LK.PL_new_term_ref(ld)
    @test is3(free2, false) == LK._TS_NEXT
end
