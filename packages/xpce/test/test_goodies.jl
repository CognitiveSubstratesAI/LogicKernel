# ORIGINAL: S13X03's test of packages/xpce/src/ker/goodies.jl. No xpce runs beside this one, so every expected value is worked
# out from ker/goodies.c at 8d0882112972; the numbers in the comments are its lines. xpce's objects hold no terms.
#
# The first sets need only h/, txt/str.jl and ker/goodies.jl; those named "after the boot" need all of xpce.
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

@testset "rounding" begin
    # 53 and 97: 0.4999999 is added, so a half goes towards zero
    for f in (X.rdouble, X.rfloat)
        @test f(2.5) == 2
        @test f(2.6) == 3
        @test f(-2.5) == -2
        @test f(-2.6) == -3
        @test f(0.0) == 0
    end
    @test [X.isqrtPCE(i) for i in (0, 10, 12, 13, 16)] == [0, 3, 3, 4, 4]
    @test X.distance(0, 0, 3, 4) == 5
    @test X.distance(0, 0, 1, 1) == 1
    @test X.distance(5, 1, 2, 5) == 5
end

@testset "cstrtod: the longest number at the start" begin
    for (s, n) in (
        ("12.5e3x", 6), ("-5", 2), ("+1", 2), ("-.5", 0), (".5", 2), ("5.", 1), ("1e", 1),
        ("1e+", 1), ("1E-2", 4), ("abc", 0), ("", 0)
    )
        @test X.number_length(s) == n
    end
    e = Ref(0)
    @test X.cstrtod("1.5e2 x", e) == 150.0 && e[] == 6
    @test X.cstrtod("x", e) == 0.0 && e[] == 1
    wide = UInt32.(collect("ab1.5..2"))
    @test X.cwcstod(wide, 3, e) == 1.5 && e[] == 6
    @test X.cwcstod(wide, 1, e) == 0.0 && e[] == 1
end

@testset "numbers as text: the fewest digits" begin
    @test X.valNumShortest(X.toNum(0.6)) == 0.6
    @test X.valNumShortest(X.toNum(0.1)) == 0.1
    @test X.formatNum(X.toNum(0.6)) == "0.6"
    @test X.formatNum(X.toNum(-0.1)) == "-0.1"
    @test X.formatNum(int(42)) == "42"
    @test X.formatNum(int(-7)) == "-7"
    @test X.formatNum(X.toNum(1.0e20)) == "1e+20"
end

@testset "C strings" begin
    t = fill(0xff, 8)
    @test X.strcpyskip(t, 2, "abc") == 5
    @test t == [0xff, UInt8('a'), UInt8('b'), UInt8('c'), 0x00, 0xff, 0xff, 0xff]
    @test X.prefixstr("abc", "ab") && X.prefixstr("abc", "") && !X.prefixstr("ab", "abc")
    @test !X.prefixstr("Abc", "ab")
    @test X.streq_ignore_case("TRUE", "true") && !X.streq_ignore_case("true", "tru")
    @test !X.streq_ignore_case("tru", "true")
end

@testset "the names of characters" begin
    @test X.chrName(27) == X.NAME_ESC
    @test X.chrName(9) == X.NAME_TAB
    @test X.chrName(127) == X.NAME_DEL
    @test X.chrName(Int('A')) === nothing
end

@testset "writef_arguments: one object per conversion, two for `*`" begin
    argv = Vector{X.PceAny}(nothing, 10)
    argc = Ref(0)
    args = (int(1), int(2), int(3), int(4))
    @test X.writef_arguments("%s \\%d %*d %% %-5.2f%", args, argc, argv)
    @test argc[] == 4
    @test argv[1:4] == collect(X.PceAny, args)
    @test X.writef_arguments("none", args, argc, argv) && argc[] == 0
end

collected(buf::Vector{UInt32}, c::UInt32) = (push!(buf, c); true)
"What the format `f` gives without arguments."
function formatted(f::String; markup=false)
    buf = UInt32[]
    @test X.swritefv(collected, buf, pcestring(f), 0, X.PceAny[], markup)
    return String(Char.(buf))
end

