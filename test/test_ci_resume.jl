# ORIGINAL: the tests of test/ci_resume.jl — no swipl-devel counterpart. No term is built here.
# The child is a function that writes the progress file as test/runtests.jl does; the last testset runs real processes.
using Test

module LKResume
include(joinpath(@__DIR__, "ci_resume.jl"))
end

"A child that runs `units` in order and ends inside those of `enders`: status 134 there, else `clean`."
function _cr_child(units, enders, clean, runs)
    return function (progress)
        push!(runs, String[])
        finished = LKResume.lk_progress(progress)[1]
        for u in units
            u in finished && continue
            LKResume.lk_note(progress, "start", u)
            push!(runs[end], u)
            u in enders && return 134
            LKResume.lk_note(progress, "done", u)
        end
        return clean
    end
end

"`(status, ended, runs, text)` of a group over `units`."
function _cr_group(units, enders, clean; kw...)
    runs, io = Vector{String}[], IOBuffer()
    st, ended = LKResume.lk_run_resuming(
        _cr_child(units, enders, clean, runs), joinpath(mktempdir(), "p.tsv"); io, kw...
    )
    return (st, ended, runs, String(take!(io)))
end

"`(status, cut)` of the shell script `script` (its `\$0` is the progress file) under a limit of one second."
function _cr_watched(script; limit=(l, f) -> 1.0)
    p, cut = joinpath(mktempdir(), "p.tsv"), Dict{String, Float64}()
    st = LKResume.lk_status_watched(`sh -c $script $p`, p, limit, cut; grace=1.0, poll=0.1)
    return (st, cut)
end

const _CR_UNITS = ["a.jl", "b.jl [alt]", "c.jl", "d.jl"]

@testset "a group with no unit that ends the process is one child, its status the group's" begin
    @test _cr_group(_CR_UNITS, [], 0) == (0, String[], [_CR_UNITS], "")
    @test _cr_group(_CR_UNITS, [], 1) == (1, String[], [_CR_UNITS], "")
end

@testset "a unit that ends the process is named, the rest runs, and the group fails" begin
    st, ended, runs, text = _cr_group(_CR_UNITS, ["b.jl [alt]"], 0)
    @test st == 1                                           # the last child answered 0
    @test ended == ["b.jl [alt]"]
    @test runs == [["a.jl", "b.jl [alt]"], ["c.jl", "d.jl"]]        # each unit once
    @test occursin("[unit] b.jl [alt]  ENDED THE PROCESS (status 134)", text)
    st, ended, runs, _ = _cr_group(_CR_UNITS, ["a.jl", "d.jl"], 0)
    @test (st, ended) == (1, ["a.jl", "d.jl"])              # the last unit too: the next child has none left
    @test runs == [["a.jl"], ["b.jl [alt]", "c.jl", "d.jl"], String[]]
end

@testset "the number of children is bounded, and a group cut there fails" begin
    st, ended, runs, _ = _cr_group(_CR_UNITS, _CR_UNITS, 0; most=2)
    @test st == 134 && length(runs) == 2 && ended == _CR_UNITS[1:2]
end

@testset "the exit status of a real process, a signal as 128 + its number" begin
    @test _cr_watched("exit 0")[1] == 0
    @test _cr_watched("exit 3")[1] == 3
    @test _cr_watched("kill -9 \$\$")[1] == 137
end

@testset "the time limit: a unit that stands still is ended, the rest runs, and the group fails" begin
    # (a child started for each part of the list: b stands still, its successor runs c)
    script =
        "case \$(cat \"\$0\" 2>/dev/null) in *b.jl*) printf 'start\\tc.jl\\ndone\\tc.jl\\n' >>\"\$0\";; " *
        "*) printf 'start\\ta.jl\\ndone\\ta.jl\\nstart\\tb.jl [alt]\\n' >>\"\$0\"; exec sleep 60;; esac"
    p, cut, io = joinpath(mktempdir(), "p.tsv"), Dict{String, Float64}(), IOBuffer()
    t0 = time()
    st, ended = LKResume.lk_run_resuming(p; io, cut) do progress
        LKResume.lk_status_watched(
            `sh -c $script $progress`, progress, (l, f) -> 1.0, cut; poll=0.1
        )
    end
    @test time() - t0 < 30
    @test (st, ended) == (1, ["b.jl [alt]"])                # the last child answered 0
    @test cut == Dict("b.jl [alt]" => 1.0)
    @test readlines(p) == [
        "start\ta.jl", "done\ta.jl", "start\tb.jl [alt]", "ended\tb.jl [alt]",
        "start\tc.jl", "done\tc.jl"
    ]
    text = String(take!(io))
    @test occursin("[unit] b.jl [alt]  ENDED BY THE TIME LIMIT (1.0 s)", text)
    @test !occursin("ENDED THE PROCESS", text)
