# ORIGINAL: S13EDSIG — libedit's signal handling (packages/libedit/libedit4pl.c `el_sighandler`, `prepare_signals`,
# `restore_signals`, `update_always_signals`), without a terminal. Expected values are read from the C at e61e7798bb28.
# NOT HERE: SIGTSTP stops the process; SIGINT's editing of the typed line needs a line being read.
# TERM TYPES PER CHUNK: ALL — packages/libedit/libedit4pl.jl, included by src/LogicKernel.jl
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _EDS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _eds_action(sig::Int)
    act = Ref(LK.SigAction())
    @assert ccall(
        (:sigaction, LK.LIBC), Cint, (Cint, Ptr{Cvoid}, Ref{LK.SigAction}), sig, C_NULL, act
    ) == 0
    return act[]
end

_eds_set(sig::Int, act) = @assert ccall(
    (:sigaction, LK.LIBC), Cint, (Cint, Ref{LK.SigAction}, Ptr{Cvoid}), sig, act, C_NULL
) == 0

_eds_prepared(sig::Int) = LK.el_signal_state.handles[sig] != C_NULL

function _eds_context()
    gd = LK.setupProlog(_EDS)
    return gd, LK.PL_local_data{_EDS}(gd), LK.alloc_context(gd, 4242)
end

@testset "prepare_signals, restore_signals" begin
    before = _eds_action(10).handler
    try
        LK.prepare_signals([10])
        @test _eds_prepared(10)
        @test _eds_action(10).handler != before
        LK.prepare_signals([10])                        # already prepared: the old action is kept
    finally
        LK.restore_signals([10])
    end
    @test !_eds_prepared(10)
    @test _eds_action(10).handler == before

    usr2 = _eds_action(12).handler                      # DIVERGES (pinned): swipl installs el_sighandler for SIGUSR2
    LK.prepare_signals([0, 12, 99])
    @test !_eds_prepared(12)
    @test _eds_action(12).handler == usr2
    LK.restore_signals([0, 12, 99])
end

@testset "a signal that arrives runs el_sighandler at the next look" begin
    gd, ld, ctx = _eds_context()
    alert = LK.el_signals[1]
    LK.el_signals[1] = 10
    try
        LK.prepare_signals([10])
        ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), 10)
        for _ in 1:1000
            Base.process_events()
            (@atomic LK.el_signal_state.arrived) == 0 || break
            yield()
        end
        @test ctx.sig_no == 0                           # not before the look
        LK.el_run_signals(gd, ld)
        @test ctx.sig_no == 10
        @test (@atomic LK.el_signal_state.arrived) == 0
        @test _eds_prepared(10)                         # the alert signal only returns
    finally
        LK.restore_signals([10])
        LK.el_signals[1] = alert
    end
end

@testset "el_sighandler" begin
    gd, ld, ctx = _eds_context()
    second = LK.alloc_context(gd, 4243)
    LK.el_sighandler(gd, ld, 28)                        # SIGWINCH: noted, nothing else
    @test ctx.sig_no == 28 && second.sig_no == 28
    @test !_eds_prepared(2)

    old = _eds_action(14)
    try
        _eds_set(14, LK.SigAction())                    # SIG_DFL: raised in Prolog
        LK.prepare_signals(LK.el_signals)
        @atomic ld.gc.sig_pending = 0
        LK.el_sighandler(gd, ld, 14)
        @test (@atomic ld.gc.sig_pending) == UInt64(1) << 13
        @test ctx.sig_no == 14
        @test _eds_prepared(14)                         # prepared again
        LK.restore_signals(LK.el_signals)

        ign = LK.SigAction(Ptr{Cvoid}(1), LK.SigSet(), Cint(0), Ptr{Cvoid}(0))
        _eds_set(14, ign)
        LK.prepare_signals(LK.el_signals)
        @atomic ld.gc.sig_pending = 0
        LK.el_sighandler(gd, ld, 14)                    # SIG_IGN: nothing
        @test (@atomic ld.gc.sig_pending) == 0

        LK.el_sighandler(gd, ld, 18)                    # SIGCONT: the handlers of a read again
        @test all(_eds_prepared, filter(x -> x != 0 && x != 12, LK.el_signals))
    finally
        LK.restore_signals(LK.el_signals)
        _eds_set(14, old)
        @atomic ld.gc.sig_pending = 0
    end
end

@testset "update_always_signals: SIGWINCH while there is a context" begin
    LK.restore_signals(LK.always_signals)
    LK.always_signals_prepared[] = false
    gd, _, _ = _eds_context()
    before = _eds_action(28).handler
    try
        LK.update_always_signals(gd)
        @test LK.always_signals_prepared[] && _eds_prepared(28)
        @test _eds_action(28).handler != before
        empty!(gd.el_clist)
        LK.update_always_signals(gd)
        @test !LK.always_signals_prepared[] && !_eds_prepared(28)
        @test _eds_action(28).handler == before
    finally
        LK.restore_signals(LK.always_signals)
        LK.always_signals_prepared[] = false
    end
end
