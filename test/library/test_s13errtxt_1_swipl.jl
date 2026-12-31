# ORIGINAL: programs 1 to 60 of s13errtxt_common.jl (what swipl prints, whole).
include(joinpath(@__DIR__, "s13errtxt_common.jl"))

@testset "swipl's output, programs 1" begin
    _et_check(1)
end
