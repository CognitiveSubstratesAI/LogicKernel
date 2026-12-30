# ORIGINAL: chunk 16 of the built-ins called with unusual arguments (s13oddargs_common.jl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13oddargs_common.jl"))

@testset "S13ODDARGS 16: built-ins with unusual arguments == swipl" begin
    _oa_check(16)
end
