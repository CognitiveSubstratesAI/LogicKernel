# ORIGINAL: PORT-Q5's and PORT-Q5b's gate — the PL_cvt_* converters, PL_same_compound and the accessors of pl-fli.c (src/pl-fli.jl) on term references; upstream has no such test.
# test/foreign/test_fli_class_a_swipl.jl — on every term type (it builds its values with term_under_test.jl's
# interface and the shared rules helpers, whose engine `_rdb` is generic over the term type).
#
# The PL_cvt_* functions are C-interface contracts that no Prolog goal reaches directly, so swipl 10.1.20
# cannot be asked for their answers: the expected values are written from pl-fli.c:1233-1420 and
# pl-error.c at the pin (each converter is a thin call of a `*_ex` reader or a unifier; the error
# terms are the readers'), and the type of each value is the C type's: `int` is 32 bits, `size_t` is
# unsigned, `float` is a narrowed double. The error a failed converter leaves pending is read as its
# formal term (`type_error(integer, a)`, `representation_error(int)`, `domain_error(not_less_than_zero, -1)`,
# `instantiation_error`).
# PORT-Q5b's rows (PL_get_head ... PL_foreign_context_predicate) are written from pl-fli.c at the pin 18168e62: lines
# 692-701 (PL_new_atom_nchars), 745 (PL_atom_index/from_index), 791 (_PL_cons_small_int), 1017 (PL_utf8_strlen),
# 1137 (PL_cvt_set_encoding), 1413 (PL_cvt_o_address), 2054 (PL_get_atom_nchars), 2703-2730 (PL_get_head/tail),
# 3810 (PL_unify_pointer), 4700 (PL_module_name), 4873 (PL_foreign_context_predicate).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-fli.jl, src/pl-error.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"An engine with the values of `vs` put into term references; `(ld, t)` — the value `i` is term reference `t + i - 1`."
function _q5_engine(vs::Vector{_R})
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, length(vs))
    pvm = LK.PutVarMap()
    for (i, v) in enumerate(vs)
        LK.putSlotValue!(ld, t + i, v, pvm)
    end
    return ld, t
end

# the values, in term-reference order
const _Q5_VALS = _R[
    _rg(Int64(42)),            # 0
    _rg(Int64(1) << 40),       # 1: past `int`, inside `long`
    _rs("a"),                  # 2
    _rs("true"),               # 3
    _rg(2.5),                  # 4
    _rf("f", _rs("x")),        # 5
    _rv(7),                    # 6: an unbound variable
    _rg(Int64(-1)),            # 7
    _rg(Int64(1) << 33),       # 8: past `unsigned int`
    _rs("on"),                 # 9
    _rg(Int64(7)),             # 10
    _rg(1.0e300),              # 11: past `float`
    _rf("f", _rs("x"))         # 12: equal to value 5, a compound of its own
]

"The pending exception's formal term (the first argument of `error/2`), cleared; `nothing` when none is pending."
function _q5_formal(ld)
    ld.exception_term == 0 && return nothing
    ball = lk_answer(ld, ld.exception_term)
    LK.PL_clear_exception(ld)
    return child(ball, 2)
end

"Whether `f` is `name(args...)` — the functor name and the children after the head, by name or value."
function _q5_is(f, name::Symbol, args...)
    f === nothing && return false
    lk_name(child(f, 1)) == name || return false
    for (i, a) in enumerate(args)
        c = child(f, i + 1)
        if a isa Symbol
            lk_name(c) == a || return false
        else
            lk_value(c) == a || return false
        end
    end
    return true
end

