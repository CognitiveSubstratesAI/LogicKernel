# ORIGINAL: the measuring rows of S13IOTHR (an experiment, audit D-1701): what waits for thread 1, without and with a thread of its own for
# Julia's event loop (`start_io_thread`, src/pl-main.jl). No swipl-devel counterpart; the rows are test_s13iothr_swipl.pl's, and
# test_s13iothr_swipl.out is swipl 11.1.0's answer to them (asked twice, the same; how: the head of test_s13iothr_swipl.c).
# test/library/test_s13iothr_swipl.jl — the file runs its children both with LOGICKERNEL_IO_THREAD unset and with LOGICKERNEL_IO_THREAD=1,
# _IO_RUNS times each, and prints every row and then its median, lowest and highest milliseconds into the job's log. With the thread every row
# must be swipl's. Without it the rows of a wait of another thread (`_IO_WAITS`) must be swipl's too (S13IOWAIT: the timed waits end by the
# clock thread of src/os/pl-os.jl, not by Julia's event loop); of the other rows only the presence of an answer is tested there.
# (Linux only: usleep, /bin/sleep, unix:kill/2.) With LOGICKERNEL_IOTHR_TSV=<file> the table is appended to that file: setting, term type, row, mode, swipl's relation, ours, ms.
# The kernel runs in child processes: the setting is the process's, and real signals are sent.
# NOT RUN when written (edit-only): every expectation on the kernel is UNVERIFIED.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _IOT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _IO_PL = joinpath(@__DIR__, "test_s13iothr_swipl.pl")
const _IO_WANT = [
    String.(split(l)) for l in readlines(joinpath(@__DIR__, "test_s13iothr_swipl.out"))
]
const _IO_RUNS = 3
# the rows of test_s13iothr_swipl.pl's wait_row/1: another thread waits, so no event loop is needed, with the setting off too
const _IO_WAITS = (
    "join", "shell", "pipe", "pipewrite", "pwait", "alarm", "limit", "sleep", "msg",
    "msgalarm", "msgsignal", "pwaitalarm",
    "pwaitsignal"
)

const _IO_HEAD = raw"""
using Test, LogicKernel
const LK = LogicKernel
include(ARGS[1])
const T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
"""

# the rows: this process is the embedding program that stands in its own C call between two calls of the kernel
const _IO_ROWS =
    _IO_HEAD * raw"""
function call(gd, ld, name, arity, h)
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, Symbol(name))), arity, LK.MODULE_user(gd))
    proc === nothing && error("$name/$arity is not there")
    return LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
end
"Thread 1 inside a C call for `s` seconds, whatever signal comes; the time at the end."
function stand(s)
    stop = time() + s
    while (left = stop - time()) > 0
        @ccall gc_safe = true usleep((floor(Int, left * 1.0e6) + 1)::Cuint)::Cint
    end
    return time()
end
function rows(pl)
    on = LK.start_io_thread()
    println("setting ", on ? "on" : "off", " threads ", Threads.nthreads(), " thread ", Threads.threadid())
    flush(stdout)
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    LK.PL_initialise!(gd, ld, ["swipl", "-q", "-f", "none", "-F", "none", pl]; os_signals=true) || exit(3)
    stand(0.001)
    call(gd, ld, "warm", 0, 0)
    call(gd, ld, "p_all", 0, 0)
    h = LK.PL_new_term_ref(ld)
    while call(gd, ld, "c_begin", 0, 0)
        t = stand(1.0)
        LK.PL_put_float(ld, h, t)
        call(gd, ld, "c_end", 1, h) || println(stderr, "c_end failed")
    end
    println("end")
    exit(0)
end
rows(ARGS[2])
"""

# the program itself, through `main`
const _IO_MAIN =
    _IO_HEAD * raw"""
gd = LK.PL_global_data{T}()
ld = LK.PL_local_data{T}(gd)
exit(LK.main(gd, ld, vcat(["swipl", "-q", "-f", "none", "-F", "none"], ARGS[2:end])))
"""

