# ORIGINAL: the upstream tests of packages/paxos, unchanged, through s13plpk_upstream.pl (S13PLPK).
# Expected from swipl 10.1.13 with the library files of packages/paxos (the pin's own build has no packages):
# swipl: the harness loads. Its scenarios spawn node processes and are driven by hand (test/README.md); only the load is run.
# NOT RUN when written (edit-only, S13PLPK): every expectation on the kernel is UNVERIFIED: gate decides.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _PK = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

include(joinpath(@__DIR__, "s13plpk_upstream.jl"))

@testset "the upstream tests of packages/paxos [$(nameof(_PK))]" begin
    want = String["paxos true"]
    got = _pk_kernel(_PK, Symbol[:paxos])
    for (g, w) in zip(got, want)
        g == w || println("got  ", g, "\nwant ", w)
    end
    @test got == want
end
