# ORIGINAL: rows objects_2 of xpce (s13xrows_common.jl, s13xrows_rows.pl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13xrows_common.jl"))

@testset "S13XROWS objects_2: xpce == swipl" begin
    _xr_check("test_s13xrows_objects_2_swipl")
end
