# ORIGINAL: upstream's own tests of packages/graphviz (packages-graphviz 339d59372f1e, byte for byte), run by
# test/library/pk_tests_runner.jl. They need the Graphviz version of packages/graphviz/graphviz_offsets.jl; where it is refused the
# file is NOT run (it says so), and test_s13gviz_swipl.jl checks the refusal.
# NOT RUN when written (edit-only, S13GVIZ): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PKGV = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

@testset "packages/graphviz/test_graphviz.pl [$(nameof(_PKGV))]" begin
    @test isfile(joinpath(_PK_PACKAGES, "graphviz", "test_graphviz.pl"))
    ld = LK.PL_local_data{_PKGV}(LK.PL_global_data{_PKGV}())
    if LK.gv_find_library(ld)
        pk_run_test_file(_PKGV, "graphviz", "test_graphviz.pl", :test_graphviz)
    else
        @test LK.PL_exception(ld, 0) != 0
        @info "test_s13plt_graphviz: test_graphviz.pl was NOT run, Graphviz is refused here"
    end
end