@testset "PL_cvt_i_*: the value a reference holds, or the reader's error" begin
    ld, t = _q5_engine(_Q5_VALS)

    # PL_cvt_i_bool = PL_get_bool_ex: true/on/false/off/1/0, else type_error(bool, T)
    @test LK.PL_cvt_i_bool(ld, t + 3) === true
    @test LK.PL_cvt_i_bool(ld, t + 9) === true
    @test ld.exception_term == 0
    @test LK.PL_cvt_i_bool(ld, t) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :bool, 42)

    # PL_cvt_i_int and PL_cvt_i_int32 = PL_get_integer_ex: the C int; out of range is a representation error
    for cvt in (LK.PL_cvt_i_int, LK.PL_cvt_i_int32)
        @test cvt(ld, t) == 42
        @test cvt(ld, t + 7) == -1
        @test cvt(ld, t + 1) === nothing
        @test _q5_is(_q5_formal(ld), :representation_error, :int)
        @test cvt(ld, t + 2) === nothing
        @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)
        @test cvt(ld, t + 4) === nothing
        @test _q5_is(_q5_formal(ld), :type_error, :integer, 2.5)
    end

    # PL_cvt_i_long = PL_get_long_ex: 64 bits here
    @test LK.PL_cvt_i_long(ld, t + 1) == Int64(1) << 40
    @test LK.PL_cvt_i_long(ld, t + 7) == -1
    @test LK.PL_cvt_i_long(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)

    # PL_cvt_i_uint32 = PL_cvt_i_uint: 0..UINT_MAX; a negative or too large integer is a representation error
    @test LK.PL_cvt_i_uint32(ld, t) == 42
    @test LK.PL_cvt_i_uint32(ld, t + 7) === nothing
    @test _q5_is(_q5_formal(ld), :representation_error, :uint)
    @test LK.PL_cvt_i_uint32(ld, t + 8) === nothing
    @test _q5_is(_q5_formal(ld), :representation_error, :uint)
    @test LK.PL_cvt_i_uint32(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)

    # PL_cvt_i_size_t = PL_get_size_ex: an unsigned 64-bit; negative is a domain error, an unbound reference
    # an instantiation error (PL_error's rule for an unbound culprit)
    @test LK.PL_cvt_i_size_t(ld, t) === UInt64(42)
    @test LK.PL_cvt_i_size_t(ld, t + 1) === UInt64(1) << 40
    @test LK.PL_cvt_i_size_t(ld, t + 7) === nothing
    @test _q5_is(_q5_formal(ld), :domain_error, :not_less_than_zero, -1)
    @test LK.PL_cvt_i_size_t(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)
    @test LK.PL_cvt_i_size_t(ld, t + 6) === nothing
    f = _q5_formal(ld)
    @test f !== nothing && lk_name(f) == :instantiation_error

    # PL_cvt_i_float = PL_get_float_ex: a float, an integer promoted; anything else type_error(float, T)
    @test LK.PL_cvt_i_float(ld, t + 4) === 2.5
    @test LK.PL_cvt_i_float(ld, t + 10) === 7.0
    @test LK.PL_cvt_i_float(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :float, :a)

    # PL_cvt_i_single: the double read, narrowed as C's `(float)f` does (past FLT_MAX: infinite)
    @test LK.PL_cvt_i_single(ld, t + 4) === Float32(2.5)
    @test LK.PL_cvt_i_single(ld, t + 10) === Float32(7)
    @test LK.PL_cvt_i_single(ld, t + 11) === Inf32
    @test LK.PL_cvt_i_single(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :float, :a)

    # PL_cvt_i_atom = PL_get_atom_ex
    a = LK.PL_cvt_i_atom(ld, t + 2)
    @test a !== nothing && lk_name(a) == :a
    @test LK.PL_cvt_i_atom(ld, t) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :atom, 42)

    # PL_cvt_i_address = PL_get_pointer_ex: any int64 is a pointer here (as the pin's 64-bit code); else type_error(address, T)
    @test LK.PL_cvt_i_address(ld, t) == 42
    @test LK.PL_cvt_i_address(ld, t + 1) == Int64(1) << 40
    @test LK.PL_cvt_i_address(ld, t + 7) == -1
    @test LK.PL_cvt_i_address(ld, t + 2) === nothing
    @test _q5_is(_q5_formal(ld), :type_error, :address, :a)
    @test ld.exception_term == 0
end

