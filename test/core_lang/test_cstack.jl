# ORIGINAL: the unit test of the pl-cstack.c port (src/os/pl-cstack.jl); upstream prints a real C backtrace, so no swipl row exists.
# test/core_lang/test_cstack.jl — the fallback block of os/pl-cstack.c (`#ifndef BTRACE_DONE`). UNTESTED when written (lane F, edit-only,
# nothing compiled). The expected values are the fallback's own: empty bodies return nothing, the two printers add one message with
# upstream's text, CStackSize answers the thread's C stack, sigCrashHandler reports, runs the exit hooks and ends the process.
# TERM TYPES PER CHUNK: REFERENCE — print_backtrace(_named), sigCrashHandler and CStackSize take the local data; every type in CI and at milestones.
using Test, LogicKernel
const LK = LogicKernel

include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CS = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "pl-cstack.c: the fallbacks with an empty body return nothing" begin
    @test LK.save_backtrace("why") === nothing
    @test LK.btrace_destroy(nothing) === nothing
    @test LK.print_c_backtrace("why") === nothing
    @test LK.initBackTrace() === nothing
end

@testset "pl-cstack.c: print_backtrace and print_backtrace_named print the fallback's message" begin
    gd = LK.PL_global_data{_CS}()
    ld = LK.PL_local_data{_CS}(gd)
    n0 = length(ld.messages)
    @test LK.print_backtrace(ld, 1) === nothing
    @test length(ld.messages) == n0 + 1
    @test ld.messages[end][1] == :error
    @test occursin(
        "C-stack dumps are not supported on this platform",
        String(lk_name(ld.messages[end][2]))
    )
    @test occursin("pl-cstack.c:943", String(lk_name(ld.messages[end][2])))
    @test LK.print_backtrace_named(ld, "why") === nothing
    @test length(ld.messages) == n0 + 2
    @test occursin("pl-cstack.c:949", String(lk_name(ld.messages[end][2])))
    @test occursin(
        "C-stack dumps are not supported on this platform",
        String(lk_name(ld.messages[end][2]))
    )
end

const _CS_HOOK = Tuple{Int, Int}[]        # (status, argument) of every run of the exit hook

function _cs_hook(status::Cint, arg::Ptr{Cvoid})::Cint
    push!(_CS_HOOK, (Int(status), Int(UInt(arg))))
    return Cint(0)
end

@testset "pl-cstack.c: sigCrashHandler reports, runs the exit hooks and ends the process" begin
    gd = LK.PL_global_data{_CS}()
    ld = LK.PL_local_data{_CS}(gd)
    gd.halt_exit = false                  # the seam records the status instead of ending the process
    empty!(_CS_HOOK)
    LK.register_halt(
        gd.os_exit_hooks, @cfunction(_cs_hook, Cint, (Cint, Ptr{Cvoid})), Ptr{Cvoid}(7)
    )
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.IO_streams[LK.SNO_USER_ERROR + 1]
    ld.IO_streams[LK.SNO_USER_ERROR + 1] = s
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        @test LK.sigCrashHandler(gd, ld, 11) === nothing
    finally
        ld.IO_streams[LK.SNO_USER_ERROR + 1] = old
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    out = String(bufp[][1:sizep[]])
    @test _CS_HOOK == [(139, 7)]
    @test gd.halt_exited == [139]
    at = [
        findfirst(x, out) for x in (
            "\nERROR: Received fatal signal 11 (segv)\n",
            "Thread: ",
            "Running on_halt hooks with status 139\n",
            "Killing $(LK._signal_pid()) with default signal handlers\n"
        )
    ]
    @test all(!isnothing, at) && issorted(first.(at))
end

@testset "pl-cstack.c: CStackSize" begin
    # a fresh task per case: the record is the task's (thread_c_stack_info)
    function csize(pl_tid::Int, preset)
        gd = LK.PL_global_data{_CS}()
        ld = LK.PL_local_data{_CS}(gd)
        ld.thread_info.pl_tid = pl_tid
        return fetch(Threads.@spawn begin
            preset === nothing || LK.thread_c_stack_info(preset)
            first = LK.CStackSize(ld)
            (first, LK.CStackSize(ld))
        end)
    end
    page = UInt64(Sys.PAGESIZE)
    # thread 1: RLIMIT_STACK's soft limit, as swipl's statistics(c_stack, S) answers in main
    line = only(filter(startswith("Max stack size"), readlines("/proc/self/limits")))
    soft = split(line)[4]
    a, b = csize(1, nothing)
    @test a === b && a.initialised
    if soft == "unlimited"
        @test a.size == 0 && a.base == 0
    else
        @test a.size == parse(UInt64, soft)
        @test a.base % page == 0 && a.base != 0
    end
    # another thread: the pthread attributes of the running OS thread
    c, _ = csize(2, nothing)
    @test c.initialised && c.size > 0 && c.base > 0
    # a size known and no base (thread_create's c_stack option): only the base is derived
    d, _ = csize(2, LK.c_stack_info(false, 0, UInt64(1) << 20))
    @test d.initialised && d.size == UInt64(1) << 20 && d.base % page == 0 && d.base != 0
    # an initialised record is answered as it is
    f, _ = csize(1, LK.c_stack_info(true, 7, 9))
    @test (f.base, f.size) == (7, 9)
end

# thread 1 asks `getrlimit` at the time of the question, not the size of the stack the asking OS thread was made with: a child process that
# lowers its soft RLIMIT_STACK after its start (its threads keep the size they started with)
const _CS_LOWERED = """
    using LogicKernel
    const LK = LogicKernel
    const T = LK.DefaultTerm
    new = UInt64(6) << 20 + UInt64(Sys.PAGESIZE)
    rlim = UInt64[0, 0]
    ccall(:getrlimit, Cint, (Cint, Ptr{UInt64}), LK._RLIMIT_STACK, rlim) == 0 || error("getrlimit")
    rlim[1] = new
    ccall(:setrlimit, Cint, (Cint, Ptr{UInt64}), LK._RLIMIT_STACK, rlim) == 0 || error("setrlimit")
    gd = LK.setupProlog(T)
    ld = LK.PL_local_data{T}(gd)
    ld.thread_info.pl_tid = 1
    a = fetch(Threads.@spawn LK.CStackSize(ld))     # a fresh task: no record yet
    println("size ", a.size == new, " ", Int(a.size), " ", Int(new))
    """

if Sys.islinux()
    @testset "pl-cstack.c: CStackSize of thread 1 is the soft RLIMIT_STACK of now (in a child process)" begin
        cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=2 --project=$(dirname(Base.active_project())) -e $_CS_LOWERED`
        out, err = IOBuffer(), IOBuffer()
        p = run(pipeline(ignorestatus(cmd); stdout=out, stderr=err); wait=false)
        ended = timedwait(() -> process_exited(p), 600.0; pollint=0.5)
        ended === :ok || kill(p, Base.SIGKILL)
        wait(p)
        p.exitcode == 0 || println(last(String(take!(err)), 4000))
        @test ended === :ok && p.exitcode == 0
        @test startswith(String(take!(out)), "size true ")
    end
end
