# ORIGINAL: counts the range-edge guards of the TAG1 branch (audit D-1501 item 2); upstream has no test for a guard that the pin move removes again.
# test/core_lang/test_tagged_range_guard_count.jl — the 10 live-swipl differential files whose range-edge rows expect swipl's af9e2e7e tagged range
# (+-2^55) skip those rows through `lk_range_edge_skip` (test/term_under_test.jl) while the live swipl still has the range of the pin 18168e629eab
# (swipl 10.1.20, +-2^56). The skip must never read as green evidence for the range edge, so it is COUNTED here, and the count can fail both ways:
#   * tools/SWIPL_VERSION names 18168e629eab: exactly 10 files hold the guard, and exactly those 10 skip;
#   * tools/SWIPL_VERSION names af9e2e7e: exactly 0 files skip (the live swipl has the branch's range, or the guards are gone).
# A guard that never skips, always skips, or skips for the wrong files fails one of the two. The guards and this file come out in the pin-move step.
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — builds no term: it reads the test files, tools/SWIPL_VERSION and the live swipl's range
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _TG_TEST_DIR = normpath(joinpath(@__DIR__, ".."))
const _TG_PIN_FILE = normpath(joinpath(@__DIR__, "..", "..", "tools", "SWIPL_VERSION"))
const _TG_OLD_PIN = "18168e629eab"
const _TG_NEW_PIN = "af9e2e7e"
# the 10 files, by name (the 7 of D-1501 item 2, the random-number rows, and the two writers' '$VAR'(N) rows)
const _TG_GUARDED = [
    "test_arith_random_swipl.jl",
    "test_body_code_swipl.jl", "test_flag_swipl.jl", "test_head_code_swipl.jl",
    "test_numbervars_cells.jl", "test_portable_smallint_swipl.jl",
    "test_read_dict_swipl.jl", "test_record_swipl.jl",
    "test_write_family_swipl.jl", "test_write_swipl.jl"
]
# a call of the guard that is not in a comment
const _TG_GUARD_RX = r"^[^#\n]*lk_range_edge_skip\(\s*@__FILE__"m

"The pin's commit, as tools/SWIPL_VERSION writes it (`commit:` line)."
function _tg_pin_commit(text::AbstractString)::String
    m = match(r"^commit:\s*([0-9a-f]+)"m, text)
    return m === nothing ? "" : String(m[1])
end

"How many files must skip at the pin `commit`: 10 at the old pin, 0 at the new one, `nothing` at any other."
function _tg_expected(commit::AbstractString)::Union{Nothing, Int}
    startswith(commit, _TG_OLD_PIN) && return length(_TG_GUARDED)
    startswith(commit, _TG_NEW_PIN) && return 0
    return nothing
end

"The test files under `dir` that hold a call of the guard, this file excepted."
function _tg_guarded_files(dir::AbstractString)::Vector{String}
    out = String[]
    for (d, _, files) in walkdir(dir), f in files
        (startswith(f, "test_") && endswith(f, ".jl")) || continue
        f == basename(@__FILE__) && continue
        path = joinpath(d, f)
        occursin(_TG_GUARD_RX, read(path, String)) && push!(out, path)
    end
    return sort!(out)
end

