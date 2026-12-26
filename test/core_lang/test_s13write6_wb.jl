# ORIGINAL: white-box rows for strtod of src/os/dtoa.jl, which the reader (src/pl-read.jl) uses as pl-read.c uses PL_strtod.
# test/core_lang/test_s13write6_wb.jl
#   * UNVERIFIED on the kernel: written without a Julia run, the gate decides;
#   * the table of texts is the answer of upstream's own dtoa.c (18168e629eab, IEEE_8087), compiled with gcc and called on each text;
#   * the rows of numbers read are swipl 10.1.20's `atom_number/2` under both values of the flag float_underflow.
using Test, LogicKernel, Random
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-read.jl, src/os/dtoa.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# (text, the bits of the value, the 1-based index after the number, errno == ERANGE)
const _S6_STRTOD = [
    ("", 0x0000000000000000, 1, false),
    ("-", 0x0000000000000000, 1, false),
    ("+", 0x0000000000000000, 1, false),
    ("abc", 0x0000000000000000, 1, false),
    ("  12", 0x4028000000000000, 5, false),
    ("\t", 0x0000000000000000, 1, false),
    (" -7x", 0xc01c000000000000, 4, false),
    ("0", 0x0000000000000000, 2, false),
    ("-0.0", 0x8000000000000000, 5, false),
    ("00012.50", 0x4029000000000000, 9, false),
    ("1.", 0x3ff0000000000000, 3, false),
    (".5", 0x3fe0000000000000, 3, false),
    ("-.5e1", 0xc014000000000000, 6, false),
    ("1e", 0x3ff0000000000000, 2, false),
    ("1e+", 0x3ff0000000000000, 2, false),
    ("1e5", 0x40f86a0000000000, 4, false),
    ("1E-5x", 0x3ee4f8b588e368f1, 5, false),
    ("1.5e3.2", 0x4097700000000000, 6, false),
    ("0x1.8p3", 0x4028000000000000, 8, false),
    ("-0x10", 0xc030000000000000, 6, false),
    ("0x", 0x0000000000000000, 2, false),
    ("inf", 0x7ff0000000000000, 4, false),
    ("-Infinity", 0xfff0000000000000, 10, false),
    ("infinit", 0x7ff0000000000000, 4, false),
    ("nan", 0x7ff8000000000000, 4, false),
    ("-NaN(12)", 0xfff0000000000012, 9, false),
    ("nan(0x7 00000001)", 0x7ff0000700000001, 18, false),
    ("nan(1", 0x7ff0000000000001, 4, false),
    ("nan(0x7 1)", 0x7ff0000700000001, 11, false),
    ("nap", 0x0000000000000000, 1, false),
    ("1e19999", 0x7ff0000000000000, 8, true),
    ("1e-19999", 0x0000000000000000, 9, true),
    ("1e123456789012345678901", 0x7ff0000000000000, 24, true),
    ("0e99999", 0x0000000000000000, 8, false),
    ("4.0e-320", 0x0000000000001fa0, 9, true),
    ("2.2250738585072012e-308", 0x0010000000000000, 24, false),
    ("2.2250738585072011e-308", 0x000fffffffffffff, 24, true),
    ("1.7976931348623158e308", 0x7fefffffffffffff, 23, false),
    ("1.7976931348623159e308", 0x7ff0000000000000, 23, true),
    ("2.4703282292062328e-324", 0x0000000000000001, 24, true),
    ("2.4703282292062327e-324", 0x0000000000000000, 24, true),
    ("9007199254740993.0", 0x4340000000000000, 19, false),
    (
        "9007199254740993.00000000000000000000000000000000000000000001",
        0x4340000000000001,
        62,
        false
    ),
    (
        "9007199254740992.99999999999999999999999999999999999999999999",
        0x4340000000000000,
        62,
        false
    ),
    (
        "100000000000000000000000000000000000000000000000000000000000",
        0x4c2fdca16e04b86d,
        61,
        false
    ),
    (
        "123456789012345678901234567890123456789012345678901234567890.0",
        0x4c33aaf504e4bc1e,
        63,
        false
    ),
    (
        "0.00000000000000000000000000000000000000000000000000001234567890123456789012345678901234567890123",
        0x34f2eb7151bcd2ae,
        98,
        false
    ),
    ("8.98846567431158e307", 0x7fe0000000000000, 21, false),
    (
        "1.0000000000000001110223024625156540423631668090820312500",
        0x3ff0000000000000,
        58,
        false
    ),
    (
        "1.00000000000000011102230246251565404236316680908203125000000001",
        0x3ff0000000000001,
        65,
        false
    )
]

