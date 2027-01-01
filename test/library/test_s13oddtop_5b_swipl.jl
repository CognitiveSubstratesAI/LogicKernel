# ORIGINAL: chunk 5, sessions 61 to the last, of the whole sessions of `swipl` (s13oddtop_common.jl) against swipl 11.1.0.
# SYNC: 11.1.3 b7bb88742: boot/dwim.pl is one line longer before the frame the trace names (swipl 11.1.0: line 92).

# TERM TYPES PER CHUNK: REFERENCE — `swipl` runs on the default term type only.
include(joinpath(@__DIR__, "s13oddtop_common.jl"))

@testset "S13ODDTOP 5b: whole sessions == swipl" begin
    _ot_check(5; from=61)
end