@testset "PL_cvt_o_*: unify the reference with a C value" begin
    ld, t = _q5_engine(_Q5_VALS)

    # PL_cvt_o_int64 = unify_int64_ex(p, c, true): a variable gets it, an equal integer succeeds, a different
    # integer fails without an error, a non-integer raises type_error(integer, T)
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_int64(ld, 5, v)
    @test LK.PL_get_integer(ld, v) == 5
    @test LK.PL_cvt_o_int64(ld, 5, v)
    @test !LK.PL_cvt_o_int64(ld, 6, v) && ld.exception_term == 0
    @test LK.PL_cvt_o_int64(ld, Int64(1) << 40, t + 1)
    @test !LK.PL_cvt_o_int64(ld, 5, t + 2)
    @test _q5_is(_q5_formal(ld), :type_error, :integer, :a)

    # PL_cvt_o_float = PL_unify_float
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_float(ld, 2.5, v)
    @test LK.PL_get_float(ld, v) === 2.5
    @test LK.PL_cvt_o_float(ld, 2.5, v)
    @test !LK.PL_cvt_o_float(ld, 3.5, v)
    @test !LK.PL_cvt_o_float(ld, 2.5, t + 2) && ld.exception_term == 0

    # PL_cvt_o_single: the C float widened to a double, so 0.1f0 is not 0.1
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_single(ld, Float32(1.5), v)
    @test LK.PL_get_float(ld, v) === 1.5
    w = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_single(ld, 0.1f0, w)
    @test LK.PL_get_float(ld, w) === Float64(0.1f0)
    @test LK.PL_get_float(ld, w) != 0.1

    # PL_cvt_o_atom = PL_unify_atom
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_atom(ld, _rs("q"), v)
    a = LK.PL_get_atom(ld, v)
    @test a !== nothing && lk_name(a) == :q
    @test LK.PL_cvt_o_atom(ld, _rs("q"), v)
    @test !LK.PL_cvt_o_atom(ld, _rs("r"), v)
    @test LK.PL_cvt_o_atom(ld, _rs("a"), t + 2)
    @test !LK.PL_cvt_o_atom(ld, _rs("b"), t + 2)
end

@testset "PL_same_compound: the very same compound, not an equal one" begin
    ld, t = _q5_engine(_Q5_VALS)
    copy = LK.PL_copy_term_ref(ld, t + 5)
    @test LK.PL_same_compound(ld, t + 5, t + 5)
    @test LK.PL_same_compound(ld, t + 5, copy)            # a second reference to the one compound
    @test LK.PL_same_compound(ld, copy, t + 5)
    # value 12 prints as f(x) too: a compound of its own, equal and not the same (`w1 == w2` is the word)
    @test !LK.PL_same_compound(ld, t + 5, t + 12)
    @test !LK.PL_same_compound(ld, t + 12, t + 5)
    # `isTerm(w1)`: an atom, an integer, a float and an unbound variable are never "the same compound"
    for i in (0, 2, 4, 6)
        @test !LK.PL_same_compound(ld, t + i, t + i)
    end
    @test !LK.PL_same_compound(ld, t + 5, t + 2)
    @test !LK.PL_same_compound(ld, t + 2, t + 5)
end

@testset "PL_get_head / PL_get_tail: the two cells of a list cell, and nothing from a non-list" begin
    ld, t = _q5_engine(_R[_rlist(_rg(1), _rs("b")), _rs("a"), _rg(42), _rf("f", _rs("x"))])
    h = LK.PL_new_term_ref(ld)
    tl = LK.PL_new_term_ref(ld)
    @test LK.PL_get_head(ld, t, h)
    @test LK.PL_get_integer(ld, h) == 1
    @test LK.PL_get_tail(ld, t, tl)
    @test LK.PL_is_list(ld, tl) && !LK.PL_get_nil(ld, tl)
    # the tail is itself a list cell: its head is b, its tail []
    @test LK.PL_get_head(ld, tl, h)
    a = LK.PL_get_atom(ld, h)
    @test a !== nothing && lk_name(a) == :b
    @test LK.PL_get_tail(ld, tl, tl)                      # the reference is read first, then written
    @test LK.PL_get_nil(ld, tl)
    # [] and the other non-list terms (an atom, an integer, a compound of another functor) hold no head or tail
    @test !LK.PL_get_head(ld, tl, h) && !LK.PL_get_tail(ld, tl, h)
    for i in (1, 2, 3)
        @test !LK.PL_get_head(ld, t + i, h)
        @test !LK.PL_get_tail(ld, t + i, tl)
    end
    @test ld.exception_term == 0
end

