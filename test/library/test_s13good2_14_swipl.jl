# ORIGINAL: chunk 14 of the never-called exports (s13good2_common.jl): library(redis) against a server written in Prolog, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD3 14: library(redis) against a server written in Prolog == swipl" begin
    _g2_check(14)
end
