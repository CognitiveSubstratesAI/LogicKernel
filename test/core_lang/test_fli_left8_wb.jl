# ORIGINAL: white-box rows of the pl-fli.c functions ported by LEFTROWS8 (`PL_cvt_i_char`/`schar`/`uchar`/`short`/`ushort`/
# `int64`/`llong`/`uint64`/`ulong`/`ullong`/`string`/`codes`, `PL_cvt_o_string`/`codes`, `PL_unify_chars`, the wide-text functions `PL_new_atom_wchars`,
# `PL_unify_wchars(_diff)`, `PL_put_wchars`, `PL_get_wchars`, `PL_get_list_nchars`/`chars`, `PL_quote`, `PL_get_term_value`) on an unbooted database
# — no swipl-devel counterpart.
# test/core_lang/test_fli_left8_wb.jl — swipl cannot be asked for a C call of its foreign interface, so the expected values are
# written from pl-fli.c / pl-error.c (a comment per row names the C line's logic). NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _L8 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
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

"A new term reference holding `@(i)`."
function _l8_xpce_i(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK._PL_put_xpce_reference_i(ld, t, i)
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

"A new term reference holding the integer `v` of any size (a `BigInt` included), set through the slot."
function _l8_big(ld, v::Integer)
    t = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, t + 1, lk_gnd(_L8, v))             # term reference t is slot t + 1
    return t
end

# pl-fli.c PL_cvt_i_uint64 = PL_get_uint64_ex(p, c) (pl-error.c); PL_cvt_i_ulong and PL_cvt_i_ullong call it (SIZEOF_LONG ==
# SIZEOF_LONG_LONG == 8). pl-error.c: a non-negative tagged int, int64 or bigint up to 2^64-1 is the value; a negative one is
# domain_error(not_less_than_zero, T); one past 2^64-1 is representation_error(uint64_t); anything else type_error(integer, T).
@testset "PL_cvt_i_uint64 / ulong / ullong (pl-fli.c:1271-1321, pl-error.c PL_get_uint64_ex)" begin
    big = BigInt(2)^64
    for f in (LK.PL_cvt_i_uint64, LK.PL_cvt_i_ulong, LK.PL_cvt_i_ullong)
        ld = _l8_engine()
        @test f(ld, _l8_int(ld, 0)) === UInt64(0)
        @test f(ld, _l8_int(ld, 42)) === UInt64(42)
        @test f(ld, _l8_int(ld, typemax(Int))) === UInt64(typemax(Int))
        @test f(ld, _l8_big(ld, big - 1)) === typemax(UInt64)
        @test f(ld, _l8_big(ld, BigInt(typemax(Int)) + 1)) ===
            UInt64(typemax(Int)) + UInt64(1)

        @test f(ld, _l8_int(ld, -1)) === nothing
        @test _l8_formal(ld) == ("domain_error", "not_less_than_zero")
        @test f(ld, _l8_int(ld, typemin(Int))) === nothing
        @test _l8_formal(ld) == ("domain_error", "not_less_than_zero")
        @test f(ld, _l8_big(ld, -big)) === nothing
        @test _l8_formal(ld) == ("domain_error", "not_less_than_zero")
        @test f(ld, _l8_big(ld, big)) === nothing
        @test _l8_formal(ld) == ("representation_error", "uint64_t")
        @test f(ld, _l8_atom(ld, "a")) === nothing
        @test _l8_formal(ld) == ("type_error", "integer")
        t = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_put_float(ld, t, 1.5)
        @test f(ld, t) === nothing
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
    # both representation bits: REP_UTF8 decides the encoding (:3685), and both leave the flags (:3691)
    t = _l8_var(ld)
    @test LK.PL_unify_chars(
        ld, t, LK.PL_ATOM | Int(LK.REP_UTF8 | LK.REP_MB), -1, codeunits("héllo")
    )
    @test lk_eq(LK.PL_get_atom(ld, t), _l8a("héllo"))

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
    @test LK.PL_get_list_nchars(ld, t) === nothing          # still a partial list: its end is in `tail`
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