end

@testset "the time limit: SIGTERM first, SIGKILL after the grace time, a status that is never 0" begin
    st, cut = _cr_watched("printf 'start\\ta.jl\\n' >>\"\$0\"; exec sleep 60")
    @test (st, cut) == (143, Dict("a.jl" => 1.0))
    st, cut = _cr_watched(
        "trap '' TERM; printf 'start\\ta.jl\\n' >>\"\$0\"; exec sleep 60"
    )
    @test (st, cut) == (137, Dict("a.jl" => 1.0))
    # a child that answers 0 to SIGTERM
    st, cut = _cr_watched(
        "trap 'exit 0' TERM; printf 'start\\ta.jl\\n' >>\"\$0\"; while :; do sleep 0.1; done"
    )
    @test (st, cut) == (124, Dict("a.jl" => 1.0))
    # …one that stands still after its last unit
    st, cut = _cr_watched(
        "printf 'start\\ta.jl\\ndone\\ta.jl\\n' >>\"\$0\"; exec sleep 60"
    )
    @test st == 143 && isempty(cut)
end

@testset "the time limit counts from the unit's start, and not before the first one" begin
    # three units of 1.2 s each after a start-up of 4 s: none is over 3 s, all together are
    st, cut = _cr_watched(
        "sleep 4; for u in a b c; do printf \"start\\t\$u\\n\" >>\"\$0\"; sleep 1.2; " *
        "printf \"done\\t\$u\\n\" >>\"\$0\"; done";
        limit=(l, f) -> 3.0
    )
    @test st == 0 && isempty(cut)
    # `isfirst` is true for the first unit of the child alone
    firsts = Tuple{String, Bool}[]
    _cr_watched(
        "for u in a b; do printf \"start\\t\$u\\n\" >>\"\$0\"; sleep 0.6; done";
        limit=(l, f) -> (push!(firsts, (l, f)); 30.0)
    )
    @test unique(firsts) == [("a", true), ("b", false)]
end

@testset "a unit's limit: the usual one, more for the first unit, never under twice the file's cost" begin
    costs = Dict("a.jl" => 100.0, "d/b.jl" => 1410.0)
    @test LKResume.lk_unit_limit("a.jl", false, costs) == 600.0
    @test LKResume.lk_unit_limit("a.jl", true, costs) == 1500.0
    @test LKResume.lk_unit_limit("none.jl", false, costs; usual=2.0) == 2.0
    @test LKResume.lk_unit_limit("d/b.jl [alt]", false, costs) == 2820.0
    @test LKResume.lk_unit_limit("d/b.jl", true, costs) == 2820.0
    withenv("LOGICKERNEL_UNIT_LIMIT" => nothing) do
        @test LKResume.lk_usual_limit() == 600.0
    end
    withenv("LOGICKERNEL_UNIT_LIMIT" => "45") do
        @test LKResume.lk_usual_limit() == 45.0
    end
    for bad in ("0", "-1", "x", "Inf")
        withenv("LOGICKERNEL_UNIT_LIMIT" => bad) do
            @test_throws ErrorException LKResume.lk_usual_limit()
        end
    end
end

@testset "test/runtests.jl starts children for a file group only, and never writes a partial unit list" begin
    s = read(joinpath(@__DIR__, "runtests.jl"), String)
    @test occursin(
        "if !isempty(get(ENV, \"LOGICKERNEL_FILE_GROUP\", \"\")) && isempty(LK_PROGRESS)", s
    )
    @test occursin("isempty(out) || !isempty(LK_FINISHED) ||", s)
    @test occursin("println(\"  [unit] \", label, \"  starts\")", s)      # …and names a unit before it runs
end
