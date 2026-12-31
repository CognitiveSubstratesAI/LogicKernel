# ORIGINAL: chunk 25 of the never-called exports (s13good2_common.jl): edit, make, prolog_pack and git on folders of their own, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13good2_common.jl"))

@testset "S13GOOD5 25: edit, make, pack, git == swipl" begin
    _g2_check(25)
end
