# ORIGINAL: white-box rows of the pl-fli.c functions FLI9 ports (PL_get_nchars, PL_get_chars, PL_get_text_as_atom, PL_get_uint64,
# PL_get_uintptr, PL_get_pointer, PL_get_compound_name_arity_sz, PL_get_compound_name_arity, PL_get_module, PL_get_arg_sz,
# PL_get_arg) on an unbooted database — no swipl-devel counterpart for a C call of the foreign interface. Expected values are the
# C text's (pl-fli.c at 18168e629eab, line numbers in the testset names); no swipl 11.1.0 oracle exists locally.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
const _F9 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f9a(x::String) = lk_sym(_F9, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f9_engine()
    gd = LK.setupProlog(_F9)
    ld = LK.PL_local_data{_F9}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A new term reference holding the atom `x`."
function _f9_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, _f9a(x))
    return t
end

"A new term reference holding the integer `i`."
function _f9_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new term reference holding a fresh variable."
function _f9_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    return t
end

"A new term reference holding the string `x` (its grounded value, put without the functions under test)."
function _f9_str(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.setSlotValue!(ld, t + 1, LK.mk_gnd(_F9, x))
    return t
end

"A new term reference holding `name(_, ..., _)` of `arity` fresh variables."
function _f9_compound(ld, name::String, arity::Int)
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f9a(name)), arity)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_functor(ld, t, f)
    return t
end

const _F9_UTF8 = LK.REP_UTF8

@testset "PL_get_nchars, PL_get_chars (pl-fli.c:2184, :2207)" begin
    _, ld = _f9_engine()
    # an atom: its bytes and their count
    r = LK.PL_get_nchars(ld, _f9_atom(ld, "abc"), LK.CVT_ATOM | _F9_UTF8)
    @test r !== nothing && r[1] == 3 && r[2] == collect(codeunits("abc"))
    # a character above ASCII is recoded as UTF-8: two bytes, the length is the byte count
    r = LK.PL_get_nchars(ld, _f9_atom(ld, "é"), LK.CVT_ATOM | _F9_UTF8)
    @test r !== nothing && r[1] == 2 && r[2] == UInt8[0xc3, 0xa9]
    # a string needs CVT_STRING
    r = LK.PL_get_nchars(ld, _f9_str(ld, "hi"), LK.CVT_STRING | _F9_UTF8)
    @test r !== nothing && r[1] == 2 && r[2] == collect(codeunits("hi"))
    @test LK.PL_get_nchars(ld, _f9_str(ld, "hi"), LK.CVT_ATOM | _F9_UTF8) === nothing
    @test LK.PL_get_nchars(ld, _f9_atom(ld, "a"), LK.CVT_STRING | _F9_UTF8) === nothing
    # an integer needs CVT_INTEGER
    r = LK.PL_get_nchars(ld, _f9_int(ld, 42), LK.CVT_INTEGER | _F9_UTF8)
    @test r !== nothing && r[1] == 2 && r[2] == collect(codeunits("42"))
    @test LK.PL_get_nchars(ld, _f9_int(ld, 42), LK.CVT_ATOM | _F9_UTF8) === nothing
    # no text: a variable, a compound
    @test LK.PL_get_nchars(ld, _f9_var(ld), LK.CVT_ATOM | _F9_UTF8) === nothing
    @test LK.PL_get_nchars(ld, _f9_compound(ld, "f9a", 1), LK.CVT_ATOM | _F9_UTF8) ===
        nothing
    # the empty atom: length 0
    r = LK.PL_get_nchars(ld, _f9_atom(ld, ""), LK.CVT_ATOM | _F9_UTF8)
    @test r !== nothing && r[1] == 0 && isempty(r[2])
    # no REP_* flag: the target is ISO Latin-1, one byte a character; a character above 0xff has no such text
    r = LK.PL_get_nchars(ld, _f9_atom(ld, "é"), LK.CVT_ATOM)
    @test r !== nothing && r[1] == 1 && r[2] == UInt8[0xe9]
    @test LK.PL_get_nchars(ld, _f9_atom(ld, "\u0101"), LK.CVT_ATOM) === nothing
    # PL_get_chars: the bytes only
    @test LK.PL_get_chars(ld, _f9_atom(ld, "abc"), LK.CVT_ATOM | _F9_UTF8) ==
        collect(codeunits("abc"))
    @test LK.PL_get_chars(ld, _f9_atom(ld, "é"), LK.CVT_ATOM | _F9_UTF8) ==
        UInt8[0xc3, 0xa9]
    @test LK.PL_get_chars(ld, _f9_int(ld, 7), LK.CVT_ATOM | _F9_UTF8) === nothing
end

