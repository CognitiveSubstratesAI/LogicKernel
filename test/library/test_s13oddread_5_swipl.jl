# ORIGINAL: chunk 5 of S13ODDREAD (generated terms written; s13oddread_common.jl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13oddread_common.jl"))

@testset "S13ODDREAD 5: generated terms written == swipl" begin
    _or_check(5)
end
