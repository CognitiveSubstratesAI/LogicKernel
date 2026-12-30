# ORIGINAL: chunk 3 of S13ODDREAD (generated texts read; s13oddread_common.jl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13oddread_common.jl"))

@testset "S13ODDREAD 3: generated texts read == swipl" begin
    _or_check(3)
end