@testset "the reason names the swipl version and the range it saw" begin
    blo, bhi = -(Int64(1) << 55), (Int64(1) << 55) - 1
    old = ("10.1.20", -(Int64(1) << 56), (Int64(1) << 56) - 1)
    r = lk_range_edge_reason(old, blo, bhi)
    @test r isa String
    @test occursin("10.1.20 tagged range +-2^56", r)
    @test occursin("+-2^55", r)
    @test occursin("min_tagged_integer -72057594037927936", r)
    # the branch's own range: no reason, whatever the version string says
    @test lk_range_edge_reason(("11.1.0", blo, bhi), blo, bhi) === nothing
    @test lk_range_edge_reason(("10.1.20", blo, bhi), blo, bhi) === nothing
    # either bound alone differing gives a reason (a guard that compared one bound would pass the other)
    @test lk_range_edge_reason(("x", blo, bhi + 1), blo, bhi) isa String
    @test lk_range_edge_reason(("x", blo - 1, bhi), blo, bhi) isa String
    @test lk_range_name(blo, bhi) == "+-2^55" && lk_range_name(old[2], old[3]) == "+-2^56"
    @test lk_range_name(Int64(-5), Int64(9)) == "[-5, 9]"
    @test lk_range_name(Int64(-10), Int64(9)) == "[-10, 9]"      # -lo is not a power of two
    @test lk_range_name(Int64(-5), Int64(7)) == "[-5, 7]"        # hi + 1 is, lo is not its negative
    # the skip itself: it follows the reason and the row's own `edge` test, and is recorded per file
    empty!(LK_RANGE_EDGE_SKIPS)
    @test !lk_range_edge_skip("a/x.jl", "r1", nothing)
    @test !lk_range_edge_skip("a/x.jl", "r1", "a reason"; edge=false)
    @test isempty(LK_RANGE_EDGE_SKIPS)
    @test lk_range_edge_skip("a/x.jl", "r1", "a reason")
    @test lk_range_edge_skip("b/x.jl", "r2", "a reason"; edge=true)
    @test lk_range_edge_skip("a/y.jl", "r1", "a reason")
    @test sort!(collect(keys(LK_RANGE_EDGE_SKIPS))) == ["x.jl", "y.jl"]
    @test lk_range_edge_skip("a/x.jl", "r1", "a reason")            # a row seen twice is listed once
    @test LK_RANGE_EDGE_SKIPS["x.jl"] == ["r1", "r2"]
    empty!(LK_RANGE_EDGE_SKIPS)
    # the edge band: an integer literal in exactly one of the two ranges (+-2^56 as swipl 10.1.20, +-2^55 as the branch)
    olo, ohi = -(Int64(1) << 56), (Int64(1) << 56) - 1
    band(t) = lk_range_edge_in_band(t, olo, ohi, blo, bhi)
    @test band("h_smallint(i:36028797018963968)") && band("i:72057594037927935")
    @test band("i:-36028797018963969") && band("f(-72057594037927936)")
    @test band("X = 36028797018963968.") && band("[1, 36028797018963968]")
    @test !band("i:36028797018963967") && !band("i:-36028797018963968")   # in both
    @test !band("i:72057594037927936") && !band("i:-72057594037927937")   # in neither
    @test !band("1.36028797018963968") && !band("a36028797018963968")     # a float, a word
    @test !band("36028797018963968x") && !band("36028797018963968.5") && !band("")
    @test !lk_range_edge_in_band("i:36028797018963968", blo, bhi, blo, bhi)   # the same range twice
    # a row id is the whole first word: t_r1 is not t_r17
    @test lk_range_edge_drop_rows(["t_r1 a", "t_r17 b", "t_r19 c"], ("t_r17",)) ==
        ["t_r1 a", "t_r19 c"]
    @test lk_range_edge_drop_rows(["t_r1 a", "t_r17 b"], ("t_r1",)) == ["t_r17 b"]
end

@testset "the pin names the number of files that must skip" begin
    commit = _tg_pin_commit(read(_TG_PIN_FILE, String))
    @test !isempty(commit)
    @test _tg_expected(commit) !== nothing          # a pin this file does not know is a failure, not a pass
    @test _tg_expected(_TG_OLD_PIN * "9999") == 10
    @test _tg_expected(_TG_NEW_PIN * "d0ee") == 0
    @test _tg_expected("0123456789ab") === nothing
    @test _tg_pin_commit("commit: 18168e629eab641c\nplunit: x\n") == "18168e629eab641c"
    @test _tg_pin_commit("version: 10.1.20\n") == ""
end

@testset "the 10 files hold the guard at the old pin" begin
    commit = _tg_pin_commit(read(_TG_PIN_FILE, String))
    files = _tg_guarded_files(_TG_TEST_DIR)
    if startswith(commit, _TG_OLD_PIN)
        @test length(files) == 10
        @test sort(basename.(files)) == sort(_TG_GUARDED)
    else
        # at the new pin the guards may still be there (harmless) or already gone (the pin-move step removes them)
        @test all(f -> basename(f) in _TG_GUARDED, files)
    end
end

@testset "the number of files that skip is 10 at the old pin and 0 at the new one" begin
    commit = _tg_pin_commit(read(_TG_PIN_FILE, String))
    expected = _tg_expected(commit)
    seen = lk_swipl_tagged_range()
    if seen === nothing
        @warn "TAGGED RANGE GUARD COUNT NOT RUN: no live swipl here (LOGICKERNEL_NO_SWIPL=1 or `swipl` is not on PATH): the range-edge rows did not run either."
        @test get(ENV, "LOGICKERNEL_REQUIRE_SWIPL", "") != "1"
    else
        files = _tg_guarded_files(_TG_TEST_DIR)
        empty!(LK_RANGE_EDGE_SKIPS)
        for f in files
            lk_range_edge_skip(f, "count row a")
            lk_range_edge_skip(f, "count row b")
        end
        skipped = sort!(collect(keys(LK_RANGE_EDGE_SKIPS)))
        # the rows of a file are kept apart: two rows, two entries, one file
        @test all(v -> length(v) == 2, values(LK_RANGE_EDGE_SKIPS))
        @warn "TAGGED RANGE GUARD COUNT: $(length(skipped)) file(s) skip their range-edge rows at swipl $(seen[1]) (pin commit $commit; expected $expected)"
        @test expected !== nothing
        @test length(skipped) == expected
        if expected == 10
            @test skipped == sort(_TG_GUARDED)
        end
    end
end
