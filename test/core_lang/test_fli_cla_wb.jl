# ORIGINAL: white-box rows of the class-A functions of pl-fli.c (CLAFLI: the `PL_cvt_*` wrappers, `PL_get_head`/`PL_get_tail`,
# `PL_get_atom_nchars`, `PL_same_compound`, `PL_module_name`, `PL_call`, `PL_foreign_context_predicate`, `PL_utf8_strlen`,
# `_PL_cons_small_int`, `PL_atom_index`/`PL_atom_from_index`, `PL_new_atom_nchars`, `PL_new_blob` and the xpce references)
# on an unbooted database — no swipl-devel counterpart.
# test/core_lang/test_fli_cla_wb.jl — swipl cannot be asked for a C call of its foreign interface, so the expected values are
# written from pl-fli.c / pl-error.c (a comment per row names the C line's logic). A `PL_cvt_i_*` row's error is the formal of the
# `PL_get_*_ex` it wraps (pl-error.c): `type_error(integer, X)`, `representation_error(int)`, `domain_error(not_less_than_zero, X)`.
# The two rows `PL_warningX` and `PL_print_message` are NOT here: they print through the boot's print_message/2, so they wait for
# a booted file (their bodies are `warning` and `printMessage`, which the booted files already run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CF = lk_term_type(Union{Int64, Float64, String})
_cfa(x::String) = lk_sym(_CF, Symbol(x))

"A fresh engine without a boot and its database; `goal` (a goal term to call) is made BEFORE the foreign frame opens."
function _cf_engine(goal::Union{Nothing, Function}=nothing)
    gd = LK.setupProlog(_CF)
    ld = LK.PL_local_data{_CF}(gd)
    g = goal === nothing ? 0 : goal(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld, g
end

"A new term reference holding the atom `x`."
function _cf_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, _cfa(x))
    return t
end

"A new term reference holding the integer `i`."
function _cf_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new term reference holding the float `f`."
function _cf_float(ld, f::Float64)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_float(ld, t, f)
    return t
end

"A new unbound term reference."
function _cf_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    return t
end

"The functor word of `name/arity`."
_cf_fd(ld, name::String, arity::Int) =
    LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _cfa(name)), arity)

"""
The pending exception's formal as `(name, first argument text, second argument)`, and clear the exception; the second
argument is `nothing` unless the formal has two arguments (a type_error's culprit, a domain_error's).
"""
function _cf_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 3)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    name = String(lk_name(na[1]))
    a1 = ""
    a2 = nothing
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a = LK.PL_get_atom(ld, f + 1)
        a === nothing || (a1 = String(lk_name(a)))
    end
    if na[2] == 2 && LK._PL_get_arg(ld, 2, f, f + 2)
        a2 = lk_answer(ld, f + 2)
    end
    LK.PL_clear_exception(ld)
    return name, a1, a2
end

