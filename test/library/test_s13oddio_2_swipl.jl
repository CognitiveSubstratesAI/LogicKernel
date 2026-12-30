# ORIGINAL: chunk 2 of the sequences of calls (s13oddio_common.jl), streams, against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "s13oddio_common.jl"))

@testset "S13ODDIO 2: sequences on streams == swipl" begin
    _oio_check(2)
end