@testset "PL_get_text_as_atom (pl-fli.c:2213)" begin
    _, ld = _f9_engine()
    # an atom is the answer whatever the flags (isAtom(w))
    a = LK.PL_get_text_as_atom(ld, _f9_atom(ld, "abc"), UInt32(0))
    @test a !== nothing && String(lk_name(a)) == "abc"
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_nil(ld, t)                                              # the non-text atom []
    a = LK.PL_get_text_as_atom(ld, t, UInt32(0))
    @test a !== nothing && LK.PL_get_nil(ld, t)
    # a string becomes the atom of its text, and that is the atom a put of the same text gives
    a = LK.PL_get_text_as_atom(ld, _f9_str(ld, "xyz"), LK.CVT_STRING)
    @test a !== nothing && String(lk_name(a)) == "xyz"
    @test LK.sym_key(a) == LK.sym_key(_f9a("xyz"))
    # an integer as text, as the flags allow it
    a = LK.PL_get_text_as_atom(ld, _f9_int(ld, 42), LK.CVT_INTEGER)
    @test a !== nothing && String(lk_name(a)) == "42"
    @test LK.PL_get_text_as_atom(ld, _f9_int(ld, 42), LK.CVT_STRING) === nothing
    @test LK.PL_get_text_as_atom(ld, _f9_str(ld, "xyz"), LK.CVT_ATOM) === nothing
    # a character above ASCII
    a = LK.PL_get_text_as_atom(ld, _f9_str(ld, "é"), LK.CVT_STRING)
    @test a !== nothing && String(lk_name(a)) == "é"
    # no text: a variable, a compound
    @test LK.PL_get_text_as_atom(ld, _f9_var(ld), LK.CVT_ALL) === nothing
    @test LK.PL_get_text_as_atom(
        ld, _f9_compound(ld, "f9b", 2), LK.CVT_ATOM | LK.CVT_STRING
    ) === nothing
end

@testset "PL_get_uint64, PL_get_uintptr, PL_get_pointer (pl-fli.c:2346, :2376, :2461)" begin
    _, ld = _f9_engine()
    # PL_get_uint64: pl_get_uint64 with ex false
    @test LK.PL_get_uint64(ld, _f9_int(ld, 0)) == UInt64(0)
    @test LK.PL_get_uint64(ld, _f9_int(ld, 5)) == UInt64(5)
    @test LK.PL_get_uint64(ld, _f9_int(ld, typemax(Int))) == UInt64(typemax(Int))
    @test LK.PL_get_uint64(ld, _f9_int(ld, -1)) === nothing                 # no error raised (ex false)
    @test LK.PL_exception(ld, 0) == 0
    @test LK.PL_get_uint64(ld, _f9_atom(ld, "a")) === nothing
    @test LK.PL_exception(ld, 0) == 0
    @test LK.PL_get_uint64(ld, _f9_var(ld)) === nothing
    t = _f9_var(ld)
    @test LK.PL_put_uint64(ld, t, typemax(UInt64))                          # a big integer
    @test LK.PL_get_uint64(ld, t) == typemax(UInt64)
    # PL_get_uintptr: an int64 from 0
    @test LK.PL_get_uintptr(ld, _f9_int(ld, 0)) == UInt(0)
    @test LK.PL_get_uintptr(ld, _f9_int(ld, 77)) == UInt(77)
    @test LK.PL_get_uintptr(ld, _f9_int(ld, typemax(Int))) == UInt(typemax(Int))
    @test LK.PL_get_uintptr(ld, _f9_int(ld, -1)) === nothing                # val < 0
    @test LK.PL_get_uintptr(ld, _f9_int(ld, typemin(Int))) === nothing
    @test LK.PL_get_uintptr(ld, _f9_atom(ld, "a")) === nothing
    @test LK.PL_get_uintptr(ld, t) === nothing                              # 2^64-1 is no int64
    # PL_get_pointer: a pointer integer only (0bf03c7fb), a negative one too (the cast keeps the bits)
    for i in (1234, 0, -7)
        q = _f9_var(ld)
        @test LK.PL_put_pointer(ld, q, i) && LK.PL_get_pointer(ld, q) == i
        @test LK.PL_get_pointer(ld, _f9_int(ld, i)) === nothing
    end
    @test LK.PL_get_pointer(ld, _f9_int(ld, typemax(Int))) === nothing
    @test LK.PL_get_pointer(ld, _f9_atom(ld, "a")) === nothing
    @test LK.PL_exception(ld, 0) == 0                                       # no type_error(address, _): that is the _ex's
    @test LK.PL_get_pointer(ld, t) === nothing
    # the round trip of PL_put_pointer
    p = _f9_var(ld)
    @test LK.PL_put_pointer(ld, p, 4096)
    @test LK.PL_get_pointer(ld, p) == 4096
    @test LK.PL_get_uintptr(ld, p) == UInt(4096)
end

