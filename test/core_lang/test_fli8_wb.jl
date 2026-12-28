# ORIGINAL: white-box rows of the pl-fli.c functions FLI8 ports (PL_unify_string_chars, PL_unify_string_nchars,
# PL_put_atom_chars, PL_put_atom_nchars, PL_put_string_chars, PL_put_string_nchars, PL_put_chars, PL_put_list_ncodes,
# PL_put_list_codes, PL_put_list_nchars, PL_put_list_chars, PL_put_uint64, PL_put_pointer, PL_put_list, PL_unify_pointer,
# PL_unify_list_ncodes, PL_unify_list_codes, PL_unify_list_nchars, PL_unify_list_chars)
# on an unbooted database — no swipl-devel counterpart for a C call of the foreign interface. Expected values are the C text's
# (pl-fli.c at 18168e629eab, line numbers in the testset names); no swipl 11.1.0 oracle exists locally.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _F8 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f8a(x::String) = lk_sym(_F8, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f8_engine()
    gd = LK.setupProlog(_F8)
    ld = LK.PL_local_data{_F8}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A new term reference holding the atom `x`."
function _f8_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, _f8a(x))
    return t
end

"A new term reference holding the integer `i`."
function _f8_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new term reference holding a fresh variable."
function _f8_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    return t
end

