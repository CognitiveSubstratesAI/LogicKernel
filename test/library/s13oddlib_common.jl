# ORIGINAL: the shared part of test_s13oddlib_*_swipl.jl — the exports of the libraries and of the packages with C code
# with unusual arguments (s13oddlib_rows.pl), the kernel's line per row against swipl 11.1.0's, compared as in
# s13oddargs_common.jl.
# NOT RUN when written: every expectation on the kernel is UNVERIFIED, the gate decides.

include(joinpath(@__DIR__, "s13oddargs_common.jl"))

"Require no differing row in chunk `k`."
function _ol_check(k::Int)
    want = readlines(joinpath(@__DIR__, "test_s13oddlib_$(k)_swipl.out"))
    @test !isempty(want)      # non-vacuity: the file holds its rows
    pl = joinpath(@__DIR__, "s13oddlib_rows.pl")
    differ = cd(mktempdir()) do
        _oa_kernel(_OA, k, want; file="s13oddlib_$(k)", pl, prep=:lprepare, run=:lrow_line)
    end
    differ == 0 || _oa_say("  ", differ, " of ", length(want), " rows differ")
    @test differ == 0
end