@testset "PL_cvt_i_* and PL_cvt_o_* (pl-fli.c:1233-1409)" begin
    _, ld, _ = _cf_engine()

    # PL_cvt_i_bool = PL_get_bool_ex: true/on, false/off, 1, 0; else type_error(bool, X)
    @test LK.PL_cvt_i_bool(ld, _cf_atom(ld, "true")) === true
    @test LK.PL_cvt_i_bool(ld, _cf_atom(ld, "off")) === false
    @test LK.PL_cvt_i_bool(ld, _cf_int(ld, 1)) === true
    @test LK.PL_cvt_i_bool(ld, _cf_int(ld, 0)) === false
    @test LK.PL_cvt_i_bool(ld, _cf_atom(ld, "foo")) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "bool")

    # PL_cvt_i_int / PL_cvt_i_int32 = PL_get_integer_ex: a C int; a bigger integer is representation_error(int)
    for f in (LK.PL_cvt_i_int, LK.PL_cvt_i_int32)
        @test f(ld, _cf_int(ld, 7)) == 7
        @test f(ld, _cf_int(ld, -7)) == -7
        @test f(ld, _cf_int(ld, Int(typemax(Int32)))) == typemax(Int32)
        @test f(ld, _cf_int(ld, Int(typemax(Int32)) + 1)) === nothing
        @test _cf_formal(ld)[1:2] == ("representation_error", "int")
        @test f(ld, _cf_atom(ld, "a")) === nothing
        name, a1, culprit = _cf_formal(ld)
        @test (name, a1) == ("type_error", "integer")
        @test lk_eq(culprit, _cfa("a"))
    end

    # PL_cvt_i_uint32 = PL_cvt_i_uint (pl-fli.c:1252): 0..UINT_MAX; -1 and 2^32 are representation_error(uint)
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, 0)) == 0
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, Int(typemax(UInt32)))) == typemax(UInt32)
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, -1)) === nothing
    @test _cf_formal(ld)[1:2] == ("representation_error", "uint")
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, 1 << 32)) === nothing
    @test _cf_formal(ld)[1:2] == ("representation_error", "uint")
    @test LK.PL_cvt_i_uint32(ld, _cf_atom(ld, "a")) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "integer")

    # PL_cvt_i_long = PL_get_long_ex: 64 bits
    @test LK.PL_cvt_i_long(ld, _cf_int(ld, 1 << 40)) == 1 << 40
    @test LK.PL_cvt_i_long(ld, _cf_int(ld, typemin(Int))) == typemin(Int)
    @test LK.PL_cvt_i_long(ld, _cf_atom(ld, "a")) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "integer")

    # PL_cvt_i_size_t = PL_get_size_ex on a C size_t: a UInt64; a negative integer is domain_error(not_less_than_zero, X)
    @test LK.PL_cvt_i_size_t(ld, _cf_int(ld, 7)) === UInt64(7)
    @test LK.PL_cvt_i_size_t(ld, _cf_int(ld, 1 << 40)) === UInt64(1 << 40)
    @test LK.PL_cvt_i_size_t(ld, _cf_int(ld, -1)) === nothing
    name, a1, culprit = _cf_formal(ld)
    @test (name, a1) == ("domain_error", "not_less_than_zero")
    @test lk_eq(culprit, lk_gnd(_CF, Int64(-1)))
    @test LK.PL_cvt_i_size_t(ld, _cf_atom(ld, "a")) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "integer")

    # PL_cvt_i_float = PL_get_float_ex: a float; anything else type_error(float, X)
    @test LK.PL_cvt_i_float(ld, _cf_float(ld, 2.5)) === 2.5
    @test LK.PL_cvt_i_float(ld, _cf_atom(ld, "a")) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "float")

    # PL_cvt_i_single: `*c = (float)f` — the float rounded to single; 0.1 is not exact in single precision
    @test LK.PL_cvt_i_single(ld, _cf_float(ld, 2.5)) === 2.5f0
    @test LK.PL_cvt_i_single(ld, _cf_float(ld, 0.1)) === 0.1f0
    @test LK.PL_cvt_i_single(ld, _cf_atom(ld, "a")) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "float")

    # PL_cvt_i_atom = PL_get_atom_ex: an atom; else type_error(atom, X)
    @test lk_eq(LK.PL_cvt_i_atom(ld, _cf_atom(ld, "abc")), _cfa("abc"))
    @test LK.PL_cvt_i_atom(ld, _cf_int(ld, 1)) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "atom")

    # PL_cvt_i_address = PL_get_pointer_ex: an int64 is the address (also a negative one, pl-fli.c:2461-2477); else type_error(address, X)
    @test LK.PL_cvt_i_address(ld, _cf_int(ld, 12345)) == 12345
    @test LK.PL_cvt_i_address(ld, _cf_int(ld, -1)) == -1
    @test LK.PL_cvt_i_address(ld, _cf_atom(ld, "a")) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "address")

    # PL_cvt_o_int64(c, p) = unify_int64_ex(p, c, true): the C order is the value first, then the term
    p = _cf_var(ld)
    @test LK.PL_cvt_o_int64(ld, 5, p)
    @test LK.PL_get_integer(ld, p) == 5
    @test LK.PL_cvt_o_int64(ld, 5, p)                       # equal: true
    @test !LK.PL_cvt_o_int64(ld, 6, p)                      # another integer: false
    p = _cf_var(ld)
    @test LK.PL_cvt_o_int64(ld, 1 << 40, p)
    @test LK.PL_get_int64(ld, p) == 1 << 40

    # PL_cvt_o_float(c, p) = PL_unify_float(p, c)
    p = _cf_var(ld)
    @test LK.PL_cvt_o_float(ld, 2.5, p)
    @test LK.PL_get_float(ld, p) === 2.5
    @test !LK.PL_cvt_o_float(ld, 3.5, p)

    # PL_cvt_o_single(c, p) = PL_unify_float(p, c): the single widens exactly
    p = _cf_var(ld)
    @test LK.PL_cvt_o_single(ld, 0.1f0, p)
    @test LK.PL_get_float(ld, p) === Float64(0.1f0)
    @test !LK.PL_cvt_o_single(ld, 0.2f0, p)

    # PL_cvt_o_atom(c, p) = PL_unify_atom(p, c)
    p = _cf_var(ld)
    @test LK.PL_cvt_o_atom(ld, _cfa("abc"), p)
    @test lk_eq(LK.PL_get_atom(ld, p), _cfa("abc"))
    @test !LK.PL_cvt_o_atom(ld, _cfa("abd"), p)