"A new term reference holding the string `x` (its grounded value, put without the functions under test)."
function _f8_str(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.setSlotValue!(ld, t + 1, LK.mk_gnd(_F8, x))
    return t
end

"The text of the string term reference `t` holds, or `nothing` if it holds no string."
function _f8_string(ld, t)
    LK.PL_is_string(ld, t) || return nothing
    txt = LK.PL_get_text(ld, t, LK.CVT_STRING)
    return txt === nothing ? nothing : LK._text_string(txt)
end

"The elements of the proper list term reference `l` holds (an integer, or the name of an atom), or `nothing`."
function _f8_list(ld, l)
    out = Any[]
    h = LK.PL_new_term_refs(ld, 1)
    tl = LK.PL_copy_term_ref(ld, l)
    while LK.PL_get_list(ld, tl, h, tl)
        i = LK.PL_get_integer(ld, h)
        if i !== nothing
            push!(out, i)
        else
            a = LK.PL_get_atom(ld, h)
            push!(out, a === nothing ? nothing : lk_name(a))
        end
    end
    return LK.PL_get_nil(ld, tl) ? out : nothing
end

const _F8_ABC = collect(codeunits("abc"))

@testset "PL_unify_string_chars, PL_unify_string_nchars (pl-fli.c:3003, :3015)" begin
    _, ld = _f8_engine()
    # an unbound variable gets the string
    v = _f8_var(ld)
    @test LK.PL_unify_string_chars(ld, v, _F8_ABC)
    @test _f8_string(ld, v) == "abc"
    @test !LK.PL_is_atom(ld, v)
    # a string of the same text unifies, another does not; an atom of the same text is no string
    @test LK.PL_unify_string_chars(ld, _f8_str(ld, "abc"), _F8_ABC)
    @test !LK.PL_unify_string_chars(ld, _f8_str(ld, "abd"), _F8_ABC)
    @test !LK.PL_unify_string_chars(ld, _f8_atom(ld, "abc"), _F8_ABC)
    @test !LK.PL_unify_string_chars(ld, _f8_int(ld, 1), _F8_ABC)
    # strlen: the bytes up to the first NUL
    @test LK.PL_unify_string_chars(ld, _f8_str(ld, "ab"), UInt8[0x61, 0x62, 0x00, 0x63])
    @test !LK.PL_unify_string_chars(ld, _f8_str(ld, "abc"), UInt8[0x61, 0x62, 0x00, 0x63])
    # the empty string
    v = _f8_var(ld)
    @test LK.PL_unify_string_chars(ld, v, UInt8[])
    @test _f8_string(ld, v) == ""
    # ISO Latin-1: the byte 0xE9 is the character é
    v = _f8_var(ld)
    @test LK.PL_unify_string_chars(ld, v, UInt8[0x61, 0xE9])
    @test _f8_string(ld, v) == "aé"
    # nchars: the first len bytes (a NUL among them is a character)
    @test LK.PL_unify_string_nchars(ld, _f8_str(ld, "ab"), 2, _F8_ABC)
    @test !LK.PL_unify_string_nchars(ld, _f8_str(ld, "abc"), 2, _F8_ABC)
    v = _f8_var(ld)
    @test LK.PL_unify_string_nchars(ld, v, 3, UInt8[0x61, 0x00, 0x62, 0x63])
    @test _f8_string(ld, v) == "a\0b"
    v = _f8_var(ld)
    @test LK.PL_unify_string_nchars(ld, v, 0, _F8_ABC)
    @test _f8_string(ld, v) == ""
    v = _f8_var(ld)
    @test LK.PL_unify_string_nchars(ld, v, -1, _F8_ABC)      # all of the vector
    @test _f8_string(ld, v) == "abc"
end

@testset "PL_put_atom_chars, PL_put_atom_nchars (pl-fli.c:3063, :3076)" begin
    _, ld = _f8_engine()
    # setHandle(t, a): an integer held before is gone
    t = _f8_int(ld, 9)
    @test LK.PL_put_atom_chars(ld, t, _F8_ABC)
    @test lk_eq(LK.PL_get_atom(ld, t), _f8a("abc"))
    @test LK.PL_get_integer(ld, t) === nothing
    # the atom `PL_new_atom` makes of the same C string
    @test lk_eq(LK.PL_get_atom(ld, t), LK.PL_new_atom(ld, _F8_ABC))
    # strlen: the bytes up to the first NUL
    t = _f8_var(ld)
    @test LK.PL_put_atom_chars(ld, t, UInt8[0x66, 0x6f, 0x00, 0x62])
    @test lk_name(LK.PL_get_atom(ld, t)) == :fo
    # the empty C string
    t = _f8_var(ld)
    @test LK.PL_put_atom_chars(ld, t, UInt8[])
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("")
    # ISO Latin-1
    t = _f8_var(ld)
    @test LK.PL_put_atom_chars(ld, t, UInt8[0x61, 0xE9])
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("aé")
    # nchars: the first len bytes
    t = _f8_int(ld, 3)
    @test LK.PL_put_atom_nchars(ld, t, 2, _F8_ABC)
    @test lk_name(LK.PL_get_atom(ld, t)) == :ab
    t = _f8_var(ld)
    @test LK.PL_put_atom_nchars(ld, t, 0, _F8_ABC)
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("")
    t = _f8_var(ld)
    @test LK.PL_put_atom_nchars(ld, t, -1, _F8_ABC)          # all of the vector
    @test lk_name(LK.PL_get_atom(ld, t)) == :abc
    @test lk_eq(LK.PL_get_atom(ld, t), LK.PL_new_atom_nchars(ld, 3, _F8_ABC))
end

@testset "PL_put_string_chars, PL_put_string_nchars (pl-fli.c:3092, :3107)" begin
    _, ld = _f8_engine()
    t = _f8_int(ld, 9)
    @test LK.PL_put_string_chars(ld, t, _F8_ABC)
    @test _f8_string(ld, t) == "abc"
    @test LK.PL_get_integer(ld, t) === nothing
    @test !LK.PL_is_atom(ld, t)
    # strlen: the bytes up to the first NUL
    t = _f8_var(ld)
    @test LK.PL_put_string_chars(ld, t, UInt8[0x66, 0x6f, 0x00, 0x62])
    @test _f8_string(ld, t) == "fo"
    t = _f8_var(ld)
    @test LK.PL_put_string_chars(ld, t, UInt8[])
    @test _f8_string(ld, t) == ""
    # ISO Latin-1
    t = _f8_var(ld)
    @test LK.PL_put_string_chars(ld, t, UInt8[0x61, 0xE9])
    @test _f8_string(ld, t) == "aé"
    # nchars: the first len bytes, a NUL among them a character
    t = _f8_atom(ld, "x")
    @test LK.PL_put_string_nchars(ld, t, 2, _F8_ABC)
    @test _f8_string(ld, t) == "ab"
    t = _f8_var(ld)
    @test LK.PL_put_string_nchars(ld, t, 3, UInt8[0x61, 0x00, 0x62, 0x63])
    @test _f8_string(ld, t) == "a\0b"
    t = _f8_var(ld)
    @test LK.PL_put_string_nchars(ld, t, 0, _F8_ABC)
    @test _f8_string(ld, t) == ""
    t = _f8_var(ld)
    @test LK.PL_put_string_nchars(ld, t, -1, _F8_ABC)        # all of the vector
    @test _f8_string(ld, t) == "abc"
    # the string put is the string PL_unify_string_chars unifies with
    @test LK.PL_unify_string_chars(ld, t, _F8_ABC)
end

@testset "PL_put_chars (pl-fli.c:3122)" begin
    _, ld = _f8_engine()
    utf8(s::String) = collect(codeunits(s))
    # PL_ATOM, ISO Latin-1: textToAtom, setHandle
    t = _f8_int(ld, 9)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM, -1, _F8_ABC)
    @test lk_eq(LK.PL_get_atom(ld, t), _f8a("abc"))
    @test lk_eq(LK.PL_get_atom(ld, t), LK.PL_new_atom(ld, _F8_ABC))
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM, 2, _F8_ABC)                  # the first len bytes
    @test lk_name(LK.PL_get_atom(ld, t)) == :ab
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM, 1, UInt8[0xE9, 0x61])        # a Latin-1 byte
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("é")
    # PL_ATOM with REP_UTF8: the bytes are UTF-8, one or two bytes a character, three bytes make a wide one
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM | Int(LK.REP_UTF8), -1, utf8("é"))
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("é")
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM | Int(LK.REP_UTF8), -1, utf8("a€"))
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("a€")
    # a byte string without REP_UTF8 is read as ISO Latin-1: the two bytes of é are two characters
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM, -1, utf8("é"))
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("Ã©")
    # PL_STRING: textToString, setHandle
    t = _f8_int(ld, 9)
    @test LK.PL_put_chars(ld, t, LK.PL_STRING, -1, _F8_ABC)
    @test _f8_string(ld, t) == "abc"
    @test LK.PL_get_integer(ld, t) === nothing
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_STRING, 2, _F8_ABC)
    @test _f8_string(ld, t) == "ab"
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_STRING | Int(LK.REP_UTF8), -1, utf8("a€"))
    @test _f8_string(ld, t) == "a€"
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_STRING, 0, _F8_ABC)
    @test _f8_string(ld, t) == ""
    # PL_CODE_LIST: PL_put_variable(t), PL_unify_text
    t = _f8_int(ld, 9)
    @test LK.PL_put_chars(ld, t, LK.PL_CODE_LIST, -1, _F8_ABC)
    @test _f8_list(ld, t) == Any[97, 98, 99]
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_CODE_LIST | Int(LK.REP_UTF8), -1, utf8("é€"))
    @test _f8_list(ld, t) == Any[233, 8364]
    t = _f8_int(ld, 9)
    @test LK.PL_put_chars(ld, t, LK.PL_CODE_LIST, 0, _F8_ABC)              # the empty list
    @test LK.PL_get_nil(ld, t)
    # PL_CHAR_LIST
    t = _f8_int(ld, 9)
    @test LK.PL_put_chars(ld, t, LK.PL_CHAR_LIST, 2, _F8_ABC)
    @test _f8_list(ld, t) == Any[:a, :b]
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_CHAR_LIST | Int(LK.REP_UTF8), -1, utf8("é"))
    @test _f8_list(ld, t) == Any[Symbol("é")]
    # REP_MB is ENC_ANSI, the locale's multibyte; with REP_UTF8 the bytes are UTF-8 and every representation bit is cleared
    t = _f8_var(ld)
    @test LK.PL_put_chars(ld, t, LK.PL_ATOM | Int(LK.REP_MB), -1, _F8_ABC)
    @test lk_name(LK.PL_get_atom(ld, t)) == :abc
    t = _f8_var(ld)
    @test LK.PL_put_chars(
        ld, t, LK.PL_ATOM | Int(LK.REP_UTF8) | Int(LK.REP_MB), -1, utf8("é")
    )
    @test lk_name(LK.PL_get_atom(ld, t)) == Symbol("é")
    # any other type is assert(0)
    @test_throws ErrorException LK.PL_put_chars(ld, _f8_var(ld), LK.PL_INTEGER, -1, _F8_ABC)
