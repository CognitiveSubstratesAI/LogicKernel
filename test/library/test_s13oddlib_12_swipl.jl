# ORIGINAL: chunk 12 of the libraries' exports called with unusual arguments (s13oddlib_common.jl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "s13oddlib_common.jl"))

@testset "S13ODDLIB 12: library exports with unusual arguments == swipl" begin
    _ol_check(12)
end