end

@testset "PL_get_head / PL_get_tail (pl-fli.c:2703-2733)" begin
    _, ld, _ = _cf_engine()
    l = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_nil(ld, l)
    for x in ("c", "b", "a")                                # [a,b,c]
        @test LK.PL_cons_list(ld, l, _cf_atom(ld, x), l)
    end
    h = LK.PL_new_term_refs(ld, 2)
    t = h + 1
    @test LK.PL_get_head(ld, l, h)
    @test lk_eq(LK.PL_get_atom(ld, h), _cfa("a"))
    @test LK.PL_get_tail(ld, l, t)                          # [b,c]
    @test LK.PL_get_head(ld, t, h)
    @test lk_eq(LK.PL_get_atom(ld, h), _cfa("b"))
    @test LK.PL_get_tail(ld, t, t)                          # the output reference may be the input: [c]
    @test LK.PL_get_head(ld, t, h)
    @test lk_eq(LK.PL_get_atom(ld, h), _cfa("c"))
    @test LK.PL_get_tail(ld, t, t)
    @test LK.PL_get_nil(ld, t)                              # []
    # isList(w) fails for [], an atom, an integer, a variable, another compound
    @test !LK.PL_get_head(ld, t, h)
    @test !LK.PL_get_tail(ld, t, h)
    @test !LK.PL_get_head(ld, _cf_atom(ld, "a"), h)
    @test !LK.PL_get_tail(ld, _cf_int(ld, 1), h)
    @test !LK.PL_get_head(ld, _cf_var(ld), h)
    f = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, f, _cf_fd(ld, "f", 1), _cf_atom(ld, "a"))
    @test !LK.PL_get_head(ld, f, h)
    @test !LK.PL_get_tail(ld, f, h)
end

@testset "PL_get_atom_nchars (pl-fli.c:2054)" begin
    _, ld, _ = _cf_engine()
    # a text atom: its length and bytes
    r = LK.PL_get_atom_nchars(ld, _cf_atom(ld, "abc"))
    @test r !== nothing
    @test r[1] == 3
    @test r[2][1:3] == UInt8['a', 'b', 'c']
    # an ISO Latin-1 text atom: one byte per character (é is 0xE9)
    r = LK.PL_get_atom_nchars(ld, _cf_atom(ld, "aé"))
    @test r !== nothing && r[1] == 2
    @test r[2][1:2] == UInt8[0x61, 0xE9]
    # a wide text atom is PL_BLOB_TEXT too: a->length is in BYTES (4 per pl_wchar_t)
    r = LK.PL_get_atom_nchars(ld, _cf_atom(ld, "€"))
    @test r !== nothing && r[1] == 4
    # not PL_BLOB_TEXT: `[]` is a reserved symbol; an integer, a variable and a compound are no atom
    @test LK.PL_get_atom_nchars(
        ld,
        let t = LK.PL_new_term_refs(ld, 1)
            LK.PL_put_nil(ld, t)
            t
        end
    ) === nothing
    @test LK.PL_get_atom_nchars(ld, _cf_int(ld, 1)) === nothing
    @test LK.PL_get_atom_nchars(ld, _cf_var(ld)) === nothing
    f = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, f, _cf_fd(ld, "f", 1), _cf_atom(ld, "a"))
    @test LK.PL_get_atom_nchars(ld, f) === nothing
