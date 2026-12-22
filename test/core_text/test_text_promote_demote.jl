# ORIGINAL: white-box rows of pl-text.c PL_promote_text, PL_demote_text and textToString on `PL_chars_t` values, with swipl 10.1.20's answers for the visible side (evidence/TEXTGAP1/probe_text.out) — no swipl-devel counterpart (upstream's own tests reach these only through built-ins).
# test/core_text/test_text_promote_demote.jl — UNTESTED when written (TEXTGAP1, edit-only: no Julia was run).
#   * PL_promote_text: an 8-bit text becomes `ENC_WCHAR` (native 4-byte units), a wide text is left alone, every other text is
#     widened byte by byte;
#   * PL_demote_text: an `ENC_WCHAR` text with every unit <= 0xff becomes ISO Latin-1 and canonical; one with a unit above 0xff
#     is refused and left untouched (flags 0: no exception pending);
#   * textToString: the string of the canonicalised text; the values are swipl's `text_to_string/2` rows (probe_text.out).
#   * the exception rows (TEXTGAP2): the CVT_EXCEPTION row of PL_demote_text raises `representation_error(encoding)` and
#     textToString of a text with an invalid code point raises `representation_error(code_point)`; both are read from
#     `ld.exception_term` as test/core_lang/test_error_rows.jl reads a `PL_error` (no query frame is needed), with swipl's
#     answers in evidence/TEXTGAP1/probe_exc.out (`demote`, `pair`).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_tg_bytes(s::AbstractString) = Vector{UInt8}(codeunits(s))
_tg_units(cs) = Vector{UInt8}(reinterpret(UInt8, UInt32[UInt32(c) for c in cs]))
_tg_latin1(bs) = LK.PL_chars_t(UInt8[bs...], length(bs), LK.ENC_ISO_LATIN_1, false)
_tg_wide(cs) = LK.PL_chars_t(_tg_units(cs), length(cs), LK.ENC_WCHAR, false)
_tg_utf8(s) = LK.PL_chars_t(_tg_bytes(s), length(s), LK.ENC_UTF8, false)
_tg_s(x) = lk_sym(_TG, Symbol(x))
_tg_f(f, xs...) = LK.mk_expr(_TG, _TG[_tg_s(f), xs...])

"The formal of the pending `error(Formal, _)` of `ld`, or `nothing` (as test/core_lang/test_error_rows.jl)."
function _tg_formal(ld)
    ld.exception_term == 0 && return nothing
    return LK.child(lk_answer(ld, ld.exception_term), 2)
end

"The message of the pending `error(_, context(_, Msg))` of `ld`, or `nothing` (PL_error holds `msg` as an atom)."
function _tg_message(ld)
    ld.exception_term == 0 && return nothing
    return LK.child(LK.child(lk_answer(ld, ld.exception_term), 3), 3)
end

_tg_engine() = LK.PL_local_data{_TG}(LK.PL_global_data{_TG}())

@testset "PL_promote_text: an 8-bit text becomes ENC_WCHAR" begin
    t = _tg_latin1(UInt8[0x61, 0xe9, 0xff])
    @test LK.PL_promote_text(t)
    @test t.encoding === LK.ENC_WCHAR && t.length == 3
    @test t.text == _tg_units([0x61, 0xe9, 0xff])               # the 8-bit units widened, not re-read as UTF-8
    @test !t.canonical                                          # upstream leaves `canonical` as it is
    # the other 8-bit encodings (octets, ASCII) widen the same way
    for enc in (LK.ENC_OCTET, LK.ENC_ASCII)
        o = LK.PL_chars_t(UInt8[0x61, 0x7f], 2, enc, false)
        @test LK.PL_promote_text(o) && o.encoding === LK.ENC_WCHAR && o.length == 2
        @test o.text == _tg_units([0x61, 0x7f]) && !o.canonical
    end
    @test reinterpret(UInt32, t.text) == UInt32[0x61, 0xe9, 0xff]
    # the empty text: no units
    e = _tg_latin1(UInt8[])
    @test LK.PL_promote_text(e) && e.encoding === LK.ENC_WCHAR && e.length == 0 &&
        isempty(e.text)
    # `length` counts the units of the text, not the vector: only the first `length` bytes are the text
    p = LK.PL_chars_t(UInt8[0x61, 0x62, 0x63], 2, LK.ENC_ISO_LATIN_1, false)
    @test LK.PL_promote_text(p) && p.length == 2 && p.text == _tg_units([0x61, 0x62])
    # a wide text is left alone, the same vector
    w = _tg_wide([0x101, 0x20ac])
    bytes = w.text
    @test LK.PL_promote_text(w) && w.text === bytes && w.encoding === LK.ENC_WCHAR &&
        w.length == 2
    # a UTF-8 text is widened byte by byte too: all its bytes, whatever `length` holds (characters here)
    u = _tg_utf8("aā€")
    @test LK.PL_promote_text(u)
    @test u.encoding === LK.ENC_WCHAR && u.length == 6
    @test reinterpret(UInt32, u.text) == UInt32[0x61, 0xc4, 0x81, 0xe2, 0x82, 0xac]
    # canonical is left as it is (upstream's)
    c = LK.PL_chars_t(UInt8[0x61], 1, LK.ENC_ISO_LATIN_1, true)
    @test LK.PL_promote_text(c) && c.canonical
    # any other encoding: the first `length` bytes, one unit each
    for enc in (LK.ENC_UTF16LE, LK.ENC_ANSI)
        x = LK.PL_chars_t(UInt8[0x61, 0x00], 2, enc, false)
        @test LK.PL_promote_text(x) && x.encoding === LK.ENC_WCHAR && x.length == 2
        @test reinterpret(UInt32, x.text) == UInt32[0x61, 0x00]
    end
