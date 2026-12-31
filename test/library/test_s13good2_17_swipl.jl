# ORIGINAL: chunk 17 of the never-called exports (s13good2_common.jl): home library (lazy_lists, clp/bounds, optparse, xref, source, predicate_options), against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD3 17: home library (lazy_lists, clp/bounds, optparse, xref, source, predicate_options) == swipl" begin
    _g2_check(17)
end
