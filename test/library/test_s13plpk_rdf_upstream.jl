# ORIGINAL: the upstream tests of packages/RDF, unchanged, through s13plpk_upstream.pl (S13PLPK).
# Expected from swipl 10.1.13 with the library files of packages/RDF (the pin's own build has no packages):
# swipl: both rows `true` (suite/1 over 40 files twice, 12 of 12 write tests).
# NOT RUN when written (edit-only, S13PLPK): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

include(joinpath(@__DIR__, "s13plpk_upstream.jl"))

@testset "the upstream tests of packages/RDF [$(nameof(_PK))]" begin
    want = String["rdf_suite true", "rdf_write true"]
    got = _pk_kernel(_PK, Symbol[:rdf_suite, :rdf_write])
    for (g, w) in zip(got, want)
        g == w || println("got  ", g, "\nwant ", w)
    end
    @test got == want
end