"`str_number` of `txt` with float_underflow `error` (true) or `ignore` (false): the status and the float."
function _s6_read(ld, txt::String, uflerror::Bool)
    old = ld.arith_f_flags
    ld.arith_f_flags = uflerror ? old & ~LK.FLT_UNDERFLOW : old | LK.FLT_UNDERFLOW
    n = LK.number()
    rc, _ = LK.str_number(ld, Vector{UInt8}(codeunits(txt)), 1, n, UInt32(0))
    ld.arith_f_flags = old
    return rc == LK.NUM_OK ? n.f : rc
end

@testset "strtod: value, end and range error of each form (dtoa.c strtod, gethex, match, hexnan)" begin
    for (txt, bits, se, erange) in _S6_STRTOD
        v, e, r = LK.strtod(Vector{UInt8}(codeunits(txt)), 1)
        @test (txt, reinterpret(UInt64, v), e, r) == (txt, bits, se, erange)
    end
    @test LK.strtod(Vector{UInt8}(codeunits("ab-2.5e1c")), 3) == (-25.0, 9, false)
end

@testset "strtod is the nearest double (dtoa.c strtod, bigcomp)" begin
    # upstream's dtoa.c and the C library agreed on three million texts of this form
    rng = Xoshiro(7)
    bad = String[]
    for _ in 1:20000
        txt = string(rand(rng, ("", "-")), rand(rng, 1:9), ".",
            String(rand(rng, UInt8('0'):UInt8('9'), rand(rng, 1:60))),
            "e", rand(rng, -307:307))
        LK.strtod(Vector{UInt8}(codeunits(txt)), 1)[1] === parse(Float64, txt) ||
            push!(bad, txt)
    end
    @test isempty(bad)
end

@testset "a float is an underflow when its result is a denormal or a rounded zero (pl-read.c ascii_to_double)" begin
    gd = LK.setupProlog(_S6)
    ld = LK.PL_local_data{_S6}(gd)
    # rounds up to the smallest normal number: no underflow (the C library's strtod says ERANGE)
    @test _s6_read(ld, "2.2250738585072012e-308", true) === 2.2250738585072014e-308
    @test _s6_read(ld, "2.2250738585072011e-308", true) == LK.NUM_FOVERFLOW
    @test _s6_read(ld, "2.2250738585072011e-308", false) === 2.225073858507201e-308
    @test _s6_read(ld, "4.0e-320", true) == LK.NUM_FOVERFLOW
    @test _s6_read(ld, "4.0e-320", false) === 4.0e-320
    @test _s6_read(ld, "-1.0e-400", false) === -0.0
    @test _s6_read(ld, "0.0e-400", true) === 0.0
    # the smallest denormal written exactly: an underflow too (the C library's strtod: exact, no error)
    ex = string(big(5)^1074, ".0e-1074")
    @test _s6_read(ld, ex, true) == LK.NUM_FOVERFLOW
    @test _s6_read(ld, ex, false) === 5.0e-324
    @test _s6_read(ld, string(big(5)^1022, ".0e-1022"), true) === 2.2250738585072014e-308
    # half of it, and a text just above the half: swipl answers 0.0 for both
    @test _s6_read(ld, string(big(5)^1075, ".0e-1075"), false) === 0.0
    @test _s6_read(ld, string(big(5)^1075, ".1e-1075"), false) === 0.0
    @test _s6_read(ld, "1.5NaN", true) === reinterpret(Float64, 0x7ff8000000000000)
end
