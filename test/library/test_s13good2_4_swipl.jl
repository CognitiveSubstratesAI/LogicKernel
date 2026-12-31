# ORIGINAL: chunk 4 of the never-called exports (s13good2_common.jl): packages/semweb, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD2 4: semweb exports with ordinary arguments == swipl" begin
    _g2_check(4)
end
