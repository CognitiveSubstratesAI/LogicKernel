# ORIGINAL: chunk 20 of the never-called exports (s13good2_common.jl): strings, intercept, solution_sequences, charsio, codesio, macros, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD4 20: strings, intercept, solution_sequences, charsio, codesio, macros == swipl" begin
    _g2_check(20)
end
