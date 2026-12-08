# ORIGINAL: white-box rows of the pl-fli.c functions ported by LEFTROWS8 (`PL_cvt_i_char`/`schar`/`uchar`/`short`/`ushort`/
# `int64`/`llong`/`string`/`codes`, `PL_cvt_o_string`/`codes`, `PL_unify_chars`, the wide-text functions `PL_new_atom_wchars`,
# `PL_unify_wchars(_diff)`, `PL_put_wchars`, `PL_get_wchars`, `PL_get_list_nchars`/`chars`, `PL_quote`) on an unbooted database
# — no swipl-devel counterpart.
# test/core_lang/test_fli_left8_wb.jl — swipl cannot be asked for a C call of its foreign interface, so the expected values are
# written from pl-fli.c / pl-error.c (a comment per row names the C line's logic). NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L8 = lk_term_type(Union{Int64, Float64, String})
_l8a(x::String) = lk_sym(_L8, Symbol(x))

"A fresh engine without a boot and its database, inside a foreign frame."
function _l8_engine()
    gd = LK.setupProlog(_L8)
    ld = LK.PL_local_data{_L8}(gd)
    LK.PL_open_foreign_frame(ld)
    return ld
end

"A new term reference holding the atom `x`."
function _l8_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, _l8a(x))
    return t
end

"A new term reference holding the integer `i`."
function _l8_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new unbound term reference."
function _l8_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    return t
end

"A new term reference holding the code list of the UTF-8 text `s`."
function _l8_codes(ld, s::String)
    t = _l8_var(ld)
    @test LK.PL_unify_chars(ld, t, LK.PL_CODE_LIST | Int(LK.REP_UTF8), -1, codeunits(s))
    return t
end

"The pending exception's formal as `(name, first argument text)`, and clear the exception."
function _l8_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 3)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    name = String(lk_name(na[1]))
    a1 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a === nothing || (a1 = String(lk_name(a)))
    end
    LK.PL_clear_exception(ld)
    return name, a1
end

@testset "PL_cvt_i_schar / uchar / char (pl-fli.c:1165-1212)" begin
    ld = _l8_engine()

    # _PL_cvt_i_char: an integer in mn..mx is the character; `(char)i` keeps the bits
    @test LK.PL_cvt_i_schar(ld, _l8_int(ld, 5)) === Int8(5)
    @test LK.PL_cvt_i_schar(ld, _l8_int(ld, -128)) === Int8(-128)
    @test LK.PL_cvt_i_schar(ld, _l8_int(ld, 127)) === Int8(127)
    @test LK.PL_cvt_i_uchar(ld, _l8_int(ld, 255)) === UInt8(255)
    @test LK.PL_cvt_i_uchar(ld, _l8_int(ld, 0)) === UInt8(0)

    # a one-character text of ISO Latin-1 is its code: atom 'a'; U+00E9 is 0xE9 (-23 as a signed char)
    @test LK.PL_cvt_i_uchar(ld, _l8_atom(ld, "a")) === UInt8(97)
    @test LK.PL_cvt_i_schar(ld, _l8_atom(ld, "a")) === Int8(97)
    @test LK.PL_cvt_i_uchar(ld, _l8_atom(ld, "é")) === UInt8(0xe9)
    @test LK.PL_cvt_i_schar(ld, _l8_atom(ld, "é")) === Int8(-23)
    # CVT_LIST: the code list [0'a]
    @test LK.PL_cvt_i_uchar(ld, _l8_codes(ld, "a")) === UInt8(97)

    # out of range: an integer is representation_error(char) (mn < 0) or representation_error(uchar)
    @test LK.PL_cvt_i_schar(ld, _l8_int(ld, 128)) === nothing
    @test _l8_formal(ld) == ("representation_error", "char")
    @test LK.PL_cvt_i_schar(ld, _l8_int(ld, -129)) === nothing
    @test _l8_formal(ld) == ("representation_error", "char")
    @test LK.PL_cvt_i_uchar(ld, _l8_int(ld, 256)) === nothing
    @test _l8_formal(ld) == ("representation_error", "uchar")
    @test LK.PL_cvt_i_uchar(ld, _l8_int(ld, -1)) === nothing
    @test _l8_formal(ld) == ("representation_error", "uchar")
    @test LK.PL_cvt_i_uchar(ld, _l8_int(ld, 1 << 40)) === nothing        # not an int, still an integer
    @test _l8_formal(ld) == ("representation_error", "uchar")

    # neither: type_error(integer, X) — a two-character atom, a wide one-character atom
    @test LK.PL_cvt_i_uchar(ld, _l8_atom(ld, "ab")) === nothing
    @test _l8_formal(ld) == ("type_error", "integer")
    @test LK.PL_cvt_i_uchar(ld, _l8_atom(ld, "€")) === nothing
    @test _l8_formal(ld) == ("type_error", "integer")

    # PL_cvt_i_char: `((char) 255 == -1) ? schar : uchar`
    @test LK.PL_cvt_i_char(ld, _l8_int(ld, 100)) === Cchar(100)
    if Cchar === Int8
        @test LK.PL_cvt_i_char(ld, _l8_int(ld, 200)) === nothing
        @test _l8_formal(ld) == ("representation_error", "char")
    else
        @test LK.PL_cvt_i_char(ld, _l8_int(ld, 200)) === UInt8(200)
    end
