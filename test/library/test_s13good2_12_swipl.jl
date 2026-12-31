# ORIGINAL: chunk 12 of the never-called exports (s13good2_common.jl): whole small CHR programs, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD3 12: whole small CHR programs == swipl" begin
    _g2_check(12)
end
