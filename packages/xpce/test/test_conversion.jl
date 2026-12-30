# ORIGINAL: S13X03's test of packages/xpce/src/ker/conversion.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/conversion.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The first sets need only h/, txt/str.jl, ker/goodies.jl and ker/conversion.jl; those named "after the boot" need all of xpce.
using Test

isdefined(@__MODULE__, :XPCE) || include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))
const X = XPCE

"A record for the struct behind `T` in fresh memory, without a class."
fresh(::Type{T}) where {T} = T(X.instance(UInt(0), UInt(0), UInt(0x1000), X.slotcount(T)))
pcestring(s::String) =
    X.PceString(ncodeunits(s), false, false, 0, Vector{UInt8}(codeunits(s)))
"A name that is in no table."
function handname(s::String)
    n = fresh(X.Name)
    n.data = pcestring(s)
    return n
end
int(i) = X.toInt(i)

@testset "the bytes of a text" begin
    @test X.textbytes_conversion(pcestring("abc")) == "abc"
    s = pcestring("xabcy")                      # a part of a longer text
    s.offset = 1
    s.s_size = 3
    @test X.textbytes_conversion(s) == "abc"
    # C's cast of a wide text: the low bytes of the first character up to a zero byte
    wide = X.PceString(2, true, false, 0, UInt32[0x142, 0x61])
    @test X.textbytes_conversion(wide) == "B\x01"
end

@testset "the ring of pp()" begin
    # 225 to 228: PPRINGSIZE texts are kept, then the first is replaced
    st = X.S_conversion
    start = st.ppindex
    for i in 1:16
        @test X.ppsavestring("t$i") == "t$i"
    end
    @test st.ppindex == start
    @test st.ppring[start + 1] == "t1"
    X.ppsavestring("t17")
    @test st.ppring[start + 1] == "t17"
    @test st.ppindex == (start + 1) % 16
end

@testset "pp() of what is no whole object" begin
    @test X.pcePP(nothing) == "FAIL"
    @test X.pcePP(int(42)) == "42"
    @test X.pcePP(X.toNum(0.6)) == "0.6"
    # DIVERGES (pcePP): a record without a class gives its address, C's answer after a signal
    @test X.pcePP(X.instance(UInt(0), UInt(0), UInt(0x1000), 0)) == "0x1000"
    X.GD.PCEdebugging = true
    X.pcePP(X.instance(UInt(0), UInt(0), UInt(0x1000), 0))
    @test X.GD.PCEdebugging                     # restored
    X.GD.PCEdebugging = false
    @test X.cbuf_conversion("abcdef", 4) == "abc"
    @test X.cbuf_conversion("abc", 4) == "abc"
end

@testset "numbers convert to themselves" begin
    @test X.toInteger(int(5)) == int(5)
    @test X.convertToNum(X.toNum(1.5)) == X.toNum(1.5)
    @test X.toBool(X.ON) == X.ON && X.toBool(X.OFF) == X.OFF
end

# ── after the boot ──────────────────────────────────────────────────────────

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
const GD = X.GD
name(s::String) = X.CtoName(s)
"The text of a name or string."
text(x) = X.strName(x)

@testset "after the boot: text to numbers" begin
    @test X.toInteger(name("12")) == int(12)
    @test X.toInteger(name(" -7")) == int(-7)           # strtol() skips white space
    @test X.toInteger(name("12x")) === nothing
    @test X.toInteger(name("1.5")) === nothing
    @test X.toInteger(X.CtoReal(2.6)) == int(3)         # rfloat()
    @test X.convertToNum(name("1.5e2")) == X.toNum(150.0)
    @test X.convertToNum(name("0x10")) == int(16)       # strtod() reads what cstrtod() does not
    @test X.convertToNum(name("x")) === nothing
end

@testset "after the boot: booleans" begin
    for t in ("@on", "TRUE", "yes", "On")
        @test X.toBool(name(t)) == X.ON
    end
    for t in ("@off", "false", "No", "OFF")
        @test X.toBool(name(t)) == X.OFF
    end
    @test X.toBool(int(1)) == X.ON
    @test X.toBool(int(0)) == X.OFF
    @test X.toBool(int(2)) === nothing
    @test X.toBool(name("maybe")) === nothing
end

@testset "after the boot: names, types, text" begin
    @test X.toName(int(12)) == name("12")
    @test X.toName(X.CtoString("abc")) == name("abc")
    @test X.toName(X.NIL) === nothing
    @test X.toType(name("int")) == GD.TypeInt
    @test X.toCharp(int(7)) == "7"
    @test X.toCharp(X.CtoReal(0.5)) == "0.5"            # "%g"
    @test X.toCharp(X.NIL) === nothing
    @test X.pcePP(name("abc")) == "abc"
    s = X.CtoString("abc")
    @test X.pcePP(s) ==
        "<pce>(0x$(string(X.instance(s).address; base = 16)),string) \"abc\""
    long = X.CtoString("0123456789012345678901234567")
    @test endswith(X.pcePP(long), "\"0123456789012345678901234 ...\"")
    @test X.pcePP(X.newObject(GD.ClassChain)) |> endswith(",chain)")
    @test X.expandFunction(int(3)) == int(3)
end