end

@testset "PL_put_list_ncodes, PL_put_list_codes (pl-fli.c:3165, :3193)" begin
    _, ld = _f8_engine()
    # len == 0: setHandle(t, ATOM_nil)
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_ncodes(ld, t, 0, _F8_ABC)
    @test LK.PL_get_nil(ld, t)
    @test LK.PL_get_integer(ld, t) === nothing
    # the codes of the first len bytes, a proper list ending in []
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_ncodes(ld, t, 3, _F8_ABC)
    @test LK.PL_is_list(ld, t) && !LK.PL_get_nil(ld, t)
    @test _f8_list(ld, t) == Any[97, 98, 99]
    t = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, t, 2, _F8_ABC)
    @test _f8_list(ld, t) == Any[97, 98]
    t = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, t, 1, _F8_ABC)                         # one cell: [97]
    @test _f8_list(ld, t) == Any[97]
    # `(intptr_t)*chars & 0xff`: a byte above 127 stays 128..255; a NUL byte is the code 0
    t = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, t, 3, UInt8[0xFF, 0x80, 0x00])
    @test _f8_list(ld, t) == Any[255, 128, 0]
    # the list unifies with the list of the same codes, not with another
    l = _f8_var(ld)
    l2 = _f8_var(ld)
    l3 = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, l, 2, _F8_ABC)
    @test LK.PL_put_list_ncodes(ld, l2, 2, _F8_ABC)
    @test LK.PL_put_list_ncodes(ld, l3, 2, UInt8[0x61, 0x63])
    @test LK.PL_unify(ld, l, l2)
    @test !LK.PL_unify(ld, l, l3)
    @test LK.PL_compare(ld, l, l2) == 0
    # codes: strlen, the bytes up to the first NUL
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_codes(ld, t, UInt8[0x61, 0x62, 0x00, 0x63])
    @test _f8_list(ld, t) == Any[97, 98]
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_codes(ld, t, UInt8[])
    @test LK.PL_get_nil(ld, t)
    t = _f8_var(ld)
    @test LK.PL_put_list_codes(ld, t, UInt8[0x00, 0x61])
    @test LK.PL_get_nil(ld, t)
