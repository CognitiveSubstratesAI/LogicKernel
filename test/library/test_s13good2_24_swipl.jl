# ORIGINAL: chunk 24 of the never-called exports (s13good2_common.jl): the rest of backcomp, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD5 24: backcomp == swipl" begin
    _g2_check(24)
end