@testset "PL_get_compound_name_arity_sz, PL_get_compound_name_arity (pl-fli.c:2521, :2540)" begin
    _, ld = _f9_engine()
    t = _f9_compound(ld, "f9c", 3)
    for get in (LK.PL_get_compound_name_arity_sz, LK.PL_get_compound_name_arity)
        r = get(ld, t)
        @test r !== nothing && String(lk_name(r[1])) == "f9c" && r[2] == 3
        # an atom is no compound (PL_get_name_arity reads it as name/0)
        @test get(ld, _f9_atom(ld, "f9c")) === nothing
        @test get(ld, _f9_int(ld, 3)) === nothing
        @test get(ld, _f9_str(ld, "f9c")) === nothing
        @test get(ld, _f9_var(ld)) === nothing
    end
    @test LK.PL_get_name_arity(ld, _f9_atom(ld, "f9c")) !== nothing         # the contrast
    # a list cell is '[|]'/2
    l = _f9_var(ld)
    @test LK.PL_put_list(ld, l)
    r = LK.PL_get_compound_name_arity(ld, l)
    @test r !== nothing && r[2] == 2
    # the name and the arity are PL_get_name_arity's
    a = LK.PL_get_compound_name_arity(ld, t)                  # no `==` on terms: the second term type refuses it
    b = LK.PL_get_name_arity(ld, t)
    @test (String(lk_name(a[1])), a[2]) == (String(lk_name(b[1])), b[2])
    # a zero-arity compound's functor is an atom (put as the name): no compound
    z = _f9_compound(ld, "f9z", 0)
    @test LK.PL_get_compound_name_arity_sz(ld, z) === nothing
end

@testset "PL_get_module (pl-fli.c:2588)" begin
    gd, ld = _f9_engine()
    ta = _f9_atom(ld, "m9a")
    m = LK.PL_get_module(ld, ta)
    @test m !== nothing
    @test m === LK.lookupModule(LK._query_gd(ld), _f9a("m9a"))              # *m = lookupModule(a)
    @test LK.PL_get_module(ld, _f9_atom(ld, "m9a")) === m                   # the same atom, the same module
    mb = LK.PL_get_module(ld, _f9_atom(ld, "m9b"))
    @test mb !== nothing && mb !== m
    # only an atom names a module
    @test LK.PL_get_module(ld, _f9_int(ld, 3)) === nothing
    @test LK.PL_get_module(ld, _f9_var(ld)) === nothing
    @test LK.PL_get_module(ld, _f9_str(ld, "m9a")) === nothing
    @test LK.PL_get_module(ld, _f9_compound(ld, "m9a", 1)) === nothing
    @test LK.PL_exception(ld, 0) == 0                                       # no error, as PL_get_module_ex would raise
end

@testset "PL_get_arg_sz, PL_get_arg (pl-fli.c:2637, :2655)" begin
    _, ld = _f9_engine()
    t = _f9_compound(ld, "f9d", 3)
    a = LK.PL_new_term_refs(ld, 1)
    # each argument is a cell of the compound: binding what was got binds the argument
    for (i, v) in ((1, 10), (2, 20), (3, 30))
        @test LK.PL_get_arg_sz(ld, i, t, a)
        @test LK.PL_is_variable(ld, a)
        @test LK.PL_unify_integer(ld, a, v)
    end
    for (i, v) in ((1, 10), (2, 20), (3, 30))
        b = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_get_arg_sz(ld, i, t, b)
        @test LK.PL_get_integer(ld, b) == v
        @test LK.PL_get_arg(ld, i, t, b)
        @test LK.PL_get_integer(ld, b) == v
    end
    # an index out of 1..arity: false, `a` left as it is
    @test LK.PL_put_integer(ld, a, 99)
    @test !LK.PL_get_arg_sz(ld, 0, t, a)
    @test !LK.PL_get_arg_sz(ld, 4, t, a)
    @test !LK.PL_get_arg(ld, 0, t, a)
    @test !LK.PL_get_arg(ld, 4, t, a)
    @test LK.PL_get_integer(ld, a) == 99
    # no compound: false
    @test !LK.PL_get_arg_sz(ld, 1, _f9_atom(ld, "f9d"), a)
    @test !LK.PL_get_arg_sz(ld, 1, _f9_int(ld, 1), a)
    @test !LK.PL_get_arg_sz(ld, 1, _f9_var(ld), a)
    @test !LK.PL_get_arg_sz(ld, 1, _f9_str(ld, "f9d"), a)
    @test LK.PL_get_integer(ld, a) == 99
    # a list cell has two arguments
    l = _f9_var(ld)
    @test LK.PL_put_list(ld, l)
    @test LK.PL_get_arg_sz(ld, 2, l, a)
    @test LK.PL_unify_nil(ld, a)
    @test LK.PL_get_arg_sz(ld, 1, l, a)
    @test LK.PL_unify_integer(ld, a, 5)
    @test !LK.PL_get_arg_sz(ld, 3, l, a)
    # a negative index is a fatal error (PL_get_arg's int index)
    @test fatal_text(() -> LK.PL_get_arg(ld, -1, t, a), ld) ==
        "PL_get_arg() negative index: -1"
end
