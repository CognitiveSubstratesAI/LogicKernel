# ORIGINAL: chunk 18 of the never-called exports (s13good2_common.jl): protobufs, js_write, digest and websocket frames, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD4 18: protobufs, js_write, digest and websocket frames == swipl" begin
    _g2_check(18)
end