end

@testset "PL_same_compound (pl-fli.c:1436)" begin
    _, ld, _ = _cf_engine()
    fd = _cf_fd(ld, "f", 1)
    t1 = LK.PL_new_term_refs(ld, 3)
    t2, t3 = t1 + 1, t1 + 2
    @test LK.PL_cons_functor(ld, t1, fd, _cf_atom(ld, "a"))
    @test LK.PL_put_term(ld, t2, t1)                        # the same compound word
    @test LK.PL_cons_functor(ld, t3, fd, _cf_atom(ld, "a")) # an equal compound at another address
    @test LK.PL_same_compound(ld, t1, t1)
    @test LK.PL_same_compound(ld, t1, t2)
    @test !LK.PL_same_compound(ld, t1, t3)                  # isTerm(w1) && w1 == w2: equal is not same
    @test LK.PL_compare(ld, t1, t3) == 0
    # isTerm(w1): an atom, an integer, an unbound variable is no compound, however equal to itself
    a = _cf_atom(ld, "a")
    @test !LK.PL_same_compound(ld, a, a)
    i = _cf_int(ld, 1)
    @test !LK.PL_same_compound(ld, i, i)
    v = _cf_var(ld)
    @test !LK.PL_same_compound(ld, v, v)
    @test !LK.PL_same_compound(ld, t1, a)
end

@testset "PL_module_name (pl-fli.c:4700)" begin
    gd, _, _ = _cf_engine()
    @test lk_name(LK.PL_module_name(LK.MODULE_user(gd))) == :user
    @test lk_name(LK.PL_module_name(LK.MODULE_system(gd))) == :system
end

@testset "PL_call (pl-fli.c:4825)" begin
    # the goal is made BEFORE the foreign frame opens (callProlog's lTop assertion); `atom/1` is a built-in of the unbooted system
    function goal(f::String, arg)
        return ld -> begin
            g = LK.PL_new_term_refs(ld, 1)
            a = LK.PL_new_term_refs(ld, 1)
            if arg isa String
                LK.PL_put_atom(ld, a, _cfa(arg))
            else
                LK.PL_put_integer(ld, a, arg)
            end
            @test LK.PL_cons_functor(ld, g, _cf_fd(ld, f, 1), a)
            g
        end
    end
    gd, ld, g = _cf_engine(goal("atom", "a"))
    @test LK.PL_call(gd, ld, g, 0)                          # module 0 is NULL: the context module
    gd, ld, g = _cf_engine(goal("atom", 1))
    @test !LK.PL_call(gd, ld, g, 0)
    @test ld.exception_term == 0                            # a failure leaves no exception
    gd, ld, g = _cf_engine(goal("integer", 1))
    @test LK.PL_call(gd, ld, g, LK.MODULE_system(gd).index)
end

@testset "PL_foreign_context_predicate (pl-fli.c:4873)" begin
    gd, _, _ = _cf_engine()
    # `\$memberchk/3` is a built-in of the unbooted system module: its control record names its definition
    name = _cfa("\$memberchk")
    proc = LK.isCurrentProcedure(LK.sym_key(name), 3, LK.MODULE_system(gd))
    @test proc !== nothing
    ctx = LK.foreign_context{_CF}(LK.FRG_FIRST_CALL, UInt(0), proc.definition)
    @test LK.PL_foreign_context_predicate(gd, ctx) === proc
end

@testset "PL_utf8_strlen (pl-fli.c:1017)" begin
    s = collect(codeunits("aé€😀"))                         # 1 + 2 + 3 + 4 bytes, four characters
    @test length(s) == 10
    @test LK.PL_utf8_strlen(s, 10) == 4
    @test LK.PL_utf8_strlen(s, 3) == 2                      # "aé"
    @test LK.PL_utf8_strlen(s, 6) == 3                      # "aé€"
    @test LK.PL_utf8_strlen(s, 0) == 0
