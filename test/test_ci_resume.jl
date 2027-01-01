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

@testset "a child that has grown too large hands over: each unit once, no failure of its own" begin
    # `sizes` is the resident size after each unit, `sts` the status of each child
    function group(sizes, sts; kw...)
        runs, io, p = Vector{String}[], IOBuffer(), joinpath(mktempdir(), "p.tsv")
        st, ended = LKResume.lk_run_resuming(p; io, kw...) do progress
            push!(runs, String[])
            finished = LKResume.lk_progress(progress)[1]
            for u in _CR_UNITS
                u in finished && continue
                isempty(runs[end]) ||
                    !LKResume.lk_hand_over(
                        progress, 100; resident=() -> sizes[runs[end][end]]
                    ) ||
                    break
                LKResume.lk_note(progress, "start", u)
                push!(runs[end], u)
                sizes[u] < 0 && return 137                  # (the unit ends the process)
                LKResume.lk_note(progress, "done", u)
            end
            return sts[length(runs)]
        end
        return (st, ended, runs, String(take!(io)), p)
    end
    a, b, c, d = _CR_UNITS
    small = Dict(a => 100, b => 100, c => 100, d => 900)
    @test group(small, [0])[1:4] == (0, String[], [_CR_UNITS], "")     # at the limit, and after the last unit: none
    grown = Dict(a => 1, b => 200 * 2^20, c => 1, d => 1)
    st, ended, runs, text, p = group(grown, [0, 0])
    @test (st, ended, runs) == (0, String[], [[a, b], [c, d]])
    @test occursin("HANDOVER at 200 MB (status 0)", text)
    @test readlines(p)[5] == "handover\t200 MB"
    @test LKResume.lk_progress(p) == (Set(_CR_UNITS), String[])
    # a failure of either child is the group's
    @test group(grown, [1, 0])[1] == 1
    @test group(grown, [0, 1])[1] == 1
    # a child that dies before its first note ends the group; the handover before it is not read again
    p = joinpath(mktempdir(), "p.tsv")
    n = Ref(0)
    st, _ = LKResume.lk_run_resuming(p; io=IOBuffer()) do progress
        n[] += 1
        n[] == 1 || return 139
        foreach(w -> LKResume.lk_note(progress, w, a), ("start", "done"))
        LKResume.lk_hand_over(progress, 0) ? 0 : 1
    end
    @test (st, n[]) == (139, 2)
    # a unit that ends the process after a handover is named as before
    st, ended, runs, _ = group(merge(grown, Dict(c => -1)), [0, 0, 0])
    @test (st, ended, runs) == (1, [c], [[a, b], [c], [d]])
    # units left when the number of children is used up: never 0
    @test group(Dict(u => 200 for u in _CR_UNITS), zeros(Int, 4); most=2)[1:2] ==
        (1, String[])
end

@testset "a handover: no progress file, and a size that a collection brings down" begin
    @test !LKResume.lk_hand_over("", 0)
    p, sizes = joinpath(mktempdir(), "p.tsv"), [200, 50]
    @test !LKResume.lk_hand_over(p, 100; resident=() -> popfirst!(sizes))
    @test isempty(sizes) && !isfile(p) && !LKResume.lk_handed_over(p)
end

@testset "the resident size and its limit" begin
    statm = joinpath(mktempdir(), "statm")
    write(statm, "9000 300 20 1 0 5 0\n")
    @test LKResume.lk_resident(statm) == 300 * ccall(:getpagesize, Cint, ())
    @test 0 < LKResume.lk_resident(statm * "x") <= Sys.maxrss()
    @test 2^24 < LKResume.lk_resident() < Sys.total_memory()
    withenv("LOGICKERNEL_RESIDENT_LIMIT" => nothing) do
        @test LKResume.lk_resident_limit() == Sys.total_memory() ÷ 2
    end
    withenv("LOGICKERNEL_RESIDENT_LIMIT" => "3000") do
        @test LKResume.lk_resident_limit() == 3000 * 2^20
    end
    for bad in ("0", "-1", "x", "1.5")
        withenv("LOGICKERNEL_RESIDENT_LIMIT" => bad) do
            @test_throws ErrorException LKResume.lk_resident_limit()
        end
    end
end

@testset "the unit list of a group that handed over: every child's units, the counts summed" begin
    p = joinpath(mktempdir(), "p.tsv")
    LKResume.lk_keep_rows(p, ["ran\ta.jl\t3\t0\t1.5", "stats\t1\t20\t300"])
    LKResume.lk_keep_rows(p, ["ran\tb.jl [alt]\t4\t1\t2.0", "stats\t1000\t5\t6"])
    @test LKResume.lk_joined_rows(p) ==
        ["ran\ta.jl\t3\t0\t1.5", "ran\tb.jl [alt]\t4\t1\t2.0", "stats\t1001\t25\t306"]
    @test !LKResume.lk_any_ended(p)
    foreach(w -> LKResume.lk_note(p, w, "a.jl"), ("start", "done"))
    @test !LKResume.lk_any_ended(p)
    LKResume.lk_note(p, "ended", "b.jl [alt]")
    @test LKResume.lk_any_ended(p)
end

@testset "a progress file read while its last line is being written: the finished lines count" begin
    p = joinpath(mktempdir(), "p.tsv")
    for (text, want) in (
        ("", (Set{String}(), String[])),
        ("sta", (Set{String}(), String[])),
        ("start\ta.jl\ndo", (Set{String}(), ["a.jl"])),
        ("start\ta.jl\ndone\ta.jl", (Set{String}(), ["a.jl"])),
        ("start\ta.jl\ndone\ta.jl\nhand", (Set(["a.jl"]), String[])),
        ("start\ta.jl\ndone\ta.jl\nstart\tb.jl [alt]\n", (Set(["a.jl"]), ["b.jl [alt]"]))
    )
        write(p, text)
        @test LKResume.lk_progress(p) == want
    end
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
    @test occursin("isempty(out) || handed_over[] || lk_any_ended(LK_PROGRESS) ||", s)
    @test occursin("!isempty(ran_rows) && lk_hand_over(LK_PROGRESS, LK_RESIDENT_LIMIT)", s)      # …one unit a child at least
    @test occursin("write_junit(LK_TS, LK_JUNIT; go_on=(!isempty(LK_FINISHED)))", s)
    @test occursin("println(\"  [unit] \", label, \"  starts\")", s)      # …and names a unit before it runs
end
