# ORIGINAL: chunk 10 of the never-called exports (s13good2_common.jl): packages/http and packages/semweb, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD2 10: http and semweb exports with ordinary arguments == swipl" begin
    _g2_check(10)
end