end

@testset "_PL_cons_small_int (pl-fli.c:791)" begin
    for v in
        (Int64(0), Int64(5), Int64(-5), Int64(LK.PLMAXTAGGEDINT), Int64(LK.PLMINTAGGEDINT))
        w = LK._PL_cons_small_int(v)
        @test w != 0 || v == 0                              # a tagged word is never 0 (the tag is set)
        @test LK.valInt(w) == v
        @test LK.isTaggedIntW(w)
    end
    # outside the tagged range: 0
    @test LK._PL_cons_small_int(Int64(LK.PLMAXTAGGEDINT) + 1) == 0
    @test LK._PL_cons_small_int(Int64(LK.PLMINTAGGEDINT) - 1) == 0
    @test LK._PL_cons_small_int(typemax(Int64)) == 0
    @test LK._PL_cons_small_int(typemin(Int64)) == 0
end

@testset "PL_atom_index / PL_atom_from_index (pl-fli.c:739-746)" begin
    _, ld, _ = _cf_engine()
    a, b = _cfa("cla_atom_one"), _cfa("cla_atom_two")
    ia, ib = LK.PL_atom_index(ld, a), LK.PL_atom_index(ld, b)
    @test ia > 0 && ib > 0 && ia != ib
    @test LK.PL_atom_index(ld, a) == ia                     # one atom, one index
    @test lk_name(LK.PL_atom_from_index(ld, ia)) == :cla_atom_one
    @test lk_name(LK.PL_atom_from_index(ld, ib)) == :cla_atom_two
end

@testset "PL_new_atom_nchars (pl-fli.c:692)" begin
    _, ld, _ = _cf_engine()
    s = collect(codeunits("abcdef"))
    @test lk_name(LK.PL_new_atom_nchars(ld, 3, s)) == :abc  # the first len bytes
    @test lk_name(LK.PL_new_atom_nchars(ld, -1, s)) == :abcdef   # (size_t)-1: the whole text
    @test lk_name(LK.PL_new_atom_nchars(ld, 0, s)) == Symbol("")
    # ISO Latin-1: the byte 0xE9 is the character é
    @test lk_name(LK.PL_new_atom_nchars(ld, 2, UInt8[0x61, 0xE9])) == Symbol("aé")
    # one atom per text: the same index as the atom the symbol makes
    a = LK.PL_new_atom_nchars(ld, 3, s)
    @test LK.PL_atom_index(ld, a) == LK.PL_atom_index(ld, _cfa("abc"))
    # DIVERGES (declared): a NUL byte is refused (a Symbol cannot hold the character 0); swipl makes the atom
    @test_throws LK.NotPortedError LK.PL_new_atom_nchars(ld, 3, UInt8[0x61, 0x00, 0x62])
end

@testset "PL_new_blob (pl-fli.c:726)" begin
    _, ld, _ = _cf_engine()
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "cla_blob")
    b1 = LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, ty)
    @test LK.is_blob(b1)
    @test string(LK.blob_type(b1)) == "cla_blob"
    @test LK.blob_handle(b1) == LK.blob_handle(LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, ty))   # PL_BLOB_UNIQUE: one blob per data
    @test LK.blob_handle(b1) != LK.blob_handle(LK.PL_new_blob(ld, UInt8[1, 2, 4], 3, ty))
    @test LK.PL_new_blob(ld, UInt8[1, 2, 3, 9], 3, ty) !== nothing    # only `len` bytes are the data
    @test LK.blob_handle(b1) == LK.blob_handle(LK.PL_new_blob(ld, UInt8[1, 2, 3, 9], 3, ty))
    # the blob is an atom of the table
    @test LK.PL_atom_index(ld, b1) == LK.indexAtom(LK.blob_handle(b1))
    # text_atom is PL_new_atom_nchars's type; another PL_BLOB_TEXT type is refused (DIVERGES: a text atom is its Symbol)
    @test lk_name(LK.PL_new_blob(ld, collect(codeunits("abc")), 3, LK.text_atom)) == :abc
    tty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_TEXT, "cla_text")
    @test_throws LK.NotPortedError LK.PL_new_blob(ld, UInt8[0x61], 1, tty)
