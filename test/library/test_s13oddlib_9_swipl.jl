# ORIGINAL: chunk 9 of the libraries' exports called with unusual arguments (s13oddlib_common.jl) against swipl 11.1.0.
# SYNC: 11.1.3 7ae4549fe: the eight rows of interpolate_string/4 that succeed leave no choice point (swipl 11.1.3's; 11.1.0: nondet).

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13oddlib_common.jl"))

@testset "S13ODDLIB 9: library exports with unusual arguments == swipl" begin
    _ol_check(9)
end
