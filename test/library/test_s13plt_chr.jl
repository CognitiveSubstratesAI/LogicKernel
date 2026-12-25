# ORIGINAL: upstream's own tests of packages/chr (test_chr.pl and Tests/), the files byte for byte the pin's. test_chr.pl
# uses no plunit, so pk_run_test_file does not fit; test_chr/0 fails when a script fails.
# NOT RUN when written (edit-only, S13CHR): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKCHR = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/chr/test_chr.pl [$(nameof(_PKCHR))]" begin
    T = _PKCHR
    dir = joinpath(_PK_PACKAGES, "chr")
    cd(dir) do
        gd = LK.PL_global_data{T}()
        gd.halt_exit = false
        ld = LK.PL_local_data{T}(gd)
        for path in (
            joinpath(_PK_PACKAGES, "chr", "test_chr.pl"),
            joinpath(@__DIR__, "test_s13plt_chr.pl")
        )
            st, ball = LK.load_file!(gd, ld, path)
            @test st === :ok && ball === nothing
        end
        @test _pk_holds(ld, T, lk_sym(T, :test_chr))
        @test _pk_holds(ld, T, lk_sym(T, :pk_chr_scripts_ran))
    end
end
