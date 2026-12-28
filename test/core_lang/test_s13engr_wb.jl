# ORIGINAL: LK-ONLY — an engine whose stacks were freed (upstream: `ld->magic` is 0), white box (S13ENGR2)
# (pl-wam.c `updateAlerted`; pl-thread.c `PL_set_engine`, `PL_thread_raise`, `$debug_thread_class`, `forThreadLocalDataUnsuspended`;
# pl-inline.h `acquire_ldata`; pl-trace.c `debugmode`; swipl-devel 18168e629eab).
# test/core_lang/test_s13engr_wb.jl
# No goal can name an engine in that state, so no value here is swipl's: they are read off the C.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-wam.jl, src/pl-thread.jl, src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _ER = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _er_engine()
    gd = LK.PL_global_data{_ER}()
    ld = LK.PL_local_data{_ER}(gd)
    ld.GD = gd
    return gd, ld
end

"A RUNNING thread record that no task runs, with an engine of its own."
function _er_other(gd)
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    other = LK.PL_local_data{_ER}(gd)
    other.GD = gd
    info.thread_data = other
    other.thread_info = info
    return other
end

@testset "R1 updateAlerted on an engine without stacks (pl-wam.c:240-243)" begin
    _, ld = _er_engine()
    wakeup() = ((@atomic ld.alerted) & LK.ALERT_WAKEUP) != 0
    @test ld.attvar_head != 0
    LK.updateAlerted(ld)
    @test !wakeup()
    ld.gstack[LK._attvar_head_cell(ld)] = UInt64(1)         # any word but 0: the wakeup list is not empty
    LK.updateAlerted(ld)
    @test wakeup()
    LK.freeStacks!(ld)
    @test isempty(ld.slots) && ld.attvar_head != 0          # the head's position stays, its slot is gone
    LK.updateAlerted(ld)
    @test !wakeup()
    @test LK.free_coverage_data(ld)                         # what `freePrologLocalData!` calls after `freeStacks!`
end

@testset "R2 PL_set_engine: an engine that ended is no engine (pl-thread.c:7084-7087)" begin
    gd, _ = _er_engine()
    other = _er_other(gd)
    info = other.thread_info
    LK.TLD_set_LD(nothing)
    try
        info.has_tid = false
        @test LK.PL_set_engine(other) == (LK.PL_ENGINE_SET, nothing)
        @test LK.PL_set_engine(nothing) == (LK.PL_ENGINE_SET, other) && !info.has_tid
        # ended, not detached: the record keeps its status, the magic is cleared
        info.status = LK.PL_THREAD_EXITED
        @atomic other.magic = UInt64(0)
        @test LK.PL_set_engine(other) == (LK.PL_ENGINE_INVAL, nothing)
        @test LK.PL_current_engine() === nothing && !info.has_tid
        @test LK._PL_switch_engine(other) === nothing
        @test lk_lock_free(gd, LK.L_THREAD)
    finally
        LK.TLD_set_LD(nothing)
    end
end

@testset "R3 debugmode: only the calling engine sends the message (pl-trace.c:2260)" begin
    gd, ld = _er_engine()
    other = _er_other(gd)
    LK.PL_open_foreign_frame(other)
    # the printing engine is seen by its recursion counter: at this depth `printMessage` ends the process (pl-error.c)
    other.in_print_message = 3 * LK.OK_RECURSIVE
    old = Ref(true)
    @test LK.debugmode(other, true, old, UInt32(0), ld)     # another thread's engine: the mode is set, nothing is printed
    @test other.debugstatus_debugging && !old[] && !ld.debugstatus_debugging
    @test LK.debugmode(other, true, old, UInt32(0)) && old[]            # no change: no message
    # validUserStreams: without three good user streams nothing is printed and the answer is false
    fill!(other.IO_streams, nothing)
    @test !LK.debugmode(other, false, nothing, UInt32(0)) && !other.debugstatus_debugging

    # the class of another thread: set_thread_class and update_debug_mode_from_class name the calling engine
    gd.thread.debug_classes[LK.sym_key(LK.mk_sym(_ER, :er_class))] = true
    @test LK.set_thread_class(ld, other.thread_info, other, LK.mk_sym(_ER, :er_class))
    @test other.debugstatus_debugging && !ld.debugstatus_debugging
    gd.thread.debug_classes[LK.sym_key(LK.mk_sym(_ER, :er_class))] = false
    @test LK.update_debug_mode_from_class(other, old, ld) && old[]
    @test !other.debugstatus_debugging

    # its own engine, with three good streams: printed (last: the process would end here)
    @test LK.debugmode(other, true, nothing, UInt32(0), ld)
    s = LK.Sopenmem(Ref{Union{Nothing, Vector{UInt8}}}(nothing), Ref(0), "w")
    for i in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        other.IO_streams[i + 1] = s
    end
    @test fatal_text(() -> LK.debugmode(other, false, nothing, UInt32(0)), other) ==
        "printMessage(): recursive call\n"
    @test !other.debugstatus_debugging