end

@testset "PL_put_list_nchars, PL_put_list_chars (pl-fli.c:3199, :3227)" begin
    _, ld = _f8_engine()
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_nchars(ld, t, 0, _F8_ABC)
    @test LK.PL_get_nil(ld, t)
    # the one-character atoms of the first len bytes
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_nchars(ld, t, 3, _F8_ABC)
    @test LK.PL_is_list(ld, t) && !LK.PL_get_nil(ld, t)
    @test _f8_list(ld, t) == Any[:a, :b, :c]
    t = _f8_var(ld)
    @test LK.PL_put_list_nchars(ld, t, 2, _F8_ABC)
    @test _f8_list(ld, t) == Any[:a, :b]
    t = _f8_var(ld)
    @test LK.PL_put_list_nchars(ld, t, 1, _F8_ABC)
    @test _f8_list(ld, t) == Any[:a]
    # `codeToAtom(*chars & 0xff)`: the byte 0xE9 is the atom é
    t = _f8_var(ld)
    @test LK.PL_put_list_nchars(ld, t, 2, UInt8[0xE9, 0x61])
    @test _f8_list(ld, t) == Any[Symbol("é"), :a]
    # the elements are the atoms codeToAtom makes
    h = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_get_list(ld, t, h, LK.PL_new_term_refs(ld, 1))
    @test lk_eq(LK.PL_get_atom(ld, h), LK.codeToAtom(_F8, Int(0xE9)))
    # a NUL byte is the atom of the character 0 (NUL-ATOM-1)
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_nchars(ld, t, 3, UInt8[0x61, 0x00, 0x62])
    @test _f8_list(ld, t) == Any[:a, LK._sym_of_text("\0"), :b]
    # chars: strlen, the bytes up to the first NUL
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_chars(ld, t, UInt8[0x61, 0x62, 0x00, 0x63])
    @test _f8_list(ld, t) == Any[:a, :b]
    t = _f8_int(ld, 9)
    @test LK.PL_put_list_chars(ld, t, UInt8[])
    @test LK.PL_get_nil(ld, t)
end