"The functor word of `name/arity`."
_l8_fd(ld, name::String, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _l8a(name)), arity)

# PL_get_term_value (pl-fli.c:1651-1708): TERM-GENERIC (no term type is named); the expected values are written BY HAND from the C
# (type_map, the `PL_INTEGER` case, `PL_FLOAT`, `PL_ATOM`'s `isTextAtom`/`ATOM_nil` split, `PL_TERM`'s `FUNCTOR_dot2`/`ATOM_dict`
# split): swipl cannot be asked for a C call. NOT RUN when written (edit-only step).
@testset "PL_get_term_value (pl-fli.c:1651-1708)" begin
    ld = _l8_engine()

    # a variable: PL_VARIABLE, the union left unset
    @test LK.PL_get_term_value(ld, _l8_var(ld)) == (LK.PL_VARIABLE, nothing)

    # an integer that fits int64_t: PL_INT64, val->i
    @test LK.PL_get_term_value(ld, _l8_int(ld, 5)) == (LK.PL_INT64, 5)
    @test LK.PL_get_term_value(ld, _l8_int(ld, typemin(Int))) == (LK.PL_INT64, typemin(Int))
    @test LK.PL_get_term_value(ld, _l8_int(ld, typemax(Int))) == (LK.PL_INT64, typemax(Int))

    # a float: PL_FLOAT, val->f
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_float(ld, t, 2.5)
    @test LK.PL_get_term_value(ld, t) == (LK.PL_FLOAT, 2.5)

    # a bignum: PL_INTEGER, val->f the float promotion; a non-integer rational: PL_RATIONAL, likewise
    n = LK.number()
    n.type = LK.V_MPZ
    n.mpz = big(2)^100
    t = _l8_var(ld)
    @test LK.PL_unify_number(ld, t, n)
    @test LK.PL_get_term_value(ld, t) == (LK.PL_INTEGER, 2.0^100)
    n = LK.number()
    n.type = LK.V_MPQ
    n.mpq = Rational{BigInt}(1, 4)
    t = _l8_var(ld)
    @test LK.PL_unify_number(ld, t, n)
    @test LK.PL_get_term_value(ld, t) == (LK.PL_RATIONAL, 0.25)

    # a bignum whose float promotion overflows (1<<10000): returns 0 with the exception pending (float_overflow=error)
    n = LK.number()
    n.type = LK.V_MPZ
    n.mpz = big(2)^10000
    t = _l8_var(ld)
    @test LK.PL_unify_number(ld, t, n)
    @test LK.PL_get_term_value(ld, t) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)

    # a string: PL_STRING, val->s the text
    t = _l8_var(ld)
    @test LK.PL_unify_chars(ld, t, LK.PL_STRING | Int(LK.REP_UTF8), -1, codeunits("héllo"))
    @test LK.PL_get_term_value(ld, t) == (LK.PL_STRING, "héllo")

    # a text atom: PL_ATOM, val->a; [] is PL_NIL (val->a is ATOM_nil); a blob is PL_BLOB
    r = LK.PL_get_term_value(ld, _l8_atom(ld, "abc"))
    @test r !== nothing && r[1] == LK.PL_ATOM && lk_eq(r[2], _l8a("abc"))
    nil = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_nil(ld, nil)
    r = LK.PL_get_term_value(ld, nil)
    @test r !== nothing && r[1] == LK.PL_NIL && LK.is_nil(r[2])
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "l8_blob")
    b = LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, ty)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, b)
    r = LK.PL_get_term_value(ld, t)
    @test r !== nothing && r[1] == LK.PL_BLOB && LK.blob_handle(r[2]) == LK.blob_handle(b)

    # a compound: PL_TERM, val->t the name and arity; a list cell: PL_LIST_PAIR; a dict: PL_DICT
    f = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(
        ld, f, _l8_fd(ld, "f", 2), _l8_atom(ld, "a"), _l8_atom(ld, "b")
    )
    r = LK.PL_get_term_value(ld, f)
    @test r !== nothing && r[1] == LK.PL_TERM
    @test String(lk_name(r[2][1])) == "f" && r[2][2] == 2
    l = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_list(ld, l, _l8_atom(ld, "a"), nil)
    r = LK.PL_get_term_value(ld, l)
    @test r !== nothing && r[1] == LK.PL_LIST_PAIR && r[2][2] == 2
    d = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(
        ld, d, LK.dict_functor(ld, 1), _l8_atom(ld, "tag"), _l8_int(ld, 1),
        _l8_atom(ld, "k")
    )
    r = LK.PL_get_term_value(ld, d)
    @test r !== nothing && r[1] == LK.PL_DICT
    @test String(lk_name(r[2][1])) == "dict" && r[2][2] == 3
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# PL_add_to_protocol / protocol (pl-fli.c:5656, pl-file.c:1594): TERM-GENERIC; the protocol stream is `ld.IO_streams[SNO_PROTOCOL + 1]`
# (`Sprotocol`), `nothing` until protocol/1 sets it. Expected values written by hand from the C (a memory stream "w" stands for the file).
@testset "PL_add_to_protocol (pl-fli.c:5656, pl-file.c:1594)" begin
    ld = _l8_engine()
    @test ld.IO_streams[LK.SNO_PROTOCOL + 1] === nothing
    # no protocol stream: `Sprotocol` is NULL, nothing happens
    @test LK.PL_add_to_protocol(ld, UInt8[0x61, 0x62], 2) === nothing
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    s = LK.Sopenmem(bufp, sizep, "w")
    ld.IO_streams[LK.SNO_PROTOCOL + 1] = s
    # only the first n bytes go out, and the stream is flushed (so the memory buffer holds them at once)
    @test LK.PL_add_to_protocol(ld, collect(codeunits("hello")), 3) === nothing
    @test bufp[] !== nothing && sizep[] == 3 && String(bufp[][1:sizep[]]) == "hel"
    # n == 0 writes nothing; a second call appends
    @test LK.PL_add_to_protocol(ld, collect(codeunits("xyz")), 0) === nothing
    @test sizep[] == 3
    @test LK.PL_add_to_protocol(ld, collect(codeunits("lo!")), 3) === nothing
    @test sizep[] == 6 && String(bufp[][1:sizep[]]) == "hello!"
    # the engine's protocol stream is reset before the memory stream is closed
    ld.IO_streams[LK.SNO_PROTOCOL + 1] = nothing
    LK.Sclose(s)
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# PL_open_resource (pl-fli.c:5383): NOT RUN — it calls `$rc:c_open_resource/3` (boot/rc.pl), a Prolog predicate that exists only in a
# BOOTED database with a resource archive; the testset here has no boot, so the rows are `@test_skip` (Broken in the summary, by
# design) and state what a boot-time test must check: a missing resource gives `nothing` (C: NULL with errno ENOENT), a present one
# a readable stream, and the foreign frame is gone either way (`PL_open_foreign_frame` after the call is the same frame depth).
# (no testset: a leaf testset with no assertion is rejected by the pkgtest-way inert guard; the rows would be
#  `LK.PL_open_resource(gd, ld, nothing, "nosuch", "", "read") === nothing` and `... "present" ... isa LK.IOSTREAM`)

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# PL_new_nil_ref (pl-fli.c:564), in_foreign_frame (:156), PL_free_term_ref (:519): TERM-GENERIC; expected values by hand from the C.
# A reference is a slot position; a frame's references start at `base + SIZEOF_FLIFRAME`; `_l8_engine` has no Prolog frame, so the
# foreign-environment check passes.
@testset "PL_new_nil_ref, in_foreign_frame, PL_free_term_ref (pl-fli.c:564, 156, 519)" begin
    ld = _l8_engine()
    fr0 = ld.fli_context
    # PL_new_nil_ref: a new reference holding [] (not a variable); the frame counts it
    size0 = ld.fliframes[fr0].size
    n = LK.PL_new_nil_ref(ld)
    @test n != 0 && ld.fliframes[fr0].size == size0 + 1
    @test LK.PL_get_nil(ld, n)
    @test !LK.PL_is_variable(ld, n)
    # in_foreign_frame: the frame that holds the position; 0 where none does
    @test LK.in_foreign_frame(ld, n) == fr0
    @test LK.in_foreign_frame(ld, ld.lTop + 5) == 0
    @test LK.in_foreign_frame(ld, ld.lTop) == 0      # one past the last reference: in no frame
    # a position in an outer frame is found from an inner one (the loop climbs `parent`)
    fid = LK.PL_open_foreign_frame(ld)
    fr1 = ld.fli_context
    @test fr1 != fr0
    inner = _l8_int(ld, 1)
    @test LK.in_foreign_frame(ld, inner) == fr1
    @test LK.in_foreign_frame(ld, n) == fr0
    LK.PL_close_foreign_frame(ld, fid)
    @test ld.fli_context == fr0
    # PL_free_term_ref of the LAST reference gives its position back and counts it out
    a = _l8_int(ld, 10)
    b = _l8_int(ld, 20)
    c = _l8_int(ld, 30)
    top_c = ld.lTop
    size_c = ld.fliframes[fr0].size
    LK.PL_free_term_ref(ld, c)
    @test ld.lTop == top_c - 1 && ld.lTop == c
    @test ld.fliframes[fr0].size == size_c - 1
    # a reference that is NOT the last one: marked `term_t_free`, lTop and size unchanged, no_free_before the lowest freed index
    # (after c was freed b IS the last reference: pl-fli.c's `p+1 == lTop` would give it back, so a new reference e first sits above it)
    e = _l8_int(ld, 50)
    @test e == c
    base0 = ld.fliframes[fr0].base + LK.SIZEOF_FLIFRAME
    top_b = ld.lTop
    size_b = ld.fliframes[fr0].size
    LK.PL_free_term_ref(ld, b)
    @test ld.slots[b + 1] == LK.word(LK.builtin_atom("term_t_free"))
    @test ld.lTop == top_b && ld.fliframes[fr0].size == size_b
    @test ld.fliframes[fr0].no_free_before == b - base0
    LK.PL_free_term_ref(ld, a)                       # lower than b: no_free_before moves down
    @test ld.fliframes[fr0].no_free_before == a - base0
    @test ld.slots[a + 1] == LK.word(LK.builtin_atom("term_t_free"))
    d = _l8_int(ld, 40)                              # freeing the older reference b again does not raise it
    LK.PL_free_term_ref(ld, b)
    @test ld.fliframes[fr0].no_free_before == a - base0
    @test LK.PL_get_integer(ld, d) == 40
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# resolveModule (pl-fli.c:5172): a named module is created and found again; none given: the running frame's context module, here
# no frame, so `user`.
@testset "resolveModule (pl-fli.c:5172)" begin
    gd = LK.setupProlog(_L8)
    ld = LK.PL_local_data{_L8}(gd)
    @test LK.resolveModule(gd, ld, nothing) === LK.MODULE_user(gd)
    m = LK.resolveModule(gd, ld, "left8_mod")
    @test lk_eq(m.atom, _l8a("left8_mod"))
    @test LK.resolveModule(gd, ld, "left8_mod") === m
    @test LK.resolveModule(gd, ld, "user") === LK.MODULE_user(gd)
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# PL_license (pl-fli.c:6118) NOT RUN: it calls `system:license/2` (boot/license.pl) of a BOOTED database; the rows are `@test_skip`.
# (no testset, same reason; the row would be `LK.PL_license(gd, ld, "mit", "left8_mod") === nothing`)
# PL_new_nil_ref (pl-fli.c:564), in_foreign_frame (:156), PL_free_term_ref (:519): TERM-GENERIC; expected values by hand from the C.
# A reference is a slot position; a frame's references start at `base + SIZEOF_FLIFRAME`; `_l8_engine` has no Prolog frame, so the
# foreign-environment check passes.
@testset "PL_new_nil_ref, in_foreign_frame, PL_free_term_ref (pl-fli.c:564, 156, 519)" begin
    ld = _l8_engine()
    fr0 = ld.fli_context
    # PL_new_nil_ref: a new reference holding [] (not a variable); the frame counts it
    size0 = ld.fliframes[fr0].size
    n = LK.PL_new_nil_ref(ld)
    @test n != 0 && ld.fliframes[fr0].size == size0 + 1
    @test LK.PL_get_nil(ld, n)
    @test !LK.PL_is_variable(ld, n)
    # in_foreign_frame: the frame that holds the position; 0 where none does
    @test LK.in_foreign_frame(ld, n) == fr0
    @test LK.in_foreign_frame(ld, ld.lTop + 5) == 0
    @test LK.in_foreign_frame(ld, ld.lTop) == 0      # one past the last reference: in no frame
    # a position in an outer frame is found from an inner one (the loop climbs `parent`)
    fid = LK.PL_open_foreign_frame(ld)
    fr1 = ld.fli_context
    @test fr1 != fr0
    inner = _l8_int(ld, 1)
    @test LK.in_foreign_frame(ld, inner) == fr1
    @test LK.in_foreign_frame(ld, n) == fr0
    LK.PL_close_foreign_frame(ld, fid)
    @test ld.fli_context == fr0
    # PL_free_term_ref of the LAST reference gives its position back and counts it out
    a = _l8_int(ld, 10)
    b = _l8_int(ld, 20)
    c = _l8_int(ld, 30)
    top_c = ld.lTop
    size_c = ld.fliframes[fr0].size
    LK.PL_free_term_ref(ld, c)
    @test ld.lTop == top_c - 1 && ld.lTop == c
    @test ld.fliframes[fr0].size == size_c - 1
    # a reference that is NOT the last one: marked `term_t_free`, lTop and size unaltered, no_free_before the lowest freed index
    base0 = ld.fliframes[fr0].base + LK.SIZEOF_FLIFRAME
    top_b = ld.lTop
    size_b = ld.fliframes[fr0].size
    LK.PL_free_term_ref(ld, b)
    @test ld.slots[b + 1] == LK.word(LK.builtin_atom("term_t_free"))
    @test ld.lTop == top_b && ld.fliframes[fr0].size == size_b
    @test ld.fliframes[fr0].no_free_before == b - base0
    LK.PL_free_term_ref(ld, a)                       # lower than b: no_free_before moves down
    @test ld.fliframes[fr0].no_free_before == a - base0
    @test ld.slots[a + 1] == LK.word(LK.builtin_atom("term_t_free"))
    d = _l8_int(ld, 40)                              # freeing the older reference b again does not raise it
    LK.PL_free_term_ref(ld, b)
    @test ld.fliframes[fr0].no_free_before == a - base0
    @test LK.PL_get_integer(ld, d) == 40
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# resolveModule (pl-fli.c:5172): a named module is created and found again; none given: the running frame's context module, here
# no frame, so `user`.
@testset "resolveModule (pl-fli.c:5172)" begin
    gd = LK.setupProlog(_L8)
    ld = LK.PL_local_data{_L8}(gd)
    @test LK.resolveModule(gd, ld, nothing) === LK.MODULE_user(gd)
    m = LK.resolveModule(gd, ld, "left8_mod")
    @test lk_eq(m.atom, _l8a("left8_mod"))
    @test LK.resolveModule(gd, ld, "left8_mod") === m
    @test LK.resolveModule(gd, ld, "user") === LK.MODULE_user(gd)
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# PL_license (pl-fli.c:6118) NOT RUN: it calls `system:license/2` (boot/license.pl) of a BOOTED database; the rows are `@test_skip`.
@testset "PL_license (pl-fli.c:6118) NOT RUN: needs `system:license/2` of a booted database" begin
    gd = LK.setupProlog(_L8)
    ld = LK.PL_local_data{_L8}(gd)
    @test_skip LK.PL_license(gd, ld, "mit", "left8_mod") === nothing
