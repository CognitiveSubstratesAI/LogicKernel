# ORIGINAL: chunk 23 of the never-called exports (s13good2_common.jl): prolog_colour, prolog_codewalk and check, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD5 23: colour, codewalk and check == swipl" begin
    _g2_check(23)
end