end

@testset "PL_cvt_i_short / ushort / int64 / llong (pl-fli.c:1214-1318)" begin
    ld = _l8_engine()

    @test LK.PL_cvt_i_short(ld, _l8_int(ld, 32767)) === Int16(32767)
    @test LK.PL_cvt_i_short(ld, _l8_int(ld, -32768)) === Int16(-32768)
    @test LK.PL_cvt_i_short(ld, _l8_int(ld, 32768)) === nothing
    @test _l8_formal(ld) == ("representation_error", "short")
    @test LK.PL_cvt_i_short(ld, _l8_int(ld, 1 << 40)) === nothing
    @test _l8_formal(ld) == ("representation_error", "short")
    @test LK.PL_cvt_i_short(ld, _l8_atom(ld, "a")) === nothing
    @test _l8_formal(ld) == ("type_error", "integer")

    @test LK.PL_cvt_i_ushort(ld, _l8_int(ld, 65535)) === UInt16(65535)
    @test LK.PL_cvt_i_ushort(ld, _l8_int(ld, 0)) === UInt16(0)
    @test LK.PL_cvt_i_ushort(ld, _l8_int(ld, 65536)) === nothing
    @test _l8_formal(ld) == ("representation_error", "ushort")
    @test LK.PL_cvt_i_ushort(ld, _l8_int(ld, -1)) === nothing
    @test _l8_formal(ld) == ("representation_error", "ushort")
    @test LK.PL_cvt_i_ushort(ld, _l8_atom(ld, "a")) === nothing
    @test _l8_formal(ld) == ("type_error", "integer")

    # PL_cvt_i_int64 = PL_get_int64_ex; PL_cvt_i_llong = PL_cvt_i_int64
    for f in (LK.PL_cvt_i_int64, LK.PL_cvt_i_llong)
        @test f(ld, _l8_int(ld, 1 << 40)) == 1 << 40
        @test f(ld, _l8_int(ld, typemin(Int))) == typemin(Int)
        @test f(ld, _l8_atom(ld, "a")) === nothing
        @test _l8_formal(ld) == ("type_error", "integer")
    end
end

@testset "PL_unify_chars, PL_cvt_i_string / codes, PL_cvt_o_string / codes (pl-fli.c:1347-1403, 3674)" begin
    ld = _l8_engine()

    # PL_unify_chars: the type from the flags, the text ISO Latin-1 unless REP_UTF8, `len` the bytes taken
    t = _l8_var(ld)
    @test LK.PL_unify_chars(ld, t, LK.PL_ATOM, -1, UInt8[0xe9])         # ISO Latin-1 0xE9 is U+00E9
    @test lk_eq(LK.PL_get_atom(ld, t), _l8a("é"))
    t = _l8_var(ld)
    @test LK.PL_unify_chars(ld, t, LK.PL_ATOM | Int(LK.REP_UTF8), 1, codeunits("abc"))
    @test lk_eq(LK.PL_get_atom(ld, t), _l8a("a"))
    t = _l8_var(ld)
    @test LK.PL_unify_chars(ld, t, LK.PL_ATOM | Int(LK.REP_UTF8), -1, codeunits("héllo"))
    @test lk_eq(LK.PL_get_atom(ld, t), _l8a("héllo"))
    @test LK.PL_unify_chars(ld, t, LK.PL_ATOM | Int(LK.REP_UTF8), -1, codeunits("héllo"))
    @test !LK.PL_unify_chars(ld, t, LK.PL_ATOM | Int(LK.REP_UTF8), -1, codeunits("other"))

    # PL_cvt_o_string: an ATOM (`PL_ATOM|REP_SP`, UTF-8)
    p = _l8_var(ld)
    @test LK.PL_cvt_o_string(ld, "héllo", p)
    @test lk_eq(LK.PL_get_atom(ld, p), _l8a("héllo"))
    @test LK.PL_cvt_o_string(ld, "héllo", p)
    @test !LK.PL_cvt_o_string(ld, "x", p)

    # PL_cvt_o_codes: the code list of the text; read back through PL_cvt_i_codes (CVT_LIST)
    p = _l8_var(ld)
    @test LK.PL_cvt_o_codes(ld, "hé", p)
    h = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_get_list(ld, p, h, h + 1)
    @test LK.PL_get_integer(ld, h) == 104
    @test LK.PL_cvt_i_codes(ld, p) == codeunits("hé")

    # PL_cvt_i_string: the UTF-8 bytes of an atom or string; an integer is no text: an error is pending (CVT_EXCEPTION)
    @test LK.PL_cvt_i_string(ld, _l8_atom(ld, "héllo")) == codeunits("héllo")
    @test LK.PL_cvt_i_string(ld, _l8_atom(ld, "abc")) == codeunits("abc")
    @test LK.PL_cvt_i_string(ld, _l8_int(ld, 5)) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # a code list is no atom or string (flags lack CVT_LIST)
    @test LK.PL_cvt_i_string(ld, _l8_codes(ld, "ab")) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)

    # PL_cvt_i_codes: only a code (or character) list; an atom is an error
    @test LK.PL_cvt_i_codes(ld, _l8_codes(ld, "a€b")) == codeunits("a€b")
    @test LK.PL_cvt_i_codes(ld, _l8_atom(ld, "abc")) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