end

@testset "PL_demote_text: ENC_WCHAR to ISO Latin-1 where every unit is <= 0xff" begin
    t = _tg_wide([0x61, 0xe9, 0xff, 0x00])                      # the character 0 is a unit, not a terminator
    @test LK.PL_demote_text(t)
    @test t.encoding === LK.ENC_ISO_LATIN_1 && t.canonical && t.length == 4
    @test t.text == UInt8[0x61, 0xe9, 0xff, 0x00]
    # one unit above 0xff: refused, the text untouched (upstream's `reperr` leaves it as it was)
    w = _tg_wide([0x61, 0x100])                                 # U+0100: 256 is the first refused
    before = copy(w.text)
    @test !LK.PL_demote_text(w)
    @test w.encoding === LK.ENC_WCHAR && w.text == before && w.length == 2 && !w.canonical
    @test LK.PL_demote_text(_tg_wide([0xff]))                   # U+00FF: 255 is not > 0xff
    # an ISO Latin-1 text is left alone, but marked canonical (upstream sets `canonical` at the end)
    l = _tg_latin1(UInt8[0x61, 0xe9])
    @test LK.PL_demote_text(l) && l.canonical && l.text == UInt8[0x61, 0xe9]
    # the empty wide text
    e = _tg_wide(UInt32[])
    @test LK.PL_demote_text(e) && e.encoding === LK.ENC_ISO_LATIN_1 && isempty(e.text) &&
        e.canonical
    # promote then demote is the identity on an 8-bit text
    r = _tg_latin1(UInt8[0x00, 0x7f, 0x80, 0xff])
    @test LK.PL_promote_text(r) && LK.PL_demote_text(r)
    @test r.encoding === LK.ENC_ISO_LATIN_1 && r.text == UInt8[0x00, 0x7f, 0x80, 0xff] &&
        r.length == 4
    # any other encoding is read as wide units; a vector too short for `length` of them is upstream's overread
    u = LK.PL_chars_t(_tg_units([0x61, 0xe9]), 2, LK.ENC_UTF8, false)
    @test LK.PL_demote_text(u) && u.encoding === LK.ENC_ISO_LATIN_1 &&
        u.text == UInt8[0x61, 0xe9]
    @test_throws BoundsError LK.PL_demote_text(_tg_utf8("a"))
    # PL_canonicalise_text calls it for a wide text that fits: the answer is unchanged by the refactor
    k = _tg_wide([0x61, 0xe9])
    @test LK.PL_canonicalise_text(k) == 1
    @test k.encoding === LK.ENC_ISO_LATIN_1 && k.canonical && k.text == UInt8[0x61, 0xe9]
    k2 = _tg_wide([0x61, 0x101])
    @test LK.PL_canonicalise_text(k2) == 1 && k2.encoding === LK.ENC_WCHAR && k2.canonical
    # the form with flags, no CVT_EXCEPTION: false and no exception pending
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    @test LK.PL_demote_text(ld, _tg_wide([0x61]), UInt32(0))
    @test !LK.PL_demote_text(ld, _tg_wide([0x101]), UInt32(0))
    @test LK.PL_exception(ld, 0) == 0
    @test ld.exception_term == 0
end

