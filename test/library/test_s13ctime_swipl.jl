# ORIGINAL: a differential of library(time) (packages/clib/time.c, time.pl) against swipl.
# test/library/test_s13ctime_swipl.jl — call_with_time_limit/2,3, alarm/3,4, install_alarm/1, uninstall_alarm/1,
# remove_alarm/1, current_alarm/4 through ONE program (test_s13ctime_swipl.pl: row(Name, Line)). The expected lines
# below are swipl 10.1.20's answers, k22 to k27 those of the clib C of 10.1.21 (packages-clib 5ff56f1) (2026-12-22; k18-k20: S13PAUSE, an interruptible sleep/1 and on_alarm); an alarm's printed address is left out of the rows. The times are
# short: k18 and k19 compare a duration with a wide bound; a loop row ends only when its alarm fires. In k20 the
# first goal's exception is gone once the second goal calls a foreign predicate (swipl warns "did not clear");
# the rare answer 0-first of both engines is tried again in the program (see there).
#
# NOT RUN when written (edit-only, S13CTIME).

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
const _CT_PL = joinpath(@__DIR__, "test_s13ctime_swipl.pl")

const _CT_WANT = [
    "k01" => "ok-A",
    "k02" => "time_limit_exceeded",
    "k03" => "time_limit_exceeded",
    "k04" => "time_limit_exceeded(here)",
    "k05" => "no",
    "k06" => "[]",
    "k07" => "[scheduled-writeln(x)]",
    "k08" => "alarm-removed",
    "k09" => "install-alarm-'already installed'",
    "k10" => "type_error(alarm,foo)-get_timer/1",
    "k11" => "type_error(number,a)",
    "k12" => "uninstantiation_error(x)",
    "k13" => "[scheduled]-[scheduled]-[]",
    "k14" => "[a,b]",
    "k15" => "1-[]",
    "k16" => "[done]",
    "k17" => "alarm-removed",
    "k18" => "time_limit_exceeded-fast",
    "k19" => "2-full",
    "k20" => "3-none",
    "k21" => "[no,no,no,yes(A)]",
    "k22" => "[domain_error(time,1.5NaN),domain_error(time,1.5NaN),domain_error(time,1.5NaN),domain_error(time,1.5NaN)]",
    "k23" => "[0.0,0.0,0.0,0.25,1.0e+15,4.0e+18]",
    "k24" => "install-alarm-'already installed'-same",
    "k25" => "later",
    "k26" => "[0,0]",
    "k27" => "far",
    # KNOWN DIFFERENCE: the latest time is LONG_MAX seconds; upstream's conversion of 2^63 to a `long` is undefined
    "l01" => "9223372036854776000.0-scheduled",
    "l02" => "9223372036854776000.0-scheduled",
    "d01" => "[]"                                      # on `Serror`, not on `user_error`: see the row below
]

"The goal `user:row(name, L)`, `L` a variable."
function _ct_goal(::Type{T}, name::String)::T where {T}
    g = LK.mk_expr(
        T, T[lk_sym(T, :row), lk_sym(T, Symbol(name)), lk_var(T, UInt64(1))]
    )
    return LK.mk_expr(T, T[lk_sym(T, Symbol(":")), lk_sym(T, :user), g])
end

"What `f()` writes to `Serror`, the process's error stream (`Sdprintf`; the descriptor 2 of swipl)."
function _ct_serror(f, ld)::String
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    old = ld.S__iob[LK.SNO_USER_ERROR + 1]
    ld.S__iob[LK.SNO_USER_ERROR + 1] = s
    try
        f()
    finally
        ld.S__iob[LK.SNO_USER_ERROR + 1] = old
    end
    LK.Sclose(s)
    b = bufp[]
    return b === nothing ? "" : String(b[1:sizep[]])
end

