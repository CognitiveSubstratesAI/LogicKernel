# ORIGINAL: test of packages/xpce/src/adt/real.jl. No xpce runs beside this one: every expected value is worked out from
# adt/real.c at 8d0882112972. xpce's objects hold no terms.
#
# The sets "by hand" need h/ and adt/real.jl only; those named "after the boot" need all of xpce.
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
real_(f) = (r=fresh(X.PceReal); X.setReal(r, f); r)

@testset "by hand: calculate and compare" begin
    r = real_(1.5)
    @test X.valReal(r) == 1.5
    @test X.plusReal(r, real_(2.0)) && X.valReal(r) == 3.5 && X.minusReal(r, real_(0.5)) &&
        X.valReal(r) == 3.0
    @test X.timesReal(r, real_(0.5)) && X.valReal(r) == 1.5 &&
        X.divideReal(r, real_(3.0)) && X.valReal(r) == 0.5
    @test X.divideReal(r, real_(0.0)) && X.valReal(r) == Inf
    @test X.valueReal(r, real_(5.0)) && X.valReal(r) == 5.0 && X.getValueReal(r) == r
    for (f, order) in ((4.5, X.NAME_larger), (5.0, X.NAME_equal), (5.5, X.NAME_smaller))
        q = real_(f)
        @test X.getCompareReal(r, q) == order
        @test X.equalReal(r, q) == (f == 5.0) && X.notEqualReal(r, q) == (f != 5.0)
        @test X.smallerReal(r, q) == (5.0 < f) && X.largerReal(r, q) == (5.0 > f)
        @test X.lessEqualReal(r, q) == (5.0 <= f) && X.largerEqualReal(r, q) == (5.0 >= f)
    end
    # no number is not equal to itself, and neither larger nor smaller: <-compare says equal
    n = real_(NaN)
    @test !X.equalReal(n, n) && X.notEqualReal(n, n) &&
        X.getCompareReal(n, n) == X.NAME_equal
end

@testset "by hand: strtod" begin
    @test X.c_strtod("2.5x") == (2.5, 4) && X.c_strtod("1e3") == (1000.0, 4) &&
        X.c_strtod("0x10") == (16.0, 5)
    @test X.c_strtod("abc") == (0.0, 1)
end

@testset "tables" begin
    @test length(X.real_decls.send_methods) == 12 && length(X.real_decls.get_methods) == 5
    @test X.real_decls.term_arity == 1 && X.real_decls.term_names == [X.NAME_value]
end

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
new(class::Symbol, args...) = X.newObject(getproperty(X.GD, class), args...)

@testset "after the boot" begin
    value(x) = X.valReal(X.PceReal(x))
    @test value(new(:ClassReal, X.toNum(2.5))) == 2.5 &&
        value(new(:ClassReal, X.CtoNumber(3))) == 3.0
    r = X.CtoReal(0.1)
    @test X.valReal(r) == 0.1 && X.onFlag(r, X.F_ISREAL) && value(new(:ClassReal, r)) == 0.1
    c = X.PceReal(X.getCloneObject(r))
    @test c != r && X.valReal(c) == 0.1 && X.onFlag(c, X.F_ISREAL)

    convert_(s) = (
        x=X.getConvertReal(X.GD.ClassReal, X.CtoName(s));
        x === nothing ? nothing : X.valReal(x)
    )
    @test convert_("1e3") == 1000.0 && convert_("-2.5") == -2.5
    @test convert_("0x10") == 16.0                                      # strtod's part
    @test convert_("2.5x") === nothing && convert_("abc") === nothing &&
        convert_("") === nothing
    @test value(X.getConvertReal(X.GD.ClassReal, int(4))) == 4.0

    text(f) = X.getPrintNameReal(X.CtoReal(f))
    for (f, s) in ((0.1, "0.1"), (2.0, "2"), (1234567.0, "1.23457e+06"), (1.0e10, "1e+10"))
        @test X.equalCharArray(text(f), X.CtoName(s), X.OFF)
    end
    # <-catch_all: the send method runs on a new real
    r = X.CtoReal(2.0)
    m = X.getCatchAllReal(r, X.NAME_times, 1, X.PceAny[X.CtoReal(4.0)])
    @test X.valReal(m) == 8.0 && X.valReal(r) == 2.0
end