end

@testset "xpce references (pl-fli.c:2778, 3371, 3390)" begin
    _, ld, _ = _cf_engine()
    # _PL_put_xpce_reference_i builds @(5); _PL_get_xpce_reference reads it as (PL_INTEGER, 5)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK._PL_put_xpce_reference_i(ld, t, 5)
    @test LK.PL_get_name_arity(ld, t) |>
        x -> x !== nothing && lk_name(x[1]) == Symbol("@") && x[2] == 1
    r = LK._PL_get_xpce_reference(ld, t)
    @test r == (LK.PL_INTEGER, 5)
    # the integer 0 is a tagged integer too
    @test LK._PL_put_xpce_reference_i(ld, t, 0)
    @test LK._PL_get_xpce_reference(ld, t) == (LK.PL_INTEGER, 0)
    # _PL_put_xpce_reference_a builds @(name); read as (PL_ATOM, name)
    @test LK._PL_put_xpce_reference_a(ld, t, _cfa("object"))
    r = LK._PL_get_xpce_reference(ld, t)
    @test r[1] == LK.PL_ATOM
    @test lk_name(r[2]) == :object
    # the reference is an ordinary term: @(object) unifies with a constructed one
    u = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, u, _cf_fd(ld, "@", 1), _cf_atom(ld, "object"))
    @test LK.PL_unify(ld, t, u)
    # fd != FUNCTOR_at_sign1 (another functor, another arity, a non-compound): false
    f = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, f, _cf_fd(ld, "f", 1), _cf_atom(ld, "a"))
    @test LK._PL_get_xpce_reference(ld, f) === nothing
    @test LK._PL_get_xpce_reference(ld, _cf_atom(ld, "object")) === nothing
    @test LK._PL_get_xpce_reference(ld, _cf_int(ld, 5)) === nothing
    # `@/1` with an argument that is neither a tagged integer nor a text atom: upstream's `return -1` ("error!", a bool true with
    # *ref unset), pinned as :error — a variable, a compound, a float
    for arg in (_cf_var(ld), f, _cf_float(ld, 1.5))
        w = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_cons_functor(ld, w, _cf_fd(ld, "@", 1), arg)
        @test LK._PL_get_xpce_reference(ld, w) === :error
    end
    # a reference argument is followed: @(X) with X bound to 7 afterwards reads as 7
    x = _cf_var(ld)
    w = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, w, _cf_fd(ld, "@", 1), x)
    @test LK.PL_unify_integer(ld, x, 7)
    @test LK._PL_get_xpce_reference(ld, w) == (LK.PL_INTEGER, 7)
end

# ── CLASS-B rows of pl-fli.c (CLBFLI): the rows below wait on a class-A callee the frozen queue lists; swipl cannot be
# asked for a C call of its foreign interface, so the expected values are written from pl-fli.c (a comment per row names the
# C line's logic) ──

