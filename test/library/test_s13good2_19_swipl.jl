# ORIGINAL: chunk 19 of the never-called exports (s13good2_common.jl): archive read, write and extract, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD4 19: archive read, write and extract == swipl" begin
    _g2_check(19)
end
