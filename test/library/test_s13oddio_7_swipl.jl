# ORIGINAL: chunk 7 of the sequences of calls (s13oddio_common.jl), the text built-ins, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13oddio_common.jl"))

@testset "S13ODDIO 7: sequences on the text built-ins == swipl" begin
    _oio_check(7)
end
