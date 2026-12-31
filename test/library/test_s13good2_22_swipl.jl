# ORIGINAL: chunk 22 of the never-called exports (s13good2_common.jl): crypto and ssl with keys made in a temporary folder, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD5 22: crypto and ssl with made keys == swipl" begin
    _g2_check(22)
end
