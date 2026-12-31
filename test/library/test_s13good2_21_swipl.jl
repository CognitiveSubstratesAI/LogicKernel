# ORIGINAL: chunk 21 of the never-called exports (s13good2_common.jl): stomp framing, an mqi session and local pengines, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD4 21: stomp framing, an mqi session and local pengines == swipl" begin
    _g2_check(21)
end
