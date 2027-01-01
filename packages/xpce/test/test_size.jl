# ORIGINAL: test of packages/xpce/src/adt/size.jl. No xpce runs beside this one: every expected value is worked out from
# adt/size.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" need h/, ker/object.jl and this file only: records without a class that hold numbers, which have no
# references. The sets named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

const ADDRESS = Ref(UInt(0x320000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
function size_(w::Int, h::Int)
    s = fresh(X.Size)
    X.initialiseSize(s, int(w), int(h))
    return s
end
wh(s) = (X.valInt(s.w), X.valInt(s.h))

@testset "by hand: sizes" begin
    s = fresh(X.Size)
    @test X.initialiseSize(s, int(3), X.DEFAULT) && wh(s) == (3, 0)
    @test X.setSize(s, int(7), int(8)) && wh(s) == (7, 8)
    @test X.setSize(s, X.DEFAULT, int(9)) && wh(s) == (7, 9)    # each on its own (xpce fa30f2bfa)
    @test X.setSize(s, int(7), X.DEFAULT) && wh(s) == (7, 9) &&
        X.setSize(s, X.DEFAULT, int(8))
    @test X.offsetSize(s, int(-1), int(1)) && wh(s) == (6, 9)
    @test X.unionSize(s, size_(10, 2)) && wh(s) == (10, 9) &&
        X.unionSize(s, size_(1, 20)) && wh(s) == (10, 20)
    t = size_(0, 0)
    @test !X.equalSize(s, t) && X.copySize(t, s) && X.equalSize(s, t) &&
        !X.equalSize(s, size_(10, 21))
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "after the boot: text and copies" begin
    conv(s) = X.getConvertSize(X.GD.ClassSize, X.CtoName(s))
    @test wh(conv("20x10")) == (20, 10) && conv("20") === nothing &&
        conv("20,10") === nothing
    upper = X.GD.syntax.uppercase
    X.GD.syntax.uppercase = false
    @test conv("20X10") === nothing
    X.GD.syntax.uppercase = true
    @test wh(conv("20X10")) == (20, 10) && wh(conv("20x10")) == (20, 10)
    X.GD.syntax.uppercase = upper
    s = X.Size(new(:ClassSize, int(4), int(5)))
    @test X.strName(X.getPrintNameSize(s)) == "4x5"
    d = X.size_decls
    @test (d.nvar, d.nsend, d.nget, d.term_arity) == (2, 6, 2, 2) &&
        d.term_names == [X.NAME_width, X.NAME_height]
end
