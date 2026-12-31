# ORIGINAL: group 3 of the built-ins with ordinary arguments (s13good_rows.pl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13oddargs_common.jl"))

@testset "S13GOOD 3: built-ins with ordinary arguments == swipl" begin
    _sg_check(3)
end
