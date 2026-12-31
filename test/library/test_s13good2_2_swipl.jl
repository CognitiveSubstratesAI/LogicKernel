# ORIGINAL: chunk 2 of the never-called exports (s13good2_common.jl): packages/sgml, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD2 2: sgml exports with ordinary arguments == swipl" begin
    _g2_check(2)
end
