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
    @test LKResume.lk_status(`sh -c 'exit 0'`) == 0
    @test LKResume.lk_status(`sh -c 'exit 3'`) == 3
    @test LKResume.lk_status(`sh -c 'kill -9 $$'`) == 137
end

@testset "test/runtests.jl starts children for a file group only, and never writes a partial unit list" begin
    s = read(joinpath(@__DIR__, "runtests.jl"), String)
    @test occursin(
        "if !isempty(get(ENV, \"LOGICKERNEL_FILE_GROUP\", \"\")) && isempty(LK_PROGRESS)", s
    )
    @test occursin("isempty(out) || !isempty(LK_FINISHED) ||", s)
end
