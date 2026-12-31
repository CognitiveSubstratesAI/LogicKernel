# ORIGINAL: chunk 16 of the never-called exports (s13good2_common.jl): the HTTP server side against an own server, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD3 16: the HTTP server side against an own server == swipl" begin
    _g2_check(16)
end