@testset "PL_put_uint64 (pl-fli.c:3244)" begin
    _, ld = _f8_engine()
    n = LK.number()
    # (int64_t)i >= 0: put_uint64 is an int64
    t = _f8_atom(ld, "a")
    @test LK.PL_put_uint64(ld, t, UInt64(5))
    @test LK.PL_get_int64(ld, t) == 5
    @test !LK.PL_is_atom(ld, t)
    t = _f8_var(ld)
    @test LK.PL_put_uint64(ld, t, UInt64(0))                                # zero is on the small side
    @test LK.PL_get_int64(ld, t) == 0
    t = _f8_var(ld)
    @test LK.PL_put_uint64(ld, t, UInt64(typemax(Int64)))
    @test LK.PL_get_int64(ld, t) == typemax(Int64)
    # past Int64: the big integer
    i = UInt64(typemax(Int64)) + UInt64(5)                                  # 2^63 + 4
    t = _f8_int(ld, 3)
    @test LK.PL_put_uint64(ld, t, i)
    @test LK.PL_get_number(ld, t, n)
    @test n.type == LK.V_MPZ && n.mpz == BigInt(i)
    @test LK.PL_get_int64(ld, t) === nothing
    t = _f8_var(ld)
    @test LK.PL_put_uint64(ld, t, typemax(UInt64))
    @test LK.PL_get_number(ld, t, n)
    @test n.type == LK.V_MPZ && n.mpz == BigInt(typemax(UInt64))
    # what is put is what PL_unify_uint64 compares with
    @test LK.PL_unify_uint64(ld, t, typemax(UInt64))
    @test !LK.PL_unify_uint64(ld, t, typemax(UInt64) - UInt64(1))
end

@testset "PL_put_pointer, PL_unify_pointer (pl-fli.c:3275, :3810)" begin
    _, ld = _f8_engine()
    # the pointer is the integer pointerToInt makes (the identity)
    t = _f8_atom(ld, "a")
    @test LK.PL_put_pointer(ld, t, 1234)
    @test LK.PL_get_int64(ld, t) == 1234
    @test !LK.PL_is_atom(ld, t)
    @test LK.PL_get_pointer_ex(ld, t) == 1234                               # the round trip
    t = _f8_var(ld)
    @test LK.PL_put_pointer(ld, t, 0)                                       # NULL
    @test LK.PL_get_int64(ld, t) == 0
    t = _f8_var(ld)
    @test !LK.PL_put_pointer(ld, t, typemax(Int))                           # past the tagged word: representation_error(address)
    @test LK.PL_exception(ld, 0) != 0 && LK.PL_is_variable(ld, t)
    LK.PL_clear_exception(ld)
    t = _f8_var(ld)
    @test LK.PL_put_pointer(ld, t, -7)                                      # (int64_t)i of a high address
    @test LK.PL_get_pointer_ex(ld, t) == -7
    # PL_unify_pointer: an unbound variable gets the integer, a bound one must be equal
    v = _f8_var(ld)
    @test LK.PL_unify_pointer(ld, v, 4096)
    @test LK.PL_get_int64(ld, v) == 4096
    @test LK.PL_unify_pointer(ld, v, 4096)
    @test !LK.PL_unify_pointer(ld, v, 4097)
    @test !LK.PL_unify_pointer(ld, _f8_int(ld, 8), 8)                       # a plain integer is not the pointer (0bf03c7fb)
    @test !LK.PL_unify_pointer(ld, _f8_int(ld, 8), 9)
    # PL_unify_atomic: no type error for a term that is no integer
    @test !LK.PL_unify_pointer(ld, _f8_atom(ld, "a"), 8)
    @test LK.PL_exception(ld, 0) == 0
    # past the tagged range: representation_error(address)
    v = _f8_var(ld)
    @test !LK.PL_unify_pointer(ld, v, typemax(Int))
    @test LK.PL_exception(ld, 0) != 0 && LK.PL_is_variable(ld, v)
    LK.PL_clear_exception(ld)
end