@testset "cons_functorv (pl-fli.c:1474) and PL_cons_functor over it" begin
    _, ld, _ = _cf_engine()
    ta, tx, t3 = _cf_atom(ld, "a"), _cf_var(ld), _cf_int(ld, 3)
    fd3 = _cf_fd(ld, "clb_f", 3)
    h = LK.PL_new_term_refs(ld, 1)
    @test LK.cons_functorv(ld, h, fd3, (ta, tx, t3))        # *a = fd; bindConsVal for each argument
    na = LK.PL_get_name_arity(ld, h)
    @test na !== nothing && lk_name(na[1]) == :clb_f && na[2] == 3
    r = LK.PL_new_term_refs(ld, 1)
    @test LK._PL_get_arg(ld, 1, h, r) && lk_name(LK.PL_get_atom(ld, r)) == :a
    @test LK._PL_get_arg(ld, 3, h, r) && LK.PL_get_integer(ld, r) == 3
    # the unbound argument is the variable itself (bindConsVal links the cell): binding it later shows in the compound
    @test LK._PL_get_arg(ld, 2, h, r) && LK.PL_is_variable(ld, r)
    @test LK.PL_unify_integer(ld, tx, 7)
    @test LK._PL_get_arg(ld, 2, h, r) && LK.PL_get_integer(ld, r) == 7
    # PL_cons_functor is `va_start; cons_functorv`: the same term
    h2 = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, h2, fd3, ta, tx, t3)
    @test LK.PL_compare(ld, h, h2) == 0
    @test !LK.PL_same_compound(ld, h, h2)                   # two compounds, equal not same
    # arity 1 and 2
    h1 = LK.PL_new_term_refs(ld, 1)
    @test LK.cons_functorv(ld, h1, _cf_fd(ld, "clb_g", 1), (t3,))
    @test LK.PL_get_name_arity(ld, h1) |>
        x -> x !== nothing && lk_name(x[1]) == :clb_g && x[2] == 1
    # arity 0: `setHandle(h, nameFunctor(fd))`, the functor's name as an atom, no compound (CLAB2: kills a dropped N == 0 branch)
    fd0 = _cf_fd(ld, "clb_z", 0)
    h0 = LK.PL_new_term_refs(ld, 1)
    @test LK.cons_functorv(ld, h0, fd0, ())
    @test lk_name(LK.PL_get_atom(ld, h0)) == :clb_z
    h0b = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, h0b, fd0)                  # va_start; cons_functorv with no arguments
    @test lk_name(LK.PL_get_atom(ld, h0b)) == :clb_z
    # the tuple's length is the functor's arity (upstream reads `arity` references off the va_list)
    @test_throws AssertionError LK.cons_functorv(ld, h1, fd3, (ta,))
end

@testset "PL_get_string (pl-fli.c:2107)" begin
    _, ld, _ = _cf_engine()
    # a string reference: its ISO Latin-1 bytes
    s = LK.PL_new_term_refs(ld, 1)
    LK.setSlotValue!(ld, s + 1, lk_gnd(_CF, "abc"))
    @test LK.PL_get_string(ld, s) == UInt8[0x61, 0x62, 0x63]
    # a character in 0x80..0xff is one byte (getCharsString of a 'B' string)
    LK.setSlotValue!(ld, s + 1, lk_gnd(_CF, "aé"))
    @test LK.PL_get_string(ld, s) == UInt8[0x61, 0xE9]
    # the last Latin-1 character, 0xff, is still a 'B' string (a wide string starts above it; CLAB2: kills a `<` for the `<=` bound)
    LK.setSlotValue!(ld, s + 1, lk_gnd(_CF, "aÿ"))
    @test LK.PL_get_string(ld, s) == UInt8[0x61, 0xFF]
    # the first character above it, U+0100, is wide
    LK.setSlotValue!(ld, s + 1, lk_gnd(_CF, "aĀ"))
    @test LK.PL_get_string(ld, s) === nothing
    # the empty string
    LK.setSlotValue!(ld, s + 1, lk_gnd(_CF, ""))
    @test LK.PL_get_string(ld, s) == UInt8[]
    # a wide string ('W'): getCharsString returns NULL, so the call fails
    LK.setSlotValue!(ld, s + 1, lk_gnd(_CF, "a€"))
    @test LK.PL_get_string(ld, s) === nothing
    # no string: an atom (even a text one), an integer, a float, a variable, a compound
    @test LK.PL_get_string(ld, _cf_atom(ld, "abc")) === nothing
    @test LK.PL_get_string(ld, _cf_int(ld, 5)) === nothing
    @test LK.PL_get_string(ld, _cf_float(ld, 1.5)) === nothing
    @test LK.PL_get_string(ld, _cf_var(ld)) === nothing
    f = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, f, _cf_fd(ld, "f", 1), _cf_atom(ld, "a"))
    @test LK.PL_get_string(ld, f) === nothing
    # a bound variable is followed to its string
    v = _cf_var(ld)
    w = LK.PL_new_term_refs(ld, 1)
    LK.setSlotValue!(ld, w + 1, lk_gnd(_CF, "xy"))
    @test LK.PL_unify(ld, v, w)
    @test LK.PL_get_string(ld, v) == UInt8[0x78, 0x79]
end
