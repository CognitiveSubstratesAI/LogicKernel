# ORIGINAL: chunk 26 of the never-called exports (s13good2_common.jl): paxos, http_openid and pengines over HTTP, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD5 26: paxos, openid, pengines over HTTP == swipl" begin
    _g2_check(26)
end
