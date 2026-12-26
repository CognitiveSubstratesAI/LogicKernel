# ORIGINAL: white-box rows of the encoding cases of pl-text.c (S13ENC1) on `PL_chars_t` values: no swipl-devel counterpart (upstream's
# own tests reach these only through built-ins, and its `assert(0)` cases not at all).
# test/core_text/test_s13enc1.jl — UNTESTED when written (edit-only: no Julia was run). The `ENC_ANSI` rows take the tests to run in
# a UTF-8 locale.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _EN = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_en_text(bs, enc; canonical=false, n=length(bs)) =
    LK.PL_chars_t(UInt8[bs...], n, enc, canonical)
_en_sym(x) = lk_sym(_EN, Symbol(x))
_en_engine() = LK.PL_local_data{_EN}(LK.PL_global_data{_EN}())
# "aé€" (0x61, 0xe9, 0x20ac)
const _EN_LE = UInt8[0x61, 0x00, 0xe9, 0x00, 0xac, 0x20]
const _EN_BE = UInt8[0x00, 0x61, 0x00, 0xe9, 0x20, 0xac]

@testset "_text_code_points and _text_string read every encoding" begin
    for enc in (LK.ENC_OCTET, LK.ENC_ASCII, LK.ENC_ISO_LATIN_1)
        @test LK._text_code_points(_en_text([0x61, 0x7f], enc)) == [0x61, 0x7f]
        @test LK._text_string(_en_text([0x61, 0x7f], enc)) == "a\x7f"
    end
    for (bs, enc) in ((_EN_LE, LK.ENC_UTF16LE), (_EN_BE, LK.ENC_UTF16BE))
        t = _en_text(bs, enc)
        @test LK._text_code_points(t) == [0x61, 0xe9, 0x20ac]
        @test LK._text_string(t) == "aé€"
        @test t.text == bs && t.encoding === enc && t.length == 6    # read, not rewritten
    end
    a = _en_text(codeunits("é€"), LK.ENC_ANSI)
    @test LK._text_code_points(a) == [0xe9, 0x20ac]
    @test a.encoding === LK.ENC_ANSI
    @test_throws ErrorException LK._text_code_points(_en_text([0x61], LK.ENC_UTF16LE))
    @test_throws ErrorException LK._text_code_points(_en_text([0x61], LK.ENC_UNKNOWN))
end

@testset "PL_canonicalise_text: the default case is upstream's assert(0)" begin
    for enc in (LK.ENC_ASCII, LK.ENC_UNKNOWN)
        @test_throws ErrorException LK.PL_canonicalise_text(_en_text([0x61], enc))
    end
end

@testset "text_error raises the error of each code (pl-text.h)" begin
    for (rc, what) in (
        (LK.ERR_TEXT_ILLEGAL_UTF8, "illegal_utf8_sequence"),
        (LK.ERR_TEXT_ILLEGAL_UTF16, "illegal_utf16_sequence"),
        (LK.ERR_TEXT_ILLEGAL_MULTIBYTE_SEQUENCE, "illegal_multibyte_sequence"),
        (LK.ERR_TEXT_INCOMPLETE_MULTIBYTE_SEQUENCE, "incomplete_multibyte_sequence"),
        (LK.ERR_TEXT_INVALID_CODE_POINT, "code_point")
    )
        ld = _en_engine()
        @test !LK.text_error(ld, rc)
        formal = LK.child(lk_answer(ld, ld.exception_term), 2)
        kind =
            rc == LK.ERR_TEXT_INVALID_CODE_POINT ? "representation_error" : "syntax_error"
        @test lk_eq(formal, LK.mk_expr(_EN, _EN[_en_sym(kind), _en_sym(what)]))
    end
    @test_throws ErrorException LK.text_error(_en_engine(), 0)
end

@testset "PL_text_recode: the cases of pl-text.c's switch" begin
    ld = _en_engine()
    t = _en_text([0x61], LK.ENC_ASCII; canonical=true)
    @test LK.PL_text_recode(ld, t, LK.ENC_UTF8)
    @test t.encoding === LK.ENC_UTF8 && t.text == UInt8[0x61] && !t.canonical
    l = _en_text([0xe9], LK.ENC_ISO_LATIN_1; canonical=true)
    @test LK.PL_text_recode(ld, l, LK.ENC_UTF16BE)
    @test l.text == UInt8[0x00, 0xe9] && l.length == 2
    for (from, to) in (
        (LK.ENC_OCTET, LK.ENC_UTF8),
        (LK.ENC_UTF16LE, LK.ENC_ISO_LATIN_1),
        (LK.ENC_UTF8, LK.ENC_UTF16LE),
        (LK.ENC_ISO_LATIN_1, LK.ENC_WCHAR),
        (LK.ENC_ISO_LATIN_1, LK.ENC_UNKNOWN)
    )
        x = _en_text([0x61, 0x00], from; canonical=true)
        @test_throws ErrorException LK.PL_text_recode(ld, x, to)
    end
end

@testset "set_os_thread_name: the atom's text in the locale's multibyte" begin
    comm() = chomp(read("/proc/thread-self/comm", String))
    old = comm()
    try
        @test LK.set_os_thread_name(_en_sym("né"))
        @test comm() == "né"
    finally
        LK.set_os_thread_name_from_charp(old)
    end
end