@testset "PL_put_list (pl-fli.c:3322)" begin
    _, ld = _f8_engine()
    # a list cell whose head and tail are fresh variables
    l = _f8_int(ld, 9)
    @test LK.PL_put_list(ld, l)
    @test LK.PL_is_list(ld, l) && !LK.PL_get_nil(ld, l)
    @test LK.PL_get_integer(ld, l) === nothing
    h = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_get_list(ld, l, h, h + 1)
    @test LK.PL_is_variable(ld, h) && LK.PL_is_variable(ld, h + 1)
    # the arguments are distinct: binding one leaves the other
    @test LK.PL_unify_integer(ld, h, 5)
    @test LK.PL_is_variable(ld, h + 1)
    @test LK.PL_unify_nil(ld, h + 1)
    @test _f8_list(ld, l) == Any[5]
    # the name and arity of the cell are '[|]'/2
    na = LK.PL_get_name_arity(ld, l)
    @test na !== nothing && na[2] == 2
    # two cells are two lists
    l1 = _f8_var(ld)
    l2 = _f8_var(ld)
    @test LK.PL_put_list(ld, l1) && LK.PL_put_list(ld, l2)
    @test LK.PL_get_list(ld, l1, h, h + 1)
    @test LK.PL_unify_integer(ld, h, 1)
    @test LK.PL_get_list(ld, l2, h, h + 1)
    @test LK.PL_is_variable(ld, h)
    # a list put over an atom
    t = _f8_atom(ld, "x")
    @test LK.PL_put_list(ld, t)
    @test !LK.PL_is_atom(ld, t) && LK.PL_is_list(ld, t)
end

@testset "PL_unify_list_ncodes, PL_unify_list_codes (pl-fli.c:3599, :3627)" begin
    _, ld = _f8_engine()
    # a variable: the list is put (PL_put_list_ncodes) and unified
    v = _f8_var(ld)
    @test LK.PL_unify_list_ncodes(ld, v, 2, _F8_ABC)
    @test _f8_list(ld, v) == Any[97, 98]
    v = _f8_var(ld)
    @test LK.PL_unify_list_ncodes(ld, v, 0, _F8_ABC)
    @test LK.PL_get_nil(ld, v)
    # a bound list: walked cell by cell, the codes `& 0xff`
    l = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, l, 2, _F8_ABC)
    @test LK.PL_unify_list_ncodes(ld, l, 2, _F8_ABC)
    @test !LK.PL_unify_list_ncodes(ld, l, 2, UInt8[0x61, 0x63])             # the second code differs
    @test !LK.PL_unify_list_ncodes(ld, l, 3, _F8_ABC)                       # the list is shorter: the third unify_list fails
    @test !LK.PL_unify_list_ncodes(ld, l, 1, _F8_ABC)                       # the list is longer: the tail is no []
    @test !LK.PL_unify_list_ncodes(ld, l, 0, _F8_ABC)
    @test _f8_list(ld, l) == Any[97, 98]                                    # nothing was bound by the failures
    l = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, l, 2, UInt8[0xE9, 0xFF])
    @test LK.PL_unify_list_ncodes(ld, l, 2, UInt8[0xE9, 0xFF])
    # a list of unbound cells is bound
    l = _f8_var(ld)
    @test LK.PL_put_list(ld, l)
    @test LK.PL_unify_list_ncodes(ld, l, 2, _F8_ABC)
    @test _f8_list(ld, l) == Any[97, 98]
    # [] and non-lists
    t = _f8_int(ld, 9)
    @test LK.PL_put_nil(ld, t)
    @test LK.PL_unify_list_ncodes(ld, t, 0, _F8_ABC)
    @test !LK.PL_unify_list_ncodes(ld, t, 1, _F8_ABC)
    @test !LK.PL_unify_list_ncodes(ld, _f8_atom(ld, "a"), 1, _F8_ABC)
    @test !LK.PL_unify_list_ncodes(ld, _f8_int(ld, 3), 0, _F8_ABC)
    # codes: strlen, the bytes up to the first NUL
    v = _f8_var(ld)
    @test LK.PL_unify_list_codes(ld, v, UInt8[0x61, 0x62, 0x00, 0x63])
    @test _f8_list(ld, v) == Any[97, 98]
    l = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, l, 2, _F8_ABC)
    @test LK.PL_unify_list_codes(ld, l, UInt8[0x61, 0x62, 0x00])
    @test !LK.PL_unify_list_codes(ld, l, UInt8[0x61, 0x62, 0x63])
    v = _f8_var(ld)
    @test LK.PL_unify_list_codes(ld, v, UInt8[])
    @test LK.PL_get_nil(ld, v)
