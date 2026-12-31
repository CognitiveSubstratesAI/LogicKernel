# ORIGINAL: chunk 6, sessions 61 to 120, of the whole sessions of `swipl` (s13oddtop_common.jl) against swipl 11.1.0.

# TERM TYPES PER CHUNK: REFERENCE — `swipl` runs on the default term type only.
include(joinpath(@__DIR__, "s13oddtop_common.jl"))

@testset "S13ODDTOP 6b: whole sessions == swipl" begin
    _ot_check(6; from=61, to=120)
end
