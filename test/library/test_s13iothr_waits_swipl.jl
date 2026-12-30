# ORIGINAL: S13IOTHR (audit D-1701 item 1): with a thread of its own for Julia's event loop (LOGICKERNEL_IO_THREAD=1, `start_io_thread`,
# src/pl-main.jl) a Prolog thread's wait ends on time while thread 1 stays inside a C call, as in swipl. No swipl-devel counterpart; the
# rows are test_s13iothr_waits_swipl.pl's and test_s13iothr_waits_swipl.out is swipl 11.1.0's answer to them (three times the same;
# how: c_stand/2 of test_s13iothr_swipl.c, `-g "use_foreign_library('./c_stand.so'),main_swipl,halt"`).
# test/library/test_s13iothr_waits_swipl.jl
# The kernel runs in child processes, on the reference term type: the setting and the thread are the process's. The setting is put into
# or taken out of each child's environment here, so the file needs nothing from its caller.
# MEASURED, printed into the job's log (lines `iothr waits`): each wait ROUNDS times with the setting off and on: median, lowest and highest
# milliseconds and the relations seen. Only the side with the setting on is compared with swipl; off is the kernel's default, which is
# late where the wait needs the loop.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — processes, threads and Julia's event loop; no term layer of its own
include(joinpath(@__DIR__, "..", "child_run.jl"))
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _IW_PL = joinpath(@__DIR__, "test_s13iothr_waits_swipl.pl")
const _IW_WANT = [
    String.(split(l)) for
    l in readlines(joinpath(@__DIR__, "test_s13iothr_waits_swipl.out"))
]

const _IW_HEAD = raw"""
using Test, LogicKernel
const LK = LogicKernel
include(ARGS[1])                                    # `lk_sym`
const T = LK.DefaultTerm
const BARE = ["swipl", "-q", "-f", "none", "-F", "none"]
database() = (gd = LK.PL_global_data{T}(); (gd, LK.PL_local_data{T}(gd)))
"""

# the waits: this process is the embedding program that stands in its own C call between two calls of the kernel
const _IW_ROWS =
    _IW_HEAD * raw"""
function call(gd, ld, name, arity, h)
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, Symbol(name))), arity, LK.MODULE_user(gd))
    proc === nothing && error("$name/$arity is not there")
    return LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, h)
end
"Thread 1 inside a C call for `s` seconds, whatever signal comes."
function stand(s)
    stop = time() + s
    while (left = stop - time()) > 0
        @ccall gc_safe = true usleep((floor(Int, left * 1.0e6) + 1)::Cuint)::Cint
    end
end
function round_of(gd, ld, h, seconds)
    while call(gd, ld, "c_begin", 0, 0)
        stand(seconds)
        LK.PL_put_integer(ld, h, 0)
        call(gd, ld, "c_end", 1, h) || println(stderr, "c_end failed")
    end
end
function rows(pl)
    on = LK.start_io_thread()
    println("setting ", on ? "on" : "off")
    gd, ld = database()
    LK.PL_initialise!(gd, ld, vcat(BARE, pl); os_signals=true) || exit(3)
    h = LK.PL_new_term_ref(ld)
    a = LK.PL_new_term_ref(ld)
    for (quiet, seconds) in (("quiet", 0.001), ntuple(_ -> ("loud", 3.0), 5)...)
        LK.PL_put_atom(ld, a, lk_sym(T, Symbol(quiet)))
        call(gd, ld, "p_round", 1, a) || println(stderr, "p_round failed")
        round_of(gd, ld, h, seconds)
    end
    call(gd, ld, "order", 0, 0) || println(stderr, "order failed")
    println("end")
    exit(0)
end
rows(ARGS[2])
"""

# who gets the thread: each line says whether a thread other than thread 1 runs the loop
const _IW_HOST =
    _IW_HEAD * raw"""
elsewhere() = LK.io_loop_elsewhere(0.05)
println("loaded ", elsewhere())
gd, ld = database()
LK.PL_initialise!(gd, ld, BARE; os_signals=false) || exit(3)
println("initialised ", elsewhere())
gd2, ld2 = database()
gd2.halt_exit = false
LK.main(gd2, ld2, vcat(BARE, ["-g", "true", "-t", "halt"]); os_signals=false)
println("embedded_main ", elsewhere())
"""

# the program itself, through `main`: asked when the process ends
const _IW_MAIN =
    _IW_HEAD * raw"""
atexit(() -> (println("main ", LK.io_loop_elsewhere(0.5)); flush(stdout)))
gd, ld = database()
exit(LK.main(gd, ld, vcat(BARE, ["-g", "true", "-t", "halt"])))
"""