@testset "PL_get_atom_nchars / PL_new_atom_nchars / PL_atom_index / PL_atom_from_index" begin
    ld, t = _q5_engine(_R[_rs("a"), _rs("hello"), _rg(42), _rf("f", _rs("x")), _rv(1), _rs("\u00e9")])
    # a text atom: its length and its ISO Latin-1 bytes (pl-fli.c:2054: `*s = a->name; *len = a->length`)
    r = LK.PL_get_atom_nchars(ld, t)
    @test r !== nothing && r[1] == 1 && r[2][1:1] == UInt8['a']
    r = LK.PL_get_atom_nchars(ld, t + 1)
    @test r !== nothing && r[1] == 5 && r[2][1:5] == Vector{UInt8}("hello")
    # canonical text of "é" is the one ISO Latin-1 byte 0xe9 (UNVERIFIED on the kernel)
    r = LK.PL_get_atom_nchars(ld, t + 5)
    @test r !== nothing && r[1] == 1 && r[2][1:1] == UInt8[0xe9]
    # not an atom: nothing, no error
    for i in (2, 3, 4)
        @test LK.PL_get_atom_nchars(ld, t + i) === nothing
    end
    @test ld.exception_term == 0

    # PL_new_atom_nchars: the first `len` bytes, or all of `s` for (size_t)-1
    abc = LK.PL_new_atom_nchars(ld, 3, Vector{UInt8}("abcdef"))
    @test lk_name(abc) == :abc
    all6 = LK.PL_new_atom_nchars(ld, -1, Vector{UInt8}("abcdef"))
    @test lk_name(all6) == :abcdef
    @test LK.PL_atom_index(ld, abc) == LK.PL_atom_index(ld, LK.PL_new_atom_nchars(ld, 3, Vector{UInt8}("abcxyz")))
    @test LK.PL_atom_index(ld, abc) != LK.PL_atom_index(ld, all6)
    # the atom is the very atom of the same text made another way (one atom per text)
    @test LK.PL_atom_index(ld, LK.PL_new_atom_nchars(ld, 1, UInt8[UInt8('a')])) == LK.PL_atom_index(ld, _rs("a"))
    e = LK.PL_new_atom_nchars(ld, 1, UInt8[0xe9])
    @test lk_name(e) == Symbol("\u00e9")
    @test LK.PL_atom_index(ld, e) == LK.PL_atom_index(ld, _rs("\u00e9"))
    # a new atom unifies as any atom, and reads back through PL_get_atom_nchars
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_atom(ld, v, abc)
    r = LK.PL_get_atom_nchars(ld, v)
    @test r !== nothing && r[1] == 3 && r[2][1:3] == Vector{UInt8}("abc")
    # the empty text
    z = LK.PL_new_atom_nchars(ld, 0, UInt8[])
    @test lk_name(z) == Symbol("")

    # PL_atom_from_index inverts PL_atom_index
    i = LK.PL_atom_index(ld, abc)
    @test i >= 1
    back = LK.PL_atom_from_index(ld, i)
    @test back !== nothing && lk_name(back) == :abc
    @test LK.PL_atom_index(ld, back) == i
    first_atom = LK.PL_atom_from_index(ld, 1)          # a built-in atom has its symbol from the start
    @test first_atom !== nothing
    @test LK.PL_atom_index(ld, first_atom) == 1
end

@testset "PL_unify_pointer / PL_cvt_o_address: a pointer is an int64" begin
    ld, t = _q5_engine(_Q5_VALS)
    v = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_pointer(ld, v, Int64(1) << 40)
    @test LK.PL_cvt_i_address(ld, v) == Int64(1) << 40
    @test LK.PL_unify_pointer(ld, v, Int64(1) << 40)           # equal: succeeds
    @test !LK.PL_unify_pointer(ld, v, 7) && ld.exception_term == 0   # different: fails, no error
    @test LK.PL_unify_pointer(ld, t, 42)                       # value 0 is the integer 42
    @test !LK.PL_unify_pointer(ld, t + 2, 42) && ld.exception_term == 0   # unify_int64_ex(t, i, false): an atom fails, no error
    @test !LK.PL_unify_pointer(ld, t + 4, 42) && ld.exception_term == 0   # a float too
    # a negative pointer is an integer like any other (pl-fli.c:3810: `(int64_t)i`, no sign test)
    w = LK.PL_new_term_ref(ld)
    @test LK.PL_unify_pointer(ld, w, -5)
    @test LK.PL_cvt_i_address(ld, w) == -5

    # PL_cvt_o_address(address, p) = PL_unify_pointer(p, address)
    x = LK.PL_new_term_ref(ld)
    @test LK.PL_cvt_o_address(ld, 12345, x)
    @test LK.PL_cvt_i_address(ld, x) == 12345
    @test LK.PL_cvt_o_address(ld, 12345, x)
    @test !LK.PL_cvt_o_address(ld, 1, x) && ld.exception_term == 0
    @test !LK.PL_cvt_o_address(ld, 12345, t + 2) && ld.exception_term == 0