@testset "swritefv without arguments" begin
    @test formatted("plain") == "plain"
    @test formatted("a\\nb\\tc\\q\\") == "a\nb\tcq\\"
    @test formatted("100%%") == "100%"
    @test formatted("%d|%5d|%-3d|%+d|%x") == "0|    0|0  |+0|0"
    @test formatted("%*d|") == "0|"
    @test formatted("%.2f|%g") == "0.00|0"
    @test formatted("%s|%8s|%-8s|") == "(nil)|   (nil)|(nil)   |"
    @test formatted("%3c|") == "  \0|"
    @test formatted("%-3c|") == "\0  |"
    @test formatted("%O%I|") == "(nil)|"
    # incomplete or invalid: copied
    @test formatted("%z|%5") == "%z|%5"
    @test formatted("%") == "%" && formatted("%-") == "%-" && formatted("%*") == "%*"
    # a function that refuses stops it
    @test !X.swritefv(
        (_, c) -> c != UInt32('b'), nothing, pcestring("abc"), 0, X.PceAny[], false
    )
end

@testset "markup" begin
    buf = UInt32[]
    for c in "a&<>\"'"
        @test X.put_markup_char(collected, buf, UInt32(c))
    end
    @test String(Char.(buf)) == "a&amp;&lt;&gt;&quot;&#39;"
    @test formatted("<b>%d</b>"; markup=true) == "<b>0</b>"           # the format itself is not escaped
end

@testset "scanstr" begin
    r = Vector{X.PceAny}(nothing, 4)
    @test X.scanstr("12 34 z", "%d %hd %c", r) == int(3)
    @test r[1:3] == [int(12), int(34), int(Int('z'))]
    @test X.scanstr("12 34", "%*d %ld", r) == int(1) && r[1] == int(34)
    @test X.scanstr("ff", "%x", r) == int(1) && r[1] == int(255)
    @test X.scanstr("x", "%d", r) == int(0)
    @test X.scanstr("", "%d", r) === nothing                            # end of input before a value
    @test X.scanstr("text", "text", r) == int(0)                        # no conversion: not called
end

@testset "the list of exit hooks" begin
    st = X.S_goodies
    saved = (st.atexit_head, st.atexit_tail, st.exit_running)
    st.atexit_head = st.atexit_tail = nothing
    st.exit_running = 0
    f1, f2, f3 = (_ -> 1), (_ -> 2), (_ -> 3)
    X.at_pce_exit(f1, X.ATEXIT_FIFO)
    X.at_pce_exit(f2, X.ATEXIT_FIFO)                                    # 1474: at the head
    X.at_pce_exit(f3, 0x1)                                              # at the tail
    order = Int[]
    h = st.atexit_head
    while h !== nothing
        push!(order, h.function(0))
        h = h.next
    end
    @test order == [2, 1, 3]
    st.exit_running = 1                                                 # no more hooks while they run
    X.at_pce_exit(f1, 0x1)
    @test (st.atexit_tail).function === f3
    st.atexit_head, st.atexit_tail, st.exit_running = saved
end

@testset "pceAssert" begin
    @test X.pceAssert(1, "true", "file", 1) == 0
end

# ── after the boot ──────────────────────────────────────────────────────────

X.GD.XPCE_initialised || X.pceInitialise(0, nothing, nothing, 0, String[])
const GD = X.GD
name(s::String) = X.CtoName(s)
"The text of a name or string."
text(x) = X.strName(x)

"What the format `f` gives for the objects `args`."
function formatted(f::String, args...; write=X.str_writefv)
    s = X.PceString()
    @test write(s, X.CtoString(f), length(args), collect(X.PceAny, args))
    return X.textbytes_conversion(s)
end

@testset "after the boot: str_writefv" begin
    @test formatted("%d-%05d|%*d", int(3), int(42), int(4), int(7)) == "3-00042|   7"
    @test formatted("%s %5s|%-5s|", name("abc"), name("de"), name("f")) ==
        "abc    de|f    |"
    @test formatted("%.1f", X.CtoReal(2.25)) == "2.2"
    @test formatted("%c%c", int(Int('x')), int(Int('y'))) == "xy"
    @test formatted("%d", name("abc")) == "abc"                         # no number: its pp()
    @test formatted("%I%d", int(1), int(2)) == "2"
end

@testset "after the boot: str_writefv_markup" begin
    write = X.str_writefv_markup
    @test formatted("<b>%s</b>", name("a<b"); write) == "<b>a&lt;b</b>"
    s = X.PceString()                                                   # no arguments: as it is
    @test write(s, X.CtoString("100%d"), 0, X.PceAny[]) &&
        X.textbytes_conversion(s) == "100%d"
end

@testset "after the boot: characterName" begin
    @test X.characterName(int(27)) == name("\\e")
    @test X.characterName(int(1)) == name("\\C-a")
    @test X.characterName(int(Int('a'))) == name("a")
    @test X.characterName(int(9)) == X.NAME_TAB
    @test X.characterName(name("abc")) == name("abc")
end
