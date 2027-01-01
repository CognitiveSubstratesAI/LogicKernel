# ORIGINAL: a differential of the OS signal handlers (pl-setup.c `set_sighandler`, `initSignals`) against swipl at the pin
# test/library/test_s13sigos_swipl.jl — the rows of test_s13sigos_swipl.pl send REAL signals, so the kernel runs them in a child Julia
# process, through `main`; its lines are compared with test_s13sigos_swipl.out, written from swipl 11.1.0. Row t02 is the case
# `sync` of upstream's tests/core_lang/test_signals.pl. In the test process no OS handler may be installed (pinned below).
# NOT RUN when written (edit-only, S13SIGOS): every expectation on the kernel is UNVERIFIED: gate decides.
# The answers in the .out are swipl 11.1.0's (af9e2e7e), asked on 2026-12-26: the same as the older swipl's they were first written from.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "child_run.jl"))
const _SO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _SO_PL = joinpath(@__DIR__, "test_s13sigos_swipl.pl")
const _SO_OUT = joinpath(@__DIR__, "test_s13sigos_swipl.out")

# the child: a new database of the term type under test, given to `main`, which ends the process
const _SO_CHILD = raw"""
using Test, LogicKernel
const LK = LogicKernel
include(ARGS[1])
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
gd = LK.PL_global_data{T}()
ld = LK.PL_local_data{T}(gd)
exit(LK.main(gd, ld, vcat(["swipl", "-q", "-f", "none", "-F", "none"], ARGS[2:end])))
"""

"Run `main` with `args` in a child Julia process: the process and its standard output."
function _so_child(args::Vector{String})
    term = joinpath(@__DIR__, "..", "term_under_test.jl")
    project = dirname(Base.active_project())
    # (no coverage: with it each start took about 165 s in CI, see pk_prolog_executable in pk_tests_runner.jl)
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$project -e $_SO_CHILD $term $args`,
        "LOGICKERNEL_TERM" => "reference"       # the signals are the same for each term type
    )
    out = IOBuffer()
    p, _ = lk_run_child("S13SIGOS $args", cmd; stdout=out)
    return p, split(String(take!(out)), '\n'; keepempty=false)
end

@testset "S13SIGOS: a real signal reaches the kernel as it reaches swipl (the .out)" begin
    want = readlines(_SO_OUT)
    @test length(want) == 12
    p, got = _so_child(["-g", "go,halt", _SO_PL])
    for i in 1:max(length(got), length(want))
        g, w = get(got, i, "(none)"), get(want, i, "(none)")
        g == w || println(stderr, "  kernel: ", g, "\n  want:   ", w)
    end
    @test got == want
    @test p.exitcode == 0
end

@testset "S13SIGOS: the default action of SIGTERM ends the process by the signal" begin
    # swipl prints `before`, and the shell reports 143
    p, got = _so_child(["-g", "die,halt", _SO_PL])
    @test got == ["before"]
    @test p.termsignal == 15
end

@testset "S13SIGOS: with --signals=false no OS handler is installed" begin
    gd = LK.PL_global_data{_SO}()
    ld = LK.PL_local_data{_SO}(gd)
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_SIGNALS)      # what `--signals=false` does (src/pl-init.jl)
    @test !LK.initOSSignals!(gd, ld)
    @test all(sh -> sh.os === nothing, gd.signals_handlers)
end

@testset "S13SIGOS: a kernel that `main` did not start leaves the signals to Julia" begin
    mask() = (b=zeros(UInt8, 128);
        ccall(:pthread_sigmask, Cint, (Cint, Ptr{Cvoid}, Ptr{UInt8}), 0, C_NULL, b);
        b)
    before = mask()
    gd = LK.PL_global_data{_SO}()
    ld = LK.PL_local_data{_SO}(gd)
    H = gd.signals_handlers
    @test all(sh -> sh.os === nothing, H)
    LK.prepareSignal!(H, 10, 0)
    @test H[LK.SIGNAL_INDEX(10)].os === nothing
    gd.halt_exit = false                    # a kernel that may not end its process installs nothing
    @test !LK.initOSSignals!(gd, ld)
    LK.os_signals_turn!(ld, true)           # nothing to serve
    @test !LK.os_signals_due(ld)            # and no turn is ever due
    @test (@atomic ld.gc.sig_pending) == 0
    @test mask() == before
end

@testset "S13SIGOS: install and restore, without sending a signal" begin
    action(sig) = (b=zeros(UInt8, 256);
        ccall(:sigaction, Cint, (Cint, Ptr{Cvoid}, Ptr{UInt8}), sig, C_NULL, b);
        b[1:8])
    sigs = (1, 2, 3, 6, 10, 13, 14, 15, 24, 25, 26)
    if Threads.threadid() == 1
        gd = LK.PL_global_data{_SO}()
        ld = LK.PL_local_data{_SO}(gd)
        H = gd.signals_handlers
        before = map(action, sigs)
        try
            @test LK.initOSSignals!(gd, ld)
            os = H[1].os
            @test os !== nothing && os.handles[15] != C_NULL
            @test action(15) != before[8]
            @test all(s -> os.handles[s] == C_NULL, LK.OS_SIGNALS_LEFT)     # Julia's own
            @test os.handles[13] == C_NULL                                  # SIGPIPE is ignored
            @test !LK.set_sighandler(os, 9, LK.OSIG_PL)                     # SIGKILL has no handler
            # S13SPAN: the run loop's test before a turn of the event loop
            @test LK.os_signals_due(ld)                                     # no turn yet
            # just after a turn none is due; tried again, since a pause of 10 ms may fall between the two calls
            @test any(_ -> (os.last_turn=time_ns(); !LK.os_signals_due(ld)), 1:100)
            os.last_turn = time_ns() - LK.OS_SIGNAL_TURN_NS
            @test LK.os_signals_due(ld)
            @atomic os.arrived = UInt64(1) << 9                             # SIGUSR1 came: due at once
            @test all(_ -> (os.last_turn=time_ns(); LK.os_signals_due(ld)), 1:3)
            @atomic os.arrived = UInt64(0)
        finally
            LK.closeOSSignals!(gd)
        end
        @test map(action, sigs) == before
        @test all(sh -> sh.os === nothing, H)
    end
end