end

# ─────────────────────────────────────────────────────────────────────────────────────────────────
# _PL_unify_xpce_reference (pl-fli.c:4293): TERM-GENERIC; expected values by hand from the C's three cases (bindable `t`, `@(X)`, else).
@testset "_PL_unify_xpce_reference (pl-fli.c:4293)" begin
    ld = _l8_engine()
    # an unbound t becomes @(5) / @(obj)
    t = _l8_var(ld)
    @test LK._PL_unify_xpce_reference(ld, t, (LK.PL_INTEGER, 5))
    @test LK._PL_get_xpce_reference(ld, t) == (LK.PL_INTEGER, 5)
    t = _l8_var(ld)
    @test LK._PL_unify_xpce_reference(ld, t, (LK.PL_ATOM, _l8a("obj")))
    r = LK._PL_get_xpce_reference(ld, t)
    @test r isa Tuple && r[1] == LK.PL_ATOM && lk_eq(r[2], _l8a("obj"))
    # @(5) again: same integer true, another integer false; an atom reference against @(5) false
    @test LK._PL_unify_xpce_reference(ld, _l8_xpce_i(ld, 5), (LK.PL_INTEGER, 5))
    @test !LK._PL_unify_xpce_reference(ld, _l8_xpce_i(ld, 5), (LK.PL_INTEGER, 6))
    @test !LK._PL_unify_xpce_reference(ld, _l8_xpce_i(ld, 5), (LK.PL_ATOM, _l8a("obj")))
    # @(X) with X unbound: X is bound to the reference
    x = _l8_var(ld)
    at = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(
        ld, at, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _l8a("@")), 1), x
    )
    @test LK._PL_unify_xpce_reference(ld, at, (LK.PL_INTEGER, 7))
    @test LK._PL_get_xpce_reference(ld, at) == (LK.PL_INTEGER, 7)
    # a term that is neither unbound nor @/1: false (an atom, another compound)
    @test !LK._PL_unify_xpce_reference(ld, _l8_atom(ld, "a"), (LK.PL_INTEGER, 5))
    @test !LK._PL_unify_xpce_reference(ld, _l8_int(ld, 5), (LK.PL_INTEGER, 5))
    # an integer outside the tagged range: representation_error(pce_reference) where it would bind, false else
    bigi = typemax(Int)
    @test !LK._PL_unify_xpce_reference(ld, _l8_var(ld), (LK.PL_INTEGER, bigi))
    @test _l8_formal(ld) == ("representation_error", "pce_reference")
    # @(X) with X unbound: the same error; @(5) (X not bindable): false, no error
    at2 = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(
        ld,
        at2,
        LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _l8a("@")), 1),
        _l8_var(ld)
    )
    @test !LK._PL_unify_xpce_reference(ld, at2, (LK.PL_INTEGER, bigi))
    @test _l8_formal(ld) == ("representation_error", "pce_reference")
    @test !LK._PL_unify_xpce_reference(ld, _l8_xpce_i(ld, 5), (LK.PL_INTEGER, bigi))
    @test LK.PL_exception(ld, 0) == 0
    @test !LK._PL_unify_xpce_reference(ld, _l8_atom(ld, "a"), (LK.PL_INTEGER, bigi))
    @test LK.PL_exception(ld, 0) == 0
end
