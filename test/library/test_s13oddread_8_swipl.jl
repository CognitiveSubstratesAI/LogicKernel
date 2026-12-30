# ORIGINAL: chunk 8 of S13ODDREAD (generated format/2 rows; s13oddread_common.jl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13oddread_common.jl"))

@testset "S13ODDREAD 8: generated format/2 rows == swipl" begin
    _or_check(8)
end
