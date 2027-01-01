# ORIGINAL: S13XJET's test of the arms of packages/xpce/src/h/objects.jl. They are Julia's: C casts the pointer and the use
# after it fails; ours fails at the cast with the error of a method that is not there, as it did before the arms were written.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

caught(f) =
    try
        f()
        nothing
    catch e
        e
    end
no_method(f, function_, args) =
    (e=caught(f); e isa MethodError && e.f === function_ && e.args === args)

@testset "a view of NULL or of a tagged integer: the MethodError of a method that is not there" begin
    for x in (nothing, X.toInt(1))
        @test no_method(() -> X.instance(x), X.instance, (x,))
        @test no_method(() -> X.Chain(x), X.Chain, (x,))
        @test no_method(() -> convert(X.Chain, x), convert, (X.Chain, x))
    end
    @test no_method(() -> X.slotindex(Nothing, :head), X.slotindex, (Nothing, :head))
end

@testset "a slot's word of another kind: the TypeError of the assertion" begin
    e = caught(() -> X.slotword(X.Chain, X.toInt(1)))
    @test e isa TypeError && e.expected === X.instance && e.got === X.toInt(1)
    @test X.slotword(X.Chain, X.instance(UInt(0), UInt(0), UInt(0x1000), 1)) isa X.Chain
end
