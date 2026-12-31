# ORIGINAL: chunk 1, sessions 1 to 60, of the whole sessions of `swipl` (s13oddtop_common.jl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — `swipl` runs on the default term type only.
include(joinpath(@__DIR__, "s13oddtop_common.jl"))

@testset "S13ODDTOP 1: whole sessions == swipl" begin
    _ot_check(1; from=1, to=60)
end