end

@testset "R4 an engine whose magic was cleared is not acquired (pl-inline.h:817-826)" begin
    gd, ld = _er_engine()
    other = _er_other(gd)
    info = other.thread_info
    visited = Ref(0)
    scan() = LK.forThreadLocalDataUnsuspended(
        ld,
        function (tld, _)
            tld === other && (visited[] += 1)
            return nothing
        end,
        nothing
    )
    @test LK._acquire_ldata(ld, info) === other
    @test LK._acquire_ldata(ld, ld.thread_info) === ld      # the caller's record holds no data yet
    @test LK.PL_thread_raise(ld, info.pl_tid, LK.SIG_THREAD_SIGNAL)
    @test LK.pendingGcSignal(other, LK.SIG_THREAD_SIGNAL)
    scan()
    @test visited[] == 1

    LK.clearGcSignal!(other, LK.SIG_THREAD_SIGNAL)
    @atomic other.magic = UInt64(0)                         # the record still names the data: `freePrologThread!` between the two
    @test info.thread_data === other && info.status == LK.PL_THREAD_RUNNING
    @test LK._acquire_ldata(ld, info) === nothing
    @test !LK.PL_thread_raise(ld, info.pl_tid, LK.SIG_THREAD_SIGNAL)
    @test !LK.pendingGcSignal(other, LK.SIG_THREAD_SIGNAL)
    scan()
    @test visited[] == 1
end

@testset "R4 \$debug_thread_class/4: threads in their exit hooks, engines whose magic was cleared (pl-thread.c:3117-3134)" begin
    gd, ld = _er_engine()
    other = _er_other(gd)
    info = other.thread_info
    LK.PL_open_foreign_frame(ld)
    ctx = LK.foreign_context{_ER}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    # the streams `copy_local_data` gives a thread (`copyStandardStreams`, pl-file.c:371-392): printMessage of `other` writes to them
    other.S__iob = ld.S__iob
    for s in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        other.IO_streams[s + 1] = ld.IO_streams[s + 1]
    end
    other.IO_streams[LK.SNO_CURRENT_INPUT + 1] = LK.Suser_input(ld)
    other.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = LK.Suser_output(ld)
    # `$debug_thread_class(er_class, Debug, Matching, Set)`: (Matching, Set)
    function ask(debug)
        t0 = LK.PL_new_term_refs(ld, 4)
        LK.PL_put_atom(ld, t0, LK.mk_sym(_ER, :er_class))
        LK.PL_put_atom(ld, t0 + 1, LK.mk_sym(_ER, debug))
        @test LK.pl_debug_thread_class4_va(ld, t0, 4, ctx) == LK.FTRUE
        return LK.PL_get_integer_ex(ld, t0 + 2), LK.PL_get_integer_ex(ld, t0 + 3)
    end
    info.class = LK.mk_sym(_ER, :er_class)
    info.status = LK.PL_THREAD_EXITED
    @test ask(Symbol("true")) == (0, 0) && !other.debugstatus_debugging      # ended
    @test ask(Symbol("false")) == (0, 0)
    info.in_exit_hooks = true                               # the exit hooks run: counted
    @test ask(Symbol("true")) == (1, 1) && other.debugstatus_debugging
    @atomic other.magic = UInt64(0)                         # still matching, its mode is not set
    @test ask(Symbol("false")) == (1, 0) && other.debugstatus_debugging
end