end

@testset "_PL_cons_small_int / PL_utf8_strlen / PL_cvt_set_encoding" begin
    # _PL_cons_small_int: the tagged word of a small integer, 0 past the tag's range
    for v in (Int64(0), Int64(5), Int64(-7), LK.PLMAXTAGGEDINT, LK.PLMINTAGGEDINT)
        w = LK._PL_cons_small_int(v)
        @test w == LK.consInt(v) && w != 0 && LK.valInt(w) == v
    end
    @test LK._PL_cons_small_int(LK.PLMAXTAGGEDINT + 1) == 0
    @test LK._PL_cons_small_int(LK.PLMINTAGGEDINT - 1) == 0
    @test LK._PL_cons_small_int(typemax(Int64)) == 0
    @test LK._PL_cons_small_int(typemin(Int64)) == 0

    # PL_utf8_strlen: the characters in the first `len` bytes: a (1 byte), é (2), € (3), U+1F600 (4)
    b = Vector{UInt8}(codeunits("a\u00e9\u20ac\U0001f600"))
    @test length(b) == 10
    @test LK.PL_utf8_strlen(b, 10) == 4
    @test LK.PL_utf8_strlen(b, 3) == 2
    @test LK.PL_utf8_strlen(b, 1) == 1
    @test LK.PL_utf8_strlen(b, 0) == 0
    @test LK.PL_utf8_strlen(UInt8[], 0) == 0

    # PL_cvt_set_encoding: REP_ISO_LATIN_1, REP_UTF8 and REP_MB are accepted and kept, any other value refused
    @test LK.PL_cvt_encoding() == LK.REP_UTF8                  # `static int sp_encoding = REP_UTF8`
    try
        @test LK.PL_cvt_set_encoding(LK.REP_MB)
        @test LK.PL_cvt_encoding() == LK.REP_MB
        @test LK.PL_cvt_set_encoding(LK.REP_ISO_LATIN_1)
        @test LK.PL_cvt_encoding() == LK.REP_ISO_LATIN_1 == 0
        @test !LK.PL_cvt_set_encoding(LK.REP_UTF8 | LK.REP_MB)
        @test !LK.PL_cvt_set_encoding(0x1234)
        @test !LK.PL_cvt_set_encoding(-1)
        @test LK.PL_cvt_encoding() == LK.REP_ISO_LATIN_1          # a refused value changes nothing
    finally
        @test LK.PL_cvt_set_encoding(LK.REP_UTF8)
    end
    @test LK.PL_cvt_encoding() == LK.REP_UTF8
end

@testset "PL_module_name / PL_foreign_context_predicate" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    gd = LK._query_gd(ld)
    # PL_module_name(m) = m->name
    m = LK.lookupModule(gd, _rs("q5b_mod"))
    @test lk_name(LK.PL_module_name(m)) == :q5b_mod
    @test LK.PL_module_name(m) === m.atom

    # PL_foreign_context_predicate(h) = isCurrentProcedure(def->functor->functor, def->module)
    proc = LK.lookupProcedure(_rs("q5b_pred"), 2, m)
    h = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), proc.definition)
    @test LK.PL_foreign_context_predicate(ld, h) === proc
    # the control word does not matter
    h.control = LK.FRG_REDO
    @test LK.PL_foreign_context_predicate(ld, h) === proc
    # a call that set no predicate (upstream reads a null `h->predicate`): nothing
    @test LK.PL_foreign_context_predicate(ld, LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)) === nothing
end
