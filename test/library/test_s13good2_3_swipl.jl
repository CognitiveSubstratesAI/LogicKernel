# ORIGINAL: chunk 3 of the never-called exports (s13good2_common.jl): packages/ssl crypto, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD2 3: crypto exports with ordinary arguments == swipl" begin
    _g2_check(3)
end