# swipl 10.1.20 (evidence/TEXTGAP1/probe_exc.out, `demote`): string_bytes("€", _, iso_latin_1) raises
# error(representation_error(encoding), context(system:string_bytes/3, 'cannot represent text using encoding iso_latin_1')).
@testset "PL_demote_text with CVT_EXCEPTION: representation_error(encoding)" begin
    ld = _tg_engine()
    w = _tg_wide([0x61, 0x20ac])
    before = copy(w.text)
    @test !LK.PL_demote_text(ld, w, LK.CVT_EXCEPTION)
    @test lk_eq(_tg_formal(ld), _tg_f("representation_error", _tg_s("encoding")))
    # the message names the target encoding, as swipl's context does
    @test lk_eq(_tg_message(ld), _tg_s("cannot represent text using encoding iso_latin_1"))
    @test w.encoding === LK.ENC_WCHAR && w.text == before && !w.canonical        # the text untouched by the refusal
    # a text that fits raises nothing, with or without the flag
    ld2 = _tg_engine()
    @test LK.PL_demote_text(ld2, _tg_wide([0x61, 0xe9]), LK.CVT_EXCEPTION)
    @test ld2.exception_term == 0
    # another flag bit does not raise
    ld3 = _tg_engine()
    @test !LK.PL_demote_text(ld3, _tg_wide([0x101]), UInt32(0x1))
    @test ld3.exception_term == 0
end

@testset "textToString: the string of the canonicalised text (swipl's text_to_string/2 rows)" begin
    gd = LK.PL_global_data{_TG}()
    ld = LK.PL_local_data{_TG}(gd)
    # (text, length, codes) are probe_text.out's `tts` lines, swipl 10.1.20
    rows = (
        ("abc", 3, [97, 98, 99]),
        ("é", 1, [233]),
        ("ā€", 2, [257, 8364]),
        ("", 0, Int[]),
        ("aéā", 3, [97, 233, 257])
    )
    for (s, len, codes) in rows
        texts = Any[_tg_utf8(s), _tg_wide(Int.(collect(s)))]    # UTF-8 and wide, whatever the characters
        all(c -> c <= '\u00ff', s) && push!(texts, _tg_latin1(UInt8[UInt8(c) for c in s]))
        for t in texts
            w = LK.textToString(ld, t)
            @test w !== nothing
            str = lk_value(w)
            @test str isa String && str == s
            @test length(str) == len && Int.(collect(str)) == codes
            @test t.canonical                                   # canonicalised in place, as upstream
        end
    end
end

# swipl 10.1.20 (probe_exc.out, `pair`): string_bytes(_, [0xd8,0,0xdc,0], utf16be), a wide text with the surrogate code
# point 0xd800, raises error(representation_error(code_point), _): text_error(ERR_TEXT_INVALID_CODE_POINT).
@testset "textToString: an invalid code point raises representation_error(code_point) and gives nothing" begin
    ld = _tg_engine()
    bad = _tg_wide([0x61, 0xd800])
    @test LK.textToString(ld, bad) === nothing
    @test lk_eq(_tg_formal(ld), _tg_f("representation_error", _tg_s("code_point")))
    @test !bad.canonical                                        # PL_canonicalise_text returned before setting it
    # beyond U+10FFFF is refused the same way
    ld2 = _tg_engine()
    @test LK.textToString(ld2, _tg_wide([0x110000])) === nothing
    @test lk_eq(_tg_formal(ld2), _tg_f("representation_error", _tg_s("code_point")))
    # a good text raises nothing
    ld3 = _tg_engine()
    @test LK.textToString(ld3, _tg_wide([0x61])) !== nothing
    @test ld3.exception_term == 0
end

# PL_unify_text of a PL_STRING goes through textToString: the string is unified, the error of an invalid code point is raised
# and the unification fails (upstream: `if ( (w = textToString(text)) ) return PL_unify(t, w); return FALSE`).
@testset "PL_unify_text PL_STRING: textToString's string, or its error" begin
    ld = _tg_engine()
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_text(ld, t, 0, _tg_utf8("aā"), LK.PL_STRING)
    @test lk_eq(lk_answer(ld, t), lk_gnd(_TG, "aā"))
    @test ld.exception_term == 0
    ld2 = _tg_engine()
    t2 = LK.PL_new_term_ref(ld2)
    @test !LK.PL_unify_text(ld2, t2, 0, _tg_wide([0xd800]), LK.PL_STRING)
    @test lk_eq(_tg_formal(ld2), _tg_f("representation_error", _tg_s("code_point")))
end
