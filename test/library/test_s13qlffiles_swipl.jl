# ORIGINAL: tools/swipl_qlf_files.txt, the files build_home compiles to .qlf, is the list of .qlf files of swipl's installation
# (S13QLFHOME2, audit D-1813 item 3 (b)). test_s13qlffiles_swipl.out is that list as swipl itself gives it (s13qlffiles_gen.sh).
# Both sides are read by one function; a list with one file missing or one file more must be seen.

using Test

# TERM TYPES PER CHUNK: NONE — two text files are compared; no term is built

const _QF_OURS = joinpath(@__DIR__, "..", "..", "tools", "swipl_qlf_files.txt")
const _QF_REF = joinpath(@__DIR__, "test_s13qlffiles_swipl.out")
const _QF_N = 432

"The file names of a list file, one on each line."
_qf_names(file::String) = String[strip(l) for l in eachline(file) if !isempty(strip(l))]

"What the list `ours` lacks of `ref`, what it has beyond it, and what it names twice."
function _qf_compare(ref::String, ours::String)
    want, have = _qf_names(ref), _qf_names(ours)
    twice = sort!(unique(String[n for n in have if count(==(n), have) > 1]))
    return (
        missed=sort!(setdiff(want, have)), extra=sort!(setdiff(have, want)), twice=twice
    )
end

const _QF_SAME = (missed=String[], extra=String[], twice=String[])

@testset "S13QLFHOME: tools/swipl_qlf_files.txt == the .qlf files of swipl's installation" begin
    ref, ours = _qf_names(_QF_REF), _qf_names(_QF_OURS)
    # non-vacuity: both sides hold the whole list
    @test length(ref) == _QF_N && length(ours) == _QF_N
    @test all(endswith(".qlf"), ref) && "library/lists.qlf" in ref
    @test _qf_compare(_QF_REF, _QF_OURS) == _QF_SAME
end

@testset "S13QLFHOME: the check sees a missing file and an extra one (in a copy)" begin
    ours = _qf_names(_QF_OURS)
    mktempdir() do dir
        list = joinpath(dir, "list.txt")
        write(list, join(filter(!=("library/lists.qlf"), ours), '\n'))
        r = _qf_compare(_QF_REF, list)
        @test r != _QF_SAME && r.missed == ["library/lists.qlf"] && isempty(r.extra)
        write(list, join(vcat(ours, "library/s13_planted.qlf"), '\n'))
        r = _qf_compare(_QF_REF, list)
        @test r != _QF_SAME && r.extra == ["library/s13_planted.qlf"] && isempty(r.missed)
        write(list, join(vcat(ours, "library/lists.qlf"), '\n'))
        @test _qf_compare(_QF_REF, list).twice == ["library/lists.qlf"]
    end
end
