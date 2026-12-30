# ORIGINAL: test of packages/xpce/src/adt/number.jl. No xpce runs beside this one: every expected value is worked out from
# adt/number.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" need h/ and adt/number.jl only; those named "after the boot" need all of xpce.
using Test
isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

const ADDRESS = Ref(UInt(0x300000))
"A record for the struct behind `T` in fresh memory, without a class."
function fresh(::Type{T}) where {T}
    ADDRESS[] += 0x1000
    return T(X.instance(UInt(0), UInt(0), ADDRESS[], X.slotcount(T)))
end
int(i) = X.toInt(i)
num(x) = x === nothing ? nothing : X.valInt(x)
number(i) = (n=fresh(X.PceNumber); X.valueNumber(n, int(i)); n)

@testset "by hand: calculate and compare" begin
    n = number(7)
    @test X.plusNumber(n, int(5)) && n.value == 12 && X.minusNumber(n, int(20)) &&
        n.value == -8
    @test X.timesNumber(n, int(-3)) && n.value == 24 && X.divideNumber(n, int(-7)) &&
        n.value == -3     # towards 0
    @test X.maximumNumber(n, int(-9)) && n.value == -3 && X.maximumNumber(n, int(4)) &&
        n.value == 4
    @test X.minimumNumber(n, int(9)) && n.value == 4 && X.minimumNumber(n, int(-1)) &&
        n.value == -1

    for (i, order) in ((4, X.NAME_larger), (5, X.NAME_equal), (6, X.NAME_smaller))
        n = number(5)
        @test X.getCompareNumber(n, int(i)) == order
        @test X.equalNumber(n, int(i)) == (i == 5) &&
            X.notEqualNumber(n, int(i)) == (i != 5)
        @test X.smallerNumber(n, int(i)) == (5 < i) && X.largerNumber(n, int(i)) == (5 > i)
        @test X.lessEqualNumber(n, int(i)) == (5 <= i) &&
            X.largerEqualNumber(n, int(i)) == (5 >= i)
    end
end

@testset "by hand: value" begin
    n = number(3)
    @test num(X.getValueNumber(n)) == 3
    # what is no tagged number comes back as the object
    n.value = X.PCE_MAX_INT - 1
    @test num(X.getValueNumber(n)) == X.PCE_MAX_INT - 1
    n.value = X.PCE_MAX_INT
    @test X.getValueNumber(n) === X.instance(n)
    n.value = X.PCE_MIN_INT
    @test num(X.getValueNumber(n)) == X.PCE_MIN_INT
    n.value = X.PCE_MIN_INT - 1
    @test X.getValueNumber(n) === X.instance(n)
    @test X.convertOldSlotNumber(n, X.NAME_value, int(6)) && n.value == 6
    @test !X.convertOldSlotNumber(n, X.NAME_x, int(7)) &&
        !X.convertOldSlotNumber(n, X.NAME_value, X.NIL) && n.value == 6
end

@testset "tables" begin
    @test length(X.number_decls.send_methods) == 15 &&
        length(X.number_decls.get_methods) == 5
    @test X.number_decls.term_arity == 1 && X.number_decls.term_names == [X.NAME_value]
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "after the boot" begin
    n = X.CtoNumber(typemax(Int))
    @test n.value == typemax(Int) && X.getCopyNumber(n).value == typemax(Int) &&
        X.getCopyNumber(n) != n
    @test X.equalNumber(n, X.CtoNumber(typemax(Int))) && X.largerNumber(n, X.CtoNumber(4))
    n = X.PceNumber(new(:ClassNumber, X.CtoNumber(2)))
    @test n.value == 2 && X.plusNumber(n, X.CtoNumber(3)) && n.value == 5
    # a real is compared as a real
    @test X.smallerNumber(n, X.CtoReal(5.5)) && X.largerNumber(n, X.CtoReal(4.5)) &&
        X.equalNumber(n, X.CtoReal(5.0))
    @test X.getConvertNumber(X.GD.ClassNumber, X.CtoName("12")).value == 12
    @test X.getConvertNumber(X.GD.ClassNumber, X.CtoName("abc")) === nothing
    @test X.equalCharArray(X.getPrintNameNumber(X.CtoNumber(-12)), X.CtoName("-12"), X.OFF)
    # <-catch_all: the send method runs on a copy
    m = X.getCatchAllNumber(n, X.NAME_plus, 1, X.PceAny[int(3)])
    @test m.value == 8 && n.value == 5
end