# the new thread blocks the four signals that thread 1 had unblocked when it was made: thread 1 alone leaves SIGUSR1 unblocked
const _IW_MASK =
    _IW_HEAD * raw"""
usr1 = LK.OS_SIGNALS_LISTENED[4]
open_in() = count(readdir("/proc/self/task")) do tid
    line = only(filter(startswith("SigBlk:"), readlines("/proc/self/task/$tid/status")))
    (parse(UInt64, split(line)[2]; base=16) >> (usr1 - 1)) & 1 == 0
end
LK._os_signals_listener!(false)
println("before ", open_in())
println("started ", LK.start_io_thread())
println("after ", open_in())
println("first_still_open ", !LK._os_sigmask(1, usr1))
"""

"The lines a child Julia of `code` prints, with `LOGICKERNEL_IO_THREAD` as `setting` in its environment (`nothing`: not there)."
function _iw_child(
    name::String, code::String, args::Vector{String}=String[];
    setting::Union{Nothing, String}="1"
)::Vector{String}
    project = dirname(Base.active_project())
    term = joinpath(@__DIR__, "..", "term_under_test.jl")
    cmd = `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --threads=4,1 --project=$project -e $code $term $args`
    return split(
        lk_read_child(
            name,
            addenv(
                cmd, "LOGICKERNEL_IO_THREAD" => setting, "LOGICKERNEL_TERM" => "reference"
            );
            seconds=600.0,
            stdin=devnull
        ),
        '\n';
        keepempty=false
    )
end

const _IW_ROUNDS = 5

"Print the measured rows of one side: median, lowest and highest milliseconds of each row and the relations seen."
function _iw_say(side::String, lines)::Nothing
    for (row, _) in _IW_WANT
        row == "order" && continue
        mine = [l for l in lines if length(l) == 3 && l[1] == row]
        ms = sort!([parse(Int, l[3]) for l in mine])
        isempty(ms) &&
            (println("  iothr waits\t", side, '\t', row, "\tNO ANSWER"); continue)
        println(
            "  iothr waits\t", side, '\t', row, "\tn=", length(ms), "\tmedian_ms=",
            ms[cld(length(ms), 2)],
            "\tmin_ms=", ms[1], "\tmax_ms=", ms[end], '\t',
            join(unique(l[2] for l in mine), ',')
        )
    end
    for l in lines
        length(l) == 2 && l[1] == "order" &&
            println("  iothr waits\t", side, "\torder\t", l[2], " of 50")
    end
    return nothing
end

# (Linux only: usleep, /bin/sh, unix:kill/2, /proc.)
Sys.islinux() && @testset "S13IOTHR: a wait of 0.3 s ends beside a C call of 3 s" begin
    for (side, setting) in (("off", nothing), ("on", "1"))
        lines = [
            String.(split(l)) for
            l in _iw_child("S13IOTHR waits $side", _IW_ROWS, [_IW_PL]; setting)
        ]
        _iw_say(side, lines)
        @test !isempty(lines) && lines[1] == ["setting", side] && lines[end] == ["end"]
        for (row, want) in _IW_WANT
            answers = [l[2] for l in lines if length(l) >= 2 && l[1] == row]
            if row == "order"
                @test (side, row, answers) == (side, row, [want])      # the default serves the signal too
            elseif side == "on"
                @test (side, row, answers) == (side, row, fill(want, _IW_ROUNDS))
            else
                @test (side, row, length(answers)) == (side, row, _IW_ROUNDS)
            end
        end
    end
    @test length(_IW_WANT) == 10
end

Sys.islinux() &&
    @testset "S13IOTHR: a host that only loads the kernel keeps its event loop" begin
        @test _iw_child("S13IOTHR host", _IW_HOST) ==
            ["loaded false", "initialised false", "embedded_main false"]
    end

Sys.islinux() &&
    @testset "S13IOTHR: the program that main starts has the loop on its own thread" begin
        @test _iw_child("S13IOTHR main", _IW_MAIN) == ["main true"]
    end

@testset "S13IOTHR: the loop's thread blocks the listened signals" begin
    # how many of the runtime's own threads leave SIGUSR1 open before the loop starts depends on the Julia build (1 and 2 seen): the
    # loop's thread adds none
    if Sys.islinux()
        got = _iw_child("S13IOTHR mask", _IW_MASK)
        before = match(r"^before ([1-9][0-9]*)$", first(got))
        @test before !== nothing
        n = before === nothing ? "?" : before[1]
        @test got == ["before $n", "started true", "after $n", "first_still_open true"]
    end
end
