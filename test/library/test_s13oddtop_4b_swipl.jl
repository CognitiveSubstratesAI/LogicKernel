# ORIGINAL: chunk 4, sessions 61 to the last, of the whole sessions of `swipl` (s13oddtop_common.jl) against swipl 11.1.0.
# SYNC: 11.1.3 b7bb88742: boot/dwim.pl names the module of the corrected goal and is one line longer (five rows are swipl 11.1.3's).

# TERM TYPES PER CHUNK: REFERENCE — `swipl` runs on the default term type only.
include(joinpath(@__DIR__, "s13oddtop_common.jl"))

@testset "S13ODDTOP 4b: whole sessions == swipl" begin
    _ot_check(4; from=61)
end
