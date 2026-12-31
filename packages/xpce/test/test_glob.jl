# ORIGINAL: S13X03's test of packages/xpce/src/ker/glob.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/glob.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The one function of glob.c is for Apple's linker.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

@testset "glob.c: the function that is only there on Apple" begin
    # 59: #ifdef __APPLE__
    @test isdefined(X, :IAmAGlobalFunctionToMakeMeLoad) == Sys.isapple()
    if Sys.isapple()
        @test X.IAmAGlobalFunctionToMakeMeLoad() == 42
    end
end
