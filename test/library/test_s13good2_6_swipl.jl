# ORIGINAL: chunk 6 of the never-called exports (s13good2_common.jl): the home library, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD2 6: home library exports with ordinary arguments == swipl" begin
    _g2_check(6)
end