@testset "S13CTIME: library(time) == swipl's answers, through a program" begin
    gd = LK.PL_global_data{_CT}()
    ld = LK.PL_local_data{_CT}(gd)
    st, ball = LK.load_file!(gd, ld, _CT_PL)
    @test st === :ok && ball === nothing
    for (name, want) in _CT_WANT
        got = String[]
        for a in LK.query_answers(ld, _ct_goal(_CT, name))
            push!(got, LK.sym_text(LK.child(LK.child(a, 3), 3)))
        end
        got == [want] || println(stderr, "  ", name, " kernel: ", got, "\n  want: ", want)
        @test got == [want]
    end
    # swipl prints this line on the descriptor 2 (`Sdprintf`)
    text = _ct_serror(() -> collect(LK.query_answers(ld, _ct_goal(_CT, "d01"))), ld)
    @test "insertEvent(4000000000.250000)" in split(text, '\n')
    LK.cleanup(gd, ld)
    @test gd.time_schedule.first === nothing
    @test !(@atomic gd.time_schedule.scheduler_running)
end

# ORIGINAL (S13PAUSE): time.c's `PL_on_halt(cleanup)`; `PL_cleanup` calls `cleanup` here. LK only: the state of the
# schedule is not visible to a swipl program.
@testset "S13PAUSE: halt removes the alarms and ends the scheduler" begin
    gd = LK.PL_global_data{_CT}()
    ld = LK.PL_local_data{_CT}(gd)
    st, ball = LK.load_file!(gd, ld, _CT_PL)
    @test st === :ok && ball === nothing
    for _ in LK.query_answers(ld, _ct_goal(_CT, "h01"))
    end
    @test gd.time_schedule.first !== nothing
    @test @atomic gd.time_schedule.scheduler_running
    @test LK.PL_cleanup(gd, ld, 0) == LK.PL_CLEANUP_SUCCESS
    @test gd.time_schedule.first === nothing
    @test !(@atomic gd.time_schedule.scheduler_running)
end

@testset "S13CTIME: the event list is ordered on time, equal times in insertion order" begin
    s = LK.clib_schedule{_CT}()
    ev(n, at) = LK.clib_event{_CT}(
        n, LK.word(0), nothing, 0, nothing, nothing, 0, LK.EV_MAGIC, at, 0
    )
    a, b, c, d = ev(1, 20), ev(2, 10), ev(3, 20), ev(4, 30)
    for e in (a, b, c, d)
        @test LK.insertEvent(s, e) == 1
    end
    order() = (l=Int[]; e=s.first; while e !== nothing
            push!(l, e.serial)
            e = e.next
        end; l)
    @test order() == [2, 1, 3, 4]
    @test LK.insertEvent(s, c) == LK.CLIB_TIME_PERMISSION
    LK.unlinkEvent(s, b)
    LK.unlinkEvent(s, b)                                # not linked: no change
    @test order() == [1, 3, 4]
    a.flags |= LK.EV_DONE
    @test LK.nextEvent(s) === c
    LK.freeEvent(LK.PL_local_data{_CT}(LK.PL_global_data{_CT}()), s, c)
    @test order() == [1, 4] && (c.flags & LK.EV_REMOVED) != 0
end

# what swipl runs over the same program
const _CT_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
# (k22 to k24 and k26: 10.1.20 answers otherwise)
const _CT_DRIVER = raw"""
main :- current_prolog_flag(argv, [P]), consult(P),
    forall(( ( between(1, 21, I) ; I = 25 ; I = 27 ), format(atom(N), "k~|~`0t~d~2+", [I]), row(N, L) ),
           format("~w ~w~n", [N, L])).
"""

@testset "S13CTIME oracle: swipl gives the expected lines again" begin
    pinned = filter(_CT_WANT) do (n, _)
        n[1] == 'k' && !(n in ("k22", "k23", "k24", "k26"))
    end
    @test length(pinned) == 23
    if _CT_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: the expected lines above)"
    else
        drv = joinpath(mktempdir(), "drv.pl")
        write(drv, _CT_DRIVER)
        cmd = `$(_CT_SWIPL) -f none -q -g main -t halt $drv -- $(_CT_PL)`
        live = split(
            chomp(read(pipeline(cmd; stdin=devnull, stderr=devnull), String)), '\n'
        )
        @test live == [n * " " * w for (n, w) in pinned]
    end
end