end

@testset "wide text: PL_new_atom_wchars, PL_unify_wchars(_diff), PL_put_wchars, PL_get_wchars (pl-fli.c:853-1012, 2161)" begin
    ld = _l8_engine()
    w = UInt32[0x68, 0x20ac, 0x00, 0x41]                    # "h", EURO SIGN, NUL, "A"

    # len == (size_t)-1 is wcslen: up to the first zero; an explicit len takes that many
    a = LK.PL_new_atom_wchars(ld, -1, w)
    @test lk_eq(a, _l8a("h€"))
    @test lk_eq(LK.PL_new_atom_wchars(ld, 2, w), _l8a("h€"))
    @test lk_eq(LK.PL_new_atom_wchars(ld, 1, w), _l8a("h"))
    # an all-Latin-1 wide text is the same atom as the Latin-1 text of it
    @test lk_eq(LK.PL_new_atom_wchars(ld, -1, UInt32[0x61, 0xe9]), _l8a("aé"))

    # PL_unify_wchars: the type from the flags
    t = _l8_var(ld)
    @test LK.PL_unify_wchars(ld, t, LK.PL_ATOM, -1, w)
    @test lk_eq(LK.PL_get_atom(ld, t), _l8a("h€"))
    @test LK.PL_unify_wchars(ld, t, LK.PL_ATOM, 2, w)
    @test !LK.PL_unify_wchars(ld, t, LK.PL_ATOM, 1, w)
    t = _l8_var(ld)
    @test LK.PL_unify_wchars(ld, t, LK.PL_CODE_LIST, 2, w)
    @test LK.PL_cvt_i_codes(ld, t) == codeunits("h€")

    # PL_unify_wchars_diff with a tail: the list's unbound end is left in `tail`
    t = _l8_var(ld)
    tail = _l8_var(ld)
    @test LK.PL_unify_wchars_diff(ld, t, tail, LK.PL_CODE_LIST, 2, UInt32[0x61, 0x62])
    @test LK.PL_unify_nil(ld, tail)
    @test LK.PL_cvt_i_codes(ld, t) == codeunits("ab")

    # PL_put_wchars: `PL_put_variable` then unify — an old value is replaced
    t = _l8_atom(ld, "foo")
    @test LK.PL_put_wchars(ld, t, LK.PL_ATOM, -1, UInt32[0x61, 0x62])
    @test lk_eq(LK.PL_get_atom(ld, t), _l8a("ab"))

    # PL_get_wchars: the text as wide characters, as the flags allow
    @test LK.PL_get_wchars(ld, _l8_atom(ld, "h€"), LK.CVT_ATOM | LK.CVT_STRING) ==
        UInt32[0x68, 0x20ac]
    @test LK.PL_get_wchars(ld, _l8_codes(ld, "ab"), LK.CVT_LIST) == UInt32[0x61, 0x62]
    @test LK.PL_get_wchars(ld, _l8_int(ld, 5), LK.CVT_ATOM | LK.CVT_STRING) === nothing
    @test LK.PL_exception(ld, 0) == 0                       # no CVT_EXCEPTION: no error
end

@testset "PL_get_list_nchars / chars, PL_quote (pl-fli.c:2126-2157, 2241)" begin
    ld = _l8_engine()

    # a code list is its bytes (ISO Latin-1), so is a list of one-character atoms
    @test LK.PL_get_list_nchars(ld, _l8_codes(ld, "ab")) == UInt8[0x61, 0x62]
    @test LK.PL_get_list_chars(ld, _l8_codes(ld, "aé")) == UInt8[0x61, 0xe9]
    t = _l8_var(ld)
    @test LK.PL_unify_chars(ld, t, LK.PL_CHAR_LIST, -1, b"xy")
    @test LK.PL_get_list_chars(ld, t) == UInt8[0x78, 0x79]
    # [] is the empty text; an atom is no list; a code above 0xFF is wide: `codes_or_chars_to_buffer` returns NULL
    nil = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_nil(ld, nil)
    @test LK.PL_get_list_nchars(ld, nil) == UInt8[]
    @test LK.PL_get_list_nchars(ld, _l8_atom(ld, "abc")) === nothing
    @test LK.PL_get_list_nchars(ld, _l8_codes(ld, "€")) === nothing

    # PL_quote: chr, s with every chr doubled, chr; the string ends at its first NUL
    @test LK.PL_quote(Int('\''), b"it's") == b"'it''s'"
    @test LK.PL_quote(Int('"'), b"say \"hi\"") == b"\"say \"\"hi\"\"\""
    @test LK.PL_quote(Int('\''), UInt8[]) == b"''"
    @test LK.PL_quote(Int('\''), UInt8[0x61, 0x62, 0x00, 0x63]) == b"'ab'"
end