"A child Julia process of `code`, its standard output in the file `out`, the setting in its environment `on` or not there."
function _io_child(code::String, out::String, args::Vector{String}, on::Bool)
    term = joinpath(@__DIR__, "..", "term_under_test.jl")
    project = dirname(Base.active_project())
    cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4 --project=$project -e $code $term $args`
    cmd = addenv(
        cmd, "LOGICKERNEL_IO_THREAD" => on ? "1" : nothing,
        "LOGICKERNEL_TERM" => "reference"
    )
    return run(
        pipeline(ignorestatus(cmd); stdin=devnull, stdout=out, stderr=stderr); wait=false
    )
end

"Whether `p` ends by itself within `limit` seconds; if not, it is ended."
function _io_ends(p::Base.Process, limit::Float64)::Bool
    timedwait(() -> process_exited(p), limit; pollint=0.02) === :ok && return true
    kill(p, Base.SIGKILL)
    wait(p)
    return false
end

"Print one row of the table, and append it to the file the environment names."
function _io_say(on::Bool, fields...)
    line = join((on ? "on" : "off", LK_TERM_IMPL, fields...), '\t')
    println("  iothr\t", line)
    file = get(ENV, "LOGICKERNEL_IOTHR_TSV", "")
    isempty(file) || open(io -> println(io, line), file, "a")
    return nothing
end

"Print median, lowest and highest of the milliseconds of one row on one side."
function _io_spread(on::Bool, row, mode, ms::Vector{Int}, rels)::Nothing
    sort!(ms)
    println(
        "  iothr spread\t", on ? "on" : "off", '\t', row, '\t', mode, "\tn=", length(ms),
        if isempty(ms)
            ""
        else
            string(
                "\tmedian_ms=", ms[cld(length(ms), 2)], "\tmin_ms=", ms[1], "\tmax_ms=",
                ms[end]
            )
        end,
        '\t', join(unique(rels), ',')
    )
    return nothing
end

"The rows of the measuring program, `_IO_RUNS` processes with the setting `on` or off."
function _io_rows(on::Bool)::Nothing
    seen = Dict((row, mode) => (Int[], String[]) for (row, mode, _) in _IO_WANT)
    for _ in 1:_IO_RUNS
        out = tempname()
        p = _io_child(_IO_ROWS, out, [_IO_PL], on)
        ended = _io_ends(p, 600.0)
        lines = [String.(split(l)) for l in eachline(out)]
        got = Dict((l[1], l[2]) => (l[3], l[4]) for l in lines if length(l) == 4)
        for (row, mode, want) in _IO_WANT
            rel, ms = get(got, (row, mode), ("(none)", "-"))
            _io_say(on, row, mode, want, rel, ms)
            n = tryparse(Int, ms)
            n === nothing || n < 0 || push!(seen[(row, mode)][1], n)
            push!(seen[(row, mode)][2], rel)
            if on || row in _IO_WAITS
                @test (row, mode, rel) == (row, mode, want)
            else
                @test (row, mode) in keys(got)
            end
        end
        _io_say(on, "process", "end", "0", ended ? string(p.exitcode) : "stands", "-")
        @test ended && p.exitcode == 0
        # the setting reached the child, and nothing else turned it on
        @test !isempty(lines) && lines[1][1:2] == ["setting", on ? "on" : "off"]
    end
    for (row, mode, _) in _IO_WANT
        _io_spread(on, row, mode, seen[(row, mode)]...)
    end
    return nothing
end

# swipl 11.1.0: the process ends by the signal within 0.03 s (asked twice), long before the wait of 4 s is over. Here SIGINT is Julia's own
# InterruptException (pl-setup.jl, `_os_signal_sync!`), so only THAT it ends the wait is compared. Julia wakes the event loop and thread 1
# separately (src/signals-unix.c:658-669): with the loop elsewhere, thread 1 sleeps on a condition that a signal does not end.
"SIGINT while thread 1 waits, `_IO_RUNS` processes with the setting `on` or off."
function _io_intdef(on::Bool)::Nothing
    times, rels = Int[], String[]
    for _ in 1:_IO_RUNS
        out = tempname()
        p = _io_child(_IO_MAIN, out, ["-g", "intdef,halt", _IO_PL], on)
        ready =
            timedwait(
                () -> isfile(out) && occursin("ready", read(out, String)),
                300.0;
                pollint=0.02
            ) === :ok
        @test ready
        sleep(0.5)
        t0 = time()
        ready && kill(p, Base.SIGINT)
        ended = _io_ends(p, 30.0)
        ms = round(Int, (time() - t0) * 1000)
        rel = if !ended
            "stands"
        elseif occursin("waited", read(out, String))
            "waited"
        else
            "ended"
        end
        _io_say(on, "intdef", "wait", "ended", rel, ms)
        push!(times, ms)
        push!(rels, rel)
        @test rel in ("ended", "waited", "stands")
        on && @test rel == "ended"
    end
    _io_spread(on, "intdef", "wait", times, rels)
    return nothing
end

if Sys.islinux()
    for on in (false, true)
        @testset "S13IOTHR: waits beside thread 1, the setting $(on ? "on" : "off")" begin
            _io_rows(on)
        end
        @testset "S13IOTHR: SIGINT while thread 1 waits, the setting $(on ? "on" : "off")" begin
            _io_intdef(on)
        end
    end
end

@testset "S13IOTHR: nobody gets the thread unasked" begin
    if get(ENV, LK.IO_THREAD_SETTING, "") != "1"
        @test !LK.start_io_thread()
        Threads.threadid() == 1 && @test !LK.io_loop_elsewhere(0.05)
    end
    @test LK.IO_THREAD_SETTING == "LOGICKERNEL_IO_THREAD"
end
