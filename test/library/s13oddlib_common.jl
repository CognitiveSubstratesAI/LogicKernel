# ORIGINAL: the shared part of test_s13oddlib_*_swipl.jl — the exports of the libraries and of the packages with C code
# with unusual arguments (s13oddlib_rows.pl), the kernel's line per row against swipl 11.1.0's, compared as in
# s13oddargs_common.jl.
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.

include(joinpath(@__DIR__, "s13oddargs_common.jl"))

"""
The second lines of chunk `k` that apply in the home `library`: swipl's answers from source (s13oddlib_src.pl) in a home
without .qlf files, none in a home with them. Row number => line.
"""
function _ol_source_lines(k::Int, library::String)::Dict{Int, String}
    also = Dict{Int, String}()
    file = joinpath(@__DIR__, "test_s13oddlib_$(k)_source_swipl.out")
    (isfile(joinpath(library, "lists.qlf")) || !isfile(file)) && return also
    for line in eachline(file)
        also[parse(Int, first(split(line, ' '; limit=2)))] = line
    end
    return also
end

"Require no differing row in chunk `k`."
function _ol_check(k::Int)
    want = readlines(joinpath(@__DIR__, "test_s13oddlib_$(k)_swipl.out"))
    @test !isempty(want)      # non-vacuity: the file holds its rows
    pl = joinpath(@__DIR__, "s13oddlib_rows.pl")
    also = _ol_source_lines(k, joinpath(LK._plhome(), "library"))
    differ = cd(mktempdir()) do
        _oa_kernel(_OA, k, want; pl, prep=:lprepare, run=:lrow_line, also)
    end
    differ == 0 || _oa_say("  ", differ, " of ", length(want), " rows differ")
    @test differ == 0
end
