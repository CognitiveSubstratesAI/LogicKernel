# ORIGINAL: chunk 15 of the never-called exports (s13good2_common.jl): library(semweb/rdf_edit), undoable changes, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD3 15: library(semweb/rdf_edit), undoable changes == swipl" begin
    _g2_check(15)
end