end

@testset "PL_unify_list_nchars, PL_unify_list_chars (pl-fli.c:3631, :3659)" begin
    _, ld = _f8_engine()
    v = _f8_var(ld)
    @test LK.PL_unify_list_nchars(ld, v, 2, _F8_ABC)
    @test _f8_list(ld, v) == Any[:a, :b]
    v = _f8_var(ld)
    @test LK.PL_unify_list_nchars(ld, v, 0, _F8_ABC)
    @test LK.PL_get_nil(ld, v)
    l = _f8_var(ld)
    @test LK.PL_put_list_nchars(ld, l, 2, _F8_ABC)
    @test LK.PL_unify_list_nchars(ld, l, 2, _F8_ABC)
    @test !LK.PL_unify_list_nchars(ld, l, 2, UInt8[0x61, 0x63])
    @test !LK.PL_unify_list_nchars(ld, l, 3, _F8_ABC)
    @test !LK.PL_unify_list_nchars(ld, l, 1, _F8_ABC)
    @test !LK.PL_unify_list_nchars(ld, l, 0, _F8_ABC)
    @test _f8_list(ld, l) == Any[:a, :b]
    # `codeToAtom(*chars & 0xff)`: the byte 0xE9 is the atom é
    l = _f8_var(ld)
    @test LK.PL_put_list_nchars(ld, l, 2, UInt8[0xE9, 0x61])
    @test LK.PL_unify_list_nchars(ld, l, 2, UInt8[0xE9, 0x61])
    @test !LK.PL_unify_list_nchars(ld, l, 2, UInt8[0x65, 0x61])
    # a list of codes is no list of atoms
    l = _f8_var(ld)
    @test LK.PL_put_list_ncodes(ld, l, 2, _F8_ABC)
    @test !LK.PL_unify_list_nchars(ld, l, 2, _F8_ABC)
    # a list of unbound cells is bound
    l = _f8_var(ld)
    @test LK.PL_put_list(ld, l)
    @test LK.PL_unify_list_nchars(ld, l, 2, _F8_ABC)
    @test _f8_list(ld, l) == Any[:a, :b]
    t = _f8_int(ld, 9)
    @test LK.PL_put_nil(ld, t)
    @test LK.PL_unify_list_nchars(ld, t, 0, _F8_ABC)
    @test !LK.PL_unify_list_nchars(ld, t, 1, _F8_ABC)
    @test !LK.PL_unify_list_nchars(ld, _f8_atom(ld, "a"), 1, _F8_ABC)
    # a NUL byte is the atom of code 0 (pl-fli.c:3648, codeToAtom): it is not `b`, and unbound cells take it
    l = _f8_var(ld)
    @test LK.PL_put_list_nchars(ld, l, 2, _F8_ABC)
    @test !LK.PL_unify_list_nchars(ld, l, 2, UInt8[0x61, 0x00])
    l = _f8_var(ld)
    @test LK.PL_put_list(ld, l)
    @test LK.PL_unify_list_nchars(ld, l, 2, UInt8[0x61, 0x00])
    @test LK.PL_unify_list_nchars(ld, l, 2, UInt8[0x61, 0x00])
    @test !LK.PL_unify_list_nchars(ld, l, 2, _F8_ABC)
    @test LK.PL_exception(ld, 0) == 0
    # chars: strlen, the bytes up to the first NUL
    v = _f8_var(ld)
    @test LK.PL_unify_list_chars(ld, v, UInt8[0x61, 0x62, 0x00, 0x63])
    @test _f8_list(ld, v) == Any[:a, :b]
    l = _f8_var(ld)
    @test LK.PL_put_list_nchars(ld, l, 2, _F8_ABC)
    @test LK.PL_unify_list_chars(ld, l, UInt8[0x61, 0x62, 0x00])
    @test !LK.PL_unify_list_chars(ld, l, UInt8[0x61, 0x62, 0x63])
    v = _f8_var(ld)
    @test LK.PL_unify_list_chars(ld, v, UInt8[])
    @test LK.PL_get_nil(ld, v)
end
