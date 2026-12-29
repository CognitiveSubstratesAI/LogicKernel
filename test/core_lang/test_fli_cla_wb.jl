# ORIGINAL: white-box rows of the class-A functions of pl-fli.c (CLAFLI: the `PL_cvt_*` wrappers, `PL_get_head`/`PL_get_tail`,
# `PL_get_atom_nchars`, `PL_same_compound`, `PL_module_name`, `PL_call`, `PL_foreign_context_predicate`, `PL_utf8_strlen`,
# `_PL_cons_small_int`, `PL_atom_index`/`PL_atom_from_index`, `PL_new_atom_nchars`, `PL_new_blob` and the xpce references)
# on an unbooted database — no swipl-devel counterpart.
# test/core_lang/test_fli_cla_wb.jl — swipl cannot be asked for a C call of its foreign interface, so the expected values are
# written from pl-fli.c / pl-error.c (a comment per row names the C line's logic). A `PL_cvt_i_*` row's error is the formal of the
# `PL_get_*_ex` it wraps (pl-error.c): `type_error(integer, X)`, `representation_error(int(X))`, `domain_error(not_less_than_zero, X)`.
# The two rows `PL_warningX` and `PL_print_message` are NOT here: they print through the boot's print_message/2, so they wait for
# a booted file (their bodies are `warning` and `printMessage`, which the booted files already run).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _CF = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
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
        a1 = a === nothing ? lk_culprit_text(ld, f + 1) : String(lk_name(a))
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

    # PL_cvt_i_int / PL_cvt_i_int32 = PL_get_integer_ex: a C int; a bigger integer X is representation_error(int(X))
    for f in (LK.PL_cvt_i_int, LK.PL_cvt_i_int32)
        @test f(ld, _cf_int(ld, 7)) == 7
        @test f(ld, _cf_int(ld, -7)) == -7
        @test f(ld, _cf_int(ld, Int(typemax(Int32)))) == typemax(Int32)
        @test f(ld, _cf_int(ld, Int(typemax(Int32)) + 1)) === nothing
        @test _cf_formal(ld)[1:2] == ("representation_error", "int(2147483648)")
        @test f(ld, _cf_atom(ld, "a")) === nothing
        name, a1, culprit = _cf_formal(ld)
        @test (name, a1) == ("type_error", "integer")
        @test lk_eq(culprit, _cfa("a"))
    end

    # PL_cvt_i_uint32 = PL_cvt_i_uint (pl-fli.c:1252): 0..UINT_MAX; -1 is domain_error(not_less_than_zero, -1), 2^32 representation_error(uint(4294967296)) (10.1.21)
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, 0)) == 0
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, Int(typemax(UInt32)))) == typemax(UInt32)
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, -1)) === nothing
    @test _cf_formal(ld)[1:2] == ("domain_error", "not_less_than_zero")
    @test LK.PL_cvt_i_uint32(ld, _cf_int(ld, 1 << 32)) === nothing
    @test _cf_formal(ld)[1:2] == ("representation_error", "uint(4294967296)")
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

    # PL_cvt_i_address = PL_get_pointer_ex: a pointer integer is the address (also a negative one, pl-fli.c:2562 at af9e2e7e); else
    # type_error(address, X), also for a plain integer
    for i in (12345, -1)
        c = _cf_var(ld)
        @test LK.PL_put_pointer(ld, c, i) && LK.PL_cvt_i_address(ld, c) == i
    end
    @test LK.PL_cvt_i_address(ld, _cf_int(ld, 12345)) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "address")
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
    # a NUL byte is a character of the atom, as swipl (NUL-ATOM-1)
    @test sym_text(LK.PL_new_atom_nchars(ld, 3, UInt8[0x61, 0x00, 0x62])) == "a\0b"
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
    # text_atom is PL_new_atom_nchars's type; another PL_BLOB_TEXT type makes another atom of the text
    @test lk_name(LK.PL_new_blob(ld, collect(codeunits("abc")), 3, LK.text_atom)) == :abc
    tty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_TEXT, "cla_text")
    @test LK.is_text_blob(LK.PL_new_blob(ld, UInt8[0x61], 1, tty))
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

# PORT-NEXT5: the text, list, functor, uint64 and type functions of pl-fli.c. swipl cannot
# be asked for a C call of its foreign
# interface, so each expected value is written from the C body named in the testset's title.
"The text `s` as the bytes a C `char *` holds."
_cf_b(s::String) = collect(codeunits(s))

"""
The elements of the proper list term reference `l` holds (an integer as an `Int`, an atom as
its name), or `nothing` when it is no proper list.
"""
function _cf_list(ld, l)
    cur = LK.PL_copy_term_ref(ld, l)
    h = LK.PL_new_term_ref(ld)
    out = Any[]
    while LK.PL_get_list(ld, cur, h, cur)
        i = LK.PL_get_integer(ld, h)
        if i !== nothing
            push!(out, i)
        else
            a = LK.PL_get_atom(ld, h)
            push!(out, a === nothing ? nothing : lk_name(a))
        end
    end
    return LK.PL_get_nil(ld, cur) ? out : nothing
end

"The name of the atom term reference `t` holds, or `nothing`."
function _cf_atomname(ld, t)
    a = LK.PL_get_atom(ld, t)
    return a === nothing ? nothing : lk_name(a)
end

@testset "PL_put_atom_(n)chars (pl-fli.c:3092-3118)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    # lookupAtom(s, len): the first len bytes
    @test LK.PL_put_atom_nchars(ld, t, 2, _cf_b("abc"))
    @test _cf_atomname(ld, t) == :ab
    # (size_t)-1: the whole text (PL_new_atom_nchars)
    @test LK.PL_put_atom_nchars(ld, t, -1, _cf_b("abc"))
    @test _cf_atomname(ld, t) == :abc
    @test LK.PL_put_atom_nchars(ld, t, 0, _cf_b("abc"))     # the empty atom
    @test _cf_atomname(ld, t) == Symbol("")
    @test LK.PL_put_atom_chars(ld, t, _cf_b("xyz"))
    @test _cf_atomname(ld, t) == :xyz
    # strlen: the text ends at the first NUL byte (a byte vector is no C string)
    @test LK.PL_put_atom_chars(ld, t, UInt8[0x68, 0x69, 0x00, 0x6a])
    @test _cf_atomname(ld, t) == :hi
    # the atom is the atom of the table: it unifies with the symbol's atom put with
    # PL_put_atom
    @test LK.PL_put_atom_chars(ld, t, _cf_b("same"))
    @test LK.PL_unify(ld, t, _cf_atom(ld, "same"))
    @test LK.PL_is_atom(ld, t)
    # a NUL byte inside the first len bytes is a character of the atom (lookupAtom(s, len))
    @test LK.PL_put_atom_nchars(ld, t, 3, UInt8[0x61, 0x00, 0x62])
    @test LK.sym_text(LK.PL_get_atom(ld, t)) == "a\0b"
end

@testset "PL_put_string_(n)chars (pl-fli.c:3121-3150)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_string_nchars(ld, t, 2, _cf_b("abc"))
    @test LK.PL_is_string(ld, t)
    @test !LK.PL_is_atom(ld, t)
    @test lk_value(lk_answer(ld, t)) == "ab"
    @test LK.PL_put_string_chars(ld, t, _cf_b("hello"))
    @test lk_value(lk_answer(ld, t)) == "hello"
    # strlen: the text ends at the first NUL byte
    @test LK.PL_put_string_chars(ld, t, UInt8[0x68, 0x69, 0x00, 0x6a])
    @test lk_value(lk_answer(ld, t)) == "hi"
    # len 0: the empty string, still a string
    @test LK.PL_put_string_nchars(ld, t, 0, _cf_b("abc"))
    @test LK.PL_is_string(ld, t)
    @test lk_value(lk_answer(ld, t)) == ""
    # ISO Latin-1: the byte 0xE9 is the character é (as PL_new_atom_nchars)
    @test LK.PL_put_string_nchars(ld, t, 2, UInt8[0x61, 0xE9])
    @test lk_value(lk_answer(ld, t)) == "aé"
    # a NUL byte is a character of a string (globalString keeps len bytes)
    @test LK.PL_put_string_nchars(ld, t, 3, UInt8[0x61, 0x00, 0x62])
    @test lk_value(lk_answer(ld, t)) == "a\0b"
    # one string, one value: two puts of the same text unify, another text does not
    u = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_string_chars(ld, t, _cf_b("same"))
    @test LK.PL_put_string_chars(ld, u, _cf_b("same"))
    @test LK.PL_unify(ld, t, u)
    @test LK.PL_put_string_chars(ld, u, _cf_b("other"))
    @test !LK.PL_unify(ld, t, u)
end

@testset "PL_put_list_(n)codes / (n)chars (pl-fli.c:3194-3260)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list_codes(ld, t, _cf_b("abc"))
    @test _cf_list(ld, t) == [97, 98, 99]
    @test LK.PL_put_list_ncodes(ld, t, 2, _cf_b("abc"))     # only the first len codes
    @test _cf_list(ld, t) == [97, 98]
    # len == 0: setHandle(t, ATOM_nil)
    @test LK.PL_put_list_ncodes(ld, t, 0, _cf_b("abc"))
    @test LK.PL_get_nil(ld, t)
    @test _cf_list(ld, t) == Any[]
    @test LK.PL_put_list_ncodes(ld, t, 1, _cf_b("z"))       # one cell, its tail []
    @test _cf_list(ld, t) == [122]
    # `(intptr_t)*chars & 0xff`: a byte above 0x7f is a code 128..255 (0xE9 is 233)
    @test LK.PL_put_list_ncodes(ld, t, 2, UInt8[0x61, 0xE9])
    @test _cf_list(ld, t) == [97, 233]
    # a NUL byte is the code 0 of a code list (strlen ends the _codes form at it)
    @test LK.PL_put_list_ncodes(ld, t, 3, UInt8[0x61, 0x00, 0x62])
    @test _cf_list(ld, t) == [97, 0, 98]
    @test LK.PL_put_list_codes(ld, t, UInt8[0x61, 0x00, 0x62])
    @test _cf_list(ld, t) == [97]

    @test LK.PL_put_list_chars(ld, t, _cf_b("abc"))
    @test _cf_list(ld, t) == [:a, :b, :c]
    @test LK.PL_put_list_nchars(ld, t, 2, _cf_b("abc"))
    @test _cf_list(ld, t) == [:a, :b]
    @test LK.PL_put_list_nchars(ld, t, 0, _cf_b("abc"))
    @test LK.PL_get_nil(ld, t)
    @test LK.PL_put_list_chars(ld, t, UInt8[0x61, 0x00, 0x62])   # strlen: "a"
    @test _cf_list(ld, t) == [:a]
    @test LK.PL_put_list_nchars(ld, t, 2, UInt8[0x61, 0xE9])
    @test _cf_list(ld, t) == [:a, Symbol("é")]
    # the code 0 has its atom too (codeToAtom; swipl: char_code(C, 0) succeeds)
    @test LK.PL_put_list_nchars(ld, t, 2, UInt8[0x61, 0x00])
    @test _cf_list(ld, t) == [:a, LK._sym_of_text("\0")]
    # the list is a list: it is a pair and unifies with a list built by PL_cons_list_v
    @test LK.PL_put_list_codes(ld, t, _cf_b("ab"))
    @test LK.PL_is_pair(ld, t)
    two = LK.PL_new_term_refs(ld, 2)
    @test LK.PL_put_integer(ld, two, 97)
    @test LK.PL_put_integer(ld, two + 1, 98)
    u = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_list_v(ld, u, 2, two)
    @test LK.PL_unify(ld, t, u)
    @test LK.PL_skip_list(ld, t) == (LK.PL_LIST, 2)
end

@testset "PL_unify_list_(n)codes / (n)chars (pl-fli.c:3637-3702)" begin
    _, ld, _ = _cf_engine()
    # an unbound term: put a list, then unify
    v = _cf_var(ld)
    @test LK.PL_unify_list_codes(ld, v, _cf_b("abc"))
    @test _cf_list(ld, v) == [97, 98, 99]
    v = _cf_var(ld)
    @test LK.PL_unify_list_nchars(ld, v, 2, _cf_b("abc"))
    @test _cf_list(ld, v) == [:a, :b]
    # a partial list [97|T] with "ab": T is [98]
    tl = _cf_var(ld)
    l = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_list(ld, l, _cf_int(ld, 97), tl)
    @test LK.PL_unify_list_codes(ld, l, _cf_b("ab"))
    @test _cf_list(ld, tl) == [98]
    @test _cf_list(ld, l) == [97, 98]
    # a longer list than the text: the nil of the text is not the list's tail
    l = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list_codes(ld, l, _cf_b("abc"))
    @test !LK.PL_unify_list_codes(ld, l, _cf_b("ab"))
    # a shorter list than the text, a different code, a non-list
    @test !LK.PL_unify_list_codes(ld, l, _cf_b("abcd"))
    @test !LK.PL_unify_list_codes(ld, l, _cf_b("abd"))
    @test !LK.PL_unify_list_codes(ld, _cf_atom(ld, "foo"), _cf_b("a"))
    # a bound list of the same text: true; the empty text on [] is true, on a list false
    @test LK.PL_unify_list_codes(ld, l, _cf_b("abc"))
    nil = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_nil(ld, nil)
    @test LK.PL_unify_list_ncodes(ld, nil, 0, _cf_b("abc"))
    @test !LK.PL_unify_list_ncodes(ld, l, 0, _cf_b("abc"))
    # a byte above 0x7f is the code `byte & 0xff` (0xE9 is 233, the atom é) on the bound-list path too
    e = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list_ncodes(ld, e, 2, UInt8[0x61, 0xE9])
    @test LK.PL_unify_list_ncodes(ld, e, 2, UInt8[0x61, 0xE9])
    @test !LK.PL_unify_list_ncodes(ld, e, 2, UInt8[0x61, 0x69])
    @test LK.PL_put_list_nchars(ld, e, 2, UInt8[0x61, 0xE9])
    @test LK.PL_unify_list_nchars(ld, e, 2, UInt8[0x61, 0xE9])
    @test !LK.PL_unify_list_nchars(ld, e, 2, UInt8[0x61, 0x69])
    # the chars forms: a list of atoms; an integer element does not unify with an atom
    c = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list_chars(ld, c, _cf_b("xy"))
    @test LK.PL_unify_list_chars(ld, c, _cf_b("xy"))
    @test !LK.PL_unify_list_chars(ld, c, _cf_b("xz"))
    # the codes 97.. are not the atoms a..
    @test !LK.PL_unify_list_chars(ld, l, _cf_b("abc"))
    @test !LK.PL_unify_list_codes(ld, c, _cf_b("xy"))
    # a failed unify leaves the term references' count: the head reference is released on
    # success
    w = _cf_var(ld)
    @test LK.PL_unify_list_chars(ld, w, UInt8[0x68, 0x69, 0x00, 0x6a])   # strlen: "hi"
    @test _cf_list(ld, w) == [:h, :i]
end

@testset "PL_put_list (pl-fli.c:3360)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list(ld, t)
    @test LK.PL_is_pair(ld, t)
    h, tl = LK.PL_new_term_refs(ld, 1), LK.PL_new_term_refs(ld, 1)
    @test LK.PL_get_list(ld, t, h, tl)
    # setVar(*a++), setVar(*a): two fresh variables
    @test LK.PL_is_variable(ld, h)
    @test LK.PL_is_variable(ld, tl)
    @test !LK.PL_is_variable(ld, t)
    # the cell's arguments are bindable: bind the head, the tail, read the list back
    @test LK.PL_unify_integer(ld, h, 5)
    @test LK.PL_unify_nil(ld, tl)
    @test _cf_list(ld, t) == [5]
    # two puts are two different cells
    u = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list(ld, u)
    @test LK.PL_get_arg_sz(ld, 1, u, h)
    @test LK.PL_is_variable(ld, h)
end

@testset "PL_new_functor_sz, PL_functor_name, PL_functor_arity_sz (pl-fli.c:757)" begin
    _, ld, _ = _cf_engine()
    f = LK.PL_new_functor_sz(ld, _cfa("pn5_f"), 3)
    # lookupFunctorDef: one functor per name/arity
    @test f == _cf_fd(ld, "pn5_f", 3)
    @test f == LK.PL_new_functor_sz(ld, _cfa("pn5_f"), 3)
    @test f != LK.PL_new_functor_sz(ld, _cfa("pn5_f"), 2)
    @test f != LK.PL_new_functor_sz(ld, _cfa("pn5_g"), 3)
    @test lk_name(LK.PL_functor_name(ld, f)) == :pn5_f
    @test LK.PL_functor_arity_sz(ld, f) == 3
    # arity 0: a functor of arity 0 is its own
    f0 = LK.PL_new_functor_sz(ld, _cfa("pn5_f"), 0)
    @test f0 != f
    @test LK.PL_functor_arity_sz(ld, f0) == 0
    @test lk_name(LK.PL_functor_name(ld, f0)) == :pn5_f
    # a built-in functor: '[|]'/2 is FUNCTOR_dot2
    @test LK.PL_new_functor_sz(ld, _cfa("[|]"), 2) == ld.functor_dot2
    @test lk_name(LK.PL_functor_name(ld, ld.functor_dot2)) == LK.LIST_CONS_NAME
    @test LK.PL_functor_arity_sz(ld, ld.functor_dot2) == 2
    # the functor builds a term PL_is_functor finds
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, t, f, _cf_int(ld, 1), _cf_int(ld, 2), _cf_int(ld, 3))
    @test LK.PL_is_functor(ld, t, _cfa("pn5_f"), 3)
end

@testset "PL_get_compound_name_arity_sz (pl-fli.c:2550)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    h2 = _cf_fd(ld, "pn5_h", 2)
    @test LK.PL_cons_functor(ld, t, h2, _cf_int(ld, 1), _cf_atom(ld, "a"))
    na = LK.PL_get_compound_name_arity_sz(ld, t)
    @test na !== nothing
    @test lk_name(na[1]) == :pn5_h
    @test na[2] == 2
    # a compound only: an atom (PL_get_name_arity's name/0) is no compound, nor are a
    # number, a variable, []
    @test LK.PL_get_compound_name_arity_sz(ld, _cf_atom(ld, "pn5_h")) === nothing
    # the difference, pinned
    @test LK.PL_get_name_arity(ld, _cf_atom(ld, "pn5_h")) !== nothing
    @test LK.PL_get_compound_name_arity_sz(ld, _cf_int(ld, 3)) === nothing
    @test LK.PL_get_compound_name_arity_sz(ld, _cf_float(ld, 1.5)) === nothing
    @test LK.PL_get_compound_name_arity_sz(ld, _cf_var(ld)) === nothing
    n = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_nil(ld, n)
    @test LK.PL_get_compound_name_arity_sz(ld, n) === nothing
    # a list cell is the compound '[|]'/2
    l = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list_codes(ld, l, _cf_b("ab"))
    na = LK.PL_get_compound_name_arity_sz(ld, l)
    @test na !== nothing && lk_name(na[1]) == Symbol("[|]") && na[2] == 2
    # a bound variable is followed
    v = _cf_var(ld)
    @test LK.PL_unify(ld, v, t)
    na = LK.PL_get_compound_name_arity_sz(ld, v)
    @test na !== nothing && lk_name(na[1]) == :pn5_h && na[2] == 2
end

@testset "PL_get_arg_sz (pl-fli.c:2666)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    p3 = _cf_fd(ld, "pn5_p", 3)
    @test LK.PL_cons_functor(ld, t, p3, _cf_int(ld, 10), _cf_atom(ld, "b"), _cf_var(ld))
    a = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_get_arg_sz(ld, 1, t, a)
    @test LK.PL_get_integer(ld, a) == 10
    @test LK.PL_get_arg_sz(ld, 2, t, a)
    @test _cf_atomname(ld, a) == :b
    @test LK.PL_get_arg_sz(ld, 3, t, a)
    @test LK.PL_is_variable(ld, a)
    # `index > 0` and `--index < arity`: 0 and arity + 1 are false, and `a` is left as it
    # was
    @test LK.PL_put_integer(ld, a, 77)
    @test !LK.PL_get_arg_sz(ld, 0, t, a)
    @test !LK.PL_get_arg_sz(ld, 4, t, a)
    @test !LK.PL_get_arg_sz(ld, 100, t, a)
    @test LK.PL_get_integer(ld, a) == 77
    # not a compound: an atom, a number, a variable, []
    @test !LK.PL_get_arg_sz(ld, 1, _cf_atom(ld, "pn5_p"), a)
    @test !LK.PL_get_arg_sz(ld, 1, _cf_int(ld, 3), a)
    @test !LK.PL_get_arg_sz(ld, 1, _cf_var(ld), a)
    # the argument is the SAME variable: binding it through `a` binds the term's argument
    @test LK.PL_get_arg_sz(ld, 3, t, a)
    @test LK.PL_unify_integer(ld, a, 9)
    b = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_get_arg_sz(ld, 3, t, b)
    @test LK.PL_get_integer(ld, b) == 9
    # agrees with _PL_get_arg inside the arity
    for i in 1:3
        @test LK.PL_get_arg_sz(ld, i, t, a) == LK._PL_get_arg(ld, i, t, b)
    end
end

@testset "PL_put_uint64, PL_get_uint64(_ex), PL_get_uintptr (pl-fli.c:2367)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    for i in (UInt64(0), UInt64(5), UInt64(typemax(Int64)))
        @test LK.PL_put_uint64(ld, t, i)
        @test LK.PL_get_uint64(ld, t) === i
        @test LK.PL_get_uint64_ex(ld, t) === i
        @test LK.PL_get_uintptr(ld, t) === UInt(i)
        # up to Int64's maximum a plain integer
        @test LK.PL_get_int64(ld, t) == Int(i)
        @test LK.PL_is_integer(ld, t)
    end
    # past Int64's maximum the value is a big integer, which this payload holds and reads back
    for i in (UInt64(typemax(Int64)) + 1, typemax(UInt64))
        @test LK.PL_put_uint64(ld, t, i)
        @test LK.PL_get_uint64(ld, t) === i
        @test LK.PL_get_uint64_ex(ld, t) === i
        @test LK.PL_get_int64(ld, t) === nothing            # not an int64
        @test LK.PL_get_uintptr(ld, t) === nothing          # PL_get_int64 fails
        @test LK.PL_is_integer(ld, t)
    end
    # a negative integer: false, and with _ex domain_error(not_less_than_zero, -1)
    m = _cf_int(ld, -1)
    @test LK.PL_get_uint64(ld, m) === nothing
    @test LK.PL_get_uintptr(ld, m) === nothing
    @test LK.PL_exception(ld, 0) == 0                       # the plain form raises nothing
    @test LK.PL_get_uint64_ex(ld, m) === nothing
    @test _cf_formal(ld)[1:2] == ("domain_error", "not_less_than_zero")
    m = _cf_int(ld, typemin(Int64))                         # a value-table integer
    @test LK.PL_get_uint64(ld, m) === nothing
    @test LK.PL_get_uint64_ex(ld, m) === nothing
    @test _cf_formal(ld)[1:2] == ("domain_error", "not_less_than_zero")
    # no integer: false; with _ex type_error(integer, X), instantiation_error for a variable
    for x in (_cf_atom(ld, "a"), _cf_float(ld, 1.0))
        @test LK.PL_get_uint64(ld, x) === nothing
        @test LK.PL_exception(ld, 0) == 0
        @test LK.PL_get_uint64_ex(ld, x) === nothing
        @test _cf_formal(ld)[1:2] == ("type_error", "integer")
    end
    v = _cf_var(ld)
    @test LK.PL_get_uint64(ld, v) === nothing
    @test LK.PL_exception(ld, 0) == 0
    @test LK.PL_get_uint64_ex(ld, v) === nothing
    @test _cf_formal(ld)[1] == "instantiation_error"
    # a bound variable is followed
    @test LK.PL_unify_integer(ld, v, 42)
    @test LK.PL_get_uint64(ld, v) === UInt64(42)
end

# A payload without BigInt refuses the value (`_put_big`, a declared difference): an ArgumentError, never a wrong value. Asked of
# `put_uint64`, whose term PL_put_uint64 stores, so that no kernel is compiled for this payload. DefaultTerm holds the value.
@testset "PL_put_uint64: past Int64's maximum on a payload without BigInt" begin
    @test_throws ArgumentError LK.put_uint64(
        LK.Term{Union{Int64, Float64, String}}, typemax(UInt64)
    )
    @test LK.gnd_value(LK.put_uint64(LK.DefaultTerm, typemax(UInt64))) == big(2)^64 - 1
end

@testset "PL_term_type (pl-fli.c:4584)" begin
    _, ld, _ = _cf_engine()
    @test LK.PL_term_type(ld, _cf_var(ld)) == LK.PL_VARIABLE
    @test LK.PL_term_type(ld, _cf_atom(ld, "a")) == LK.PL_ATOM
    @test LK.PL_term_type(ld, _cf_int(ld, 5)) == LK.PL_INTEGER
    # a value-table integer
    @test LK.PL_term_type(ld, _cf_int(ld, typemax(Int64))) == LK.PL_INTEGER
    @test LK.PL_term_type(ld, _cf_float(ld, 1.5)) == LK.PL_FLOAT
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_string_chars(ld, t, _cf_b("s"))
    @test LK.PL_term_type(ld, t) == LK.PL_STRING
    @test LK.PL_put_nil(ld, t)
    # [] is no text atom: PL_NIL, not PL_ATOM
    @test LK.PL_term_type(ld, t) == LK.PL_NIL
    @test LK.PL_put_list_codes(ld, t, _cf_b("ab"))
    @test LK.PL_term_type(ld, t) == LK.PL_LIST_PAIR
    @test LK.PL_put_list(ld, t)
    @test LK.PL_term_type(ld, t) == LK.PL_LIST_PAIR
    @test LK.PL_cons_functor(ld, t, _cf_fd(ld, "pn5_t", 2), _cf_int(ld, 1), _cf_int(ld, 2))
    @test LK.PL_term_type(ld, t) == LK.PL_TERM
    # upstream tests only `fd->name == ATOM_dict`: dict/3 (key-value pairs plus the tag)
    # is a PL_DICT
    tag, one, key = _cf_atom(ld, "tag"), _cf_int(ld, 1), _cf_atom(ld, "k")
    @test LK.PL_cons_functor(
        ld, t, LK.lookupFunctorDef(ld.functors, LK.ATOM_dict, 3), tag, one, key
    )
    @test LK.PL_term_type(ld, t) == LK.PL_DICT
    # ATOM_dict is the reserved symbol C'dict', not the text atom dict (swipl: compound_name_arity(_{a:1}, N, _), N \== dict)
    @test LK.PL_cons_functor(ld, t, _cf_fd(ld, "dict", 3), tag, one, key)
    @test LK.PL_term_type(ld, t) == LK.PL_TERM
    # a compound named by another atom with the same arity is not
    @test LK.PL_cons_functor(ld, t, _cf_fd(ld, "pn5_d", 3), tag, one, key)
    @test LK.PL_term_type(ld, t) == LK.PL_TERM
    # a blob that is no text atom: PL_BLOB
    b = LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "pn5_blob"))
    @test LK.PL_put_atom(ld, t, b)
    @test LK.PL_term_type(ld, t) == LK.PL_BLOB
    # a variable is PL_VARIABLE until it is bound; then the type of its value
    v = _cf_var(ld)
    @test LK.PL_term_type(ld, v) == LK.PL_VARIABLE
    @test LK.PL_unify_integer(ld, v, 3)
    @test LK.PL_term_type(ld, v) == LK.PL_INTEGER
    # the constants are SWI-Prolog.h's
    @test (LK.PL_VARIABLE, LK.PL_ATOM, LK.PL_INTEGER) == (1, 2, 3)
    @test (LK.PL_RATIONAL, LK.PL_FLOAT, LK.PL_STRING) == (4, 5, 6)
    @test (LK.PL_TERM, LK.PL_NIL, LK.PL_BLOB) == (7, 8, 9)
    @test (LK.PL_LIST_PAIR, LK.PL_DICT) == (10, 44)
end

@testset "PL_put/get/unify_pointer, PL_cvt_o_address (pl-fli.c:2489, 3304, 3848, 1433)" begin
    _, ld, _ = _cf_engine()
    t = LK.PL_new_term_refs(ld, 1)
    # the kernel's pointers are integers: a put pointer is read back
    @test LK.PL_put_pointer(ld, t, 123456)
    @test LK.PL_get_pointer(ld, t) == 123456
    @test LK.PL_get_int64(ld, t) == 123456
    @test LK.PL_term_type(ld, t) == LK.PL_INTEGER
    # a negative int64 is a pointer too; one that does not fit the tagged word is representation_error(address)
    @test LK.PL_put_pointer(ld, t, -5)
    @test LK.PL_get_pointer(ld, t) == -5
    @test !LK.PL_put_pointer(ld, t, typemax(Int64))
    @test _cf_formal(ld)[1:2] == ("representation_error", "address")
    # PL_get_pointer reads integers only (no atom, no float, no unbound variable)
    @test LK.PL_get_pointer(ld, _cf_atom(ld, "ptr6_a")) === nothing
    @test LK.PL_get_pointer(ld, _cf_float(ld, 1.5)) === nothing
    @test LK.PL_get_pointer(ld, _cf_var(ld)) === nothing
    # PL_unify_pointer: binds a variable, agrees with an equal integer, fails on another
    v = _cf_var(ld)
    @test LK.PL_unify_pointer(ld, v, 4242)
    @test LK.PL_get_pointer(ld, v) == 4242
    @test LK.PL_unify_pointer(ld, v, 4242)
    @test !LK.PL_unify_pointer(ld, v, 4243)
    @test !LK.PL_unify_pointer(ld, _cf_atom(ld, "ptr6_b"), 4242)
    @test LK.PL_exception(ld, 0) == 0                     # PL_unify_atomic: no type error
    @test !LK.PL_unify_pointer(ld, _cf_int(ld, 7), 7)     # a plain integer is not the pointer (0bf03c7fb)
    w = _cf_var(ld)
    @test !LK.PL_unify_pointer(ld, w, typemax(Int64))     # past the tagged word
    @test _cf_formal(ld)[1:2] == ("representation_error", "address")
    # PL_cvt_o_address(address, term): the address first, then the term
    p = _cf_var(ld)
    @test LK.PL_cvt_o_address(ld, 99, p)
    @test LK.PL_get_pointer(ld, p) == 99
    @test !LK.PL_cvt_o_address(ld, 100, p)
    @test !LK.PL_cvt_o_address(ld, 99, _cf_atom(ld, "ptr6_c"))
end

@testset "PL_get_text_as_atom (pl-fli.c:2234)" begin
    _, ld, _ = _cf_engine()
    # an atom is returned as it is, whatever the flags (even none)
    a = LK.PL_get_text_as_atom(ld, _cf_atom(ld, "tx6_a"), UInt32(0))
    @test a !== nothing && lk_name(a) == :tx6_a
    # a string under CVT_STRING; not without it
    s = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_string_chars(ld, s, _cf_b("tx6 s"))
    r = LK.PL_get_text_as_atom(ld, s, UInt32(LK.CVT_STRING))
    @test r !== nothing && lk_name(r) == Symbol("tx6 s")
    @test LK.PL_get_text_as_atom(ld, s, UInt32(LK.CVT_ATOM)) === nothing
    # an integer under CVT_INTEGER: the atom of its digits
    i = LK.PL_get_text_as_atom(ld, _cf_int(ld, 42), UInt32(LK.CVT_INTEGER))
    @test i !== nothing && lk_name(i) == Symbol("42")
    @test LK.PL_get_text_as_atom(ld, _cf_int(ld, 42), UInt32(LK.CVT_STRING)) === nothing
    # a code list under CVT_LIST, a text of the same characters is one atom
    l = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_list_codes(ld, l, _cf_b("tx6"))
    c = LK.PL_get_text_as_atom(ld, l, UInt32(LK.CVT_LIST))
    @test c !== nothing && lk_name(c) == :tx6
    @test LK.PL_get_text_as_atom(ld, l, UInt32(LK.CVT_STRING)) === nothing
    # a variable has no text
    @test LK.PL_get_text_as_atom(ld, _cf_var(ld), UInt32(LK.CVT_ALL)) === nothing
    # one text, one atom: the same index as the atom the symbol makes
    @test LK.PL_atom_index(ld, c) == LK.PL_atom_index(ld, _cfa("tx6"))
end

@testset "PL_new_module, PL_context, PL_get_module (pl-fli.c:4738-4755, 2617)" begin
    gd, ld, _ = _cf_engine()
    # an existing module is found, a new one made once
    @test LK.PL_new_module(ld, _cfa("user")).index == LK.MODULE_user(gd).index
    m = LK.PL_new_module(ld, _cfa("md6_new"))
    @test lk_name(LK.PL_module_name(m)) == :md6_new
    @test LK.PL_new_module(ld, _cfa("md6_new")).index == m.index
    @test m.index != LK.MODULE_user(gd).index
    # PL_context outside a foreign predicate (no environment frame): user
    @test ld.environment_frame == 0
    @test LK.PL_context(ld).index == LK.MODULE_user(gd).index
    # inside a frame whose context module is set (FR_CONTEXT): that module, as contextModule(fr) reads it
    # (a pool frame record no query owns, as test_gc_driver.jl's `environment_frame = 1`; put back after)
    fr = ld.frames[1]
    saved_fr = (fr.flags, fr.context)
    try
        LK.setContextModule!(fr, m.index)
        ld.environment_frame = 1
        @test LK.PL_context(ld).index == m.index
    finally
        ld.environment_frame = 0
        fr.flags, fr.context = saved_fr
    end
    @test LK.PL_context(ld).index == LK.MODULE_user(gd).index
    # PL_get_module: the module an atom names (made if there is none), nothing for a non-atom
    g = LK.PL_get_module(ld, _cf_atom(ld, "md6_new"))
    @test g !== nothing && g.index == m.index
    g2 = LK.PL_get_module(ld, _cf_atom(ld, "md6_other"))
    @test g2 !== nothing && lk_name(LK.PL_module_name(g2)) == :md6_other
    @test g2.index != m.index
    @test LK.PL_get_module(ld, _cf_int(ld, 3)) === nothing
    @test LK.PL_get_module(ld, _cf_var(ld)) === nothing
end

@testset "PL_cvt_encoding, PL_cvt_set_encoding (pl-fli.c:1152-1167)" begin
    # sp_encoding starts as REP_UTF8 and is process-wide: put back at the end
    @test (LK.REP_ISO_LATIN_1, LK.REP_UTF8, LK.REP_MB) ==
        (0x00000000, 0x00100000, 0x00200000)
    saved = LK.PL_cvt_encoding()
    @test saved == LK.REP_UTF8                         # the initial value (nothing else sets it)
    try
        LK._sp_encoding[] = LK.REP_UTF8
        @test LK.PL_cvt_encoding() == LK.REP_UTF8
        @test LK.PL_cvt_set_encoding(LK.REP_ISO_LATIN_1)
        @test LK.PL_cvt_encoding() == LK.REP_ISO_LATIN_1
        @test LK.PL_cvt_set_encoding(LK.REP_MB)
        @test LK.PL_cvt_encoding() == LK.REP_MB
        # any other value is refused and edits nothing
        @test !LK.PL_cvt_set_encoding(UInt32(0x00300000))
        @test !LK.PL_cvt_set_encoding(UInt32(1))
        @test LK.PL_cvt_encoding() == LK.REP_MB
        @test LK.PL_cvt_set_encoding(LK.REP_UTF8)
        @test LK.PL_cvt_encoding() == LK.REP_UTF8
    finally
        LK._sp_encoding[] = saved
    end
end

@testset "PL_atom_chars/nchars/wchars/mbchars (pl-fli.c:1054-1100, 2096)" begin
    _, ld, _ = _cf_engine()
    # an atom is its symbol term here (`PL_atom_chars(ld, a::T)`)
    wa = _cfa
    narrow, wide = wa("at6"), wa("aĀ")
    # PL_atom_chars: the name's bytes
    @test LK.PL_atom_chars(ld, narrow)[1:3] == _cf_b("at6")
    # PL_atom_nchars: (length, bytes) of a text atom, NULL for a wide one
    n = LK.PL_atom_nchars(ld, narrow)
    @test n !== nothing && n[1] == 3 && n[2][1:3] == _cf_b("at6")
    @test LK.PL_atom_nchars(ld, wide) === nothing
    e = LK.PL_atom_nchars(ld, wa("aé"))               # ISO Latin-1: one byte for é
    @test e !== nothing && e[1] == 2 && e[2][1:2] == UInt8[0x61, 0xE9]
    # a blob (not a ucs_atom) answers too, with its data
    b = LK.PL_new_blob(ld, UInt8[1, 2, 3], 3, LK.PL_blob_t(LK.PL_BLOB_UNIQUE, "at6_blob"))
    nb = LK.PL_atom_nchars(ld, b)
    @test nb !== nothing && nb[1] == 3 && nb[2][1:3] == UInt8[1, 2, 3]
    # PL_atom_wchars: the code points of a wide atom; a text atom's bytes widened; NULL for a blob
    @test LK.PL_atom_wchars(ld, wide) == (2, UInt32[0x61, 0x100])
    @test LK.PL_atom_wchars(ld, narrow) == (3, UInt32[0x61, 0x74, 0x36])
    @test LK.PL_atom_wchars(ld, wa("aé")) == (2, UInt32[0x61, (0xE9 % Cchar) % UInt32])
    @test LK.PL_atom_wchars(ld, b) === nothing
    # PL_atom_mbchars (REP_UTF8): the UTF-8 bytes, their count; an atom without text is false
    u = LK.PL_atom_mbchars(ld, narrow, LK.REP_UTF8)
    @test u !== nothing && u[1] == 3 && u[2][1:3] == _cf_b("at6")
    m = LK.PL_atom_mbchars(ld, wa("aé"), LK.REP_UTF8)
    @test m !== nothing && m[1] == 3 && m[2][1:3] == UInt8[0x61, 0xC3, 0xA9]
    mw = LK.PL_atom_mbchars(ld, wide, LK.REP_UTF8)
    @test mw !== nothing && mw[1] == 3 && mw[2][1:3] == UInt8[0x61, 0xC4, 0x80]
    @test LK.PL_atom_mbchars(ld, b, LK.REP_UTF8) === nothing
    @test LK.PL_exception(ld, 0) == 0
    # CVT_EXCEPTION: type_error(atom, Blob)
    @test LK.PL_atom_mbchars(ld, b, LK.REP_UTF8 | LK.CVT_EXCEPTION) === nothing
    @test _cf_formal(ld)[1:2] == ("type_error", "atom")
    # neither REP_UTF8 nor REP_MB: the target is ISO Latin-1 (pl-text.c PL_mb_text)
    l1 = LK.PL_atom_mbchars(ld, wa("aé"), UInt32(0))
    @test l1 !== nothing && l1[1] == 2 && l1[2][1:2] == UInt8[0x61, 0xE9]
end

@testset "_PL_get_atomic (pl-fli.c:4392)" begin
    _, ld, _ = _cf_engine()
    a = LK._PL_get_atomic(ld, _cf_atom(ld, "ga6"))
    @test a == LK._atom_word!(ld, _cfa("ga6"))              # `return valHandle(t)`: the word, not the value
    @test LK._PL_get_atomic(ld, _cf_int(ld, 5)) == LK.consInt(Int64(5))
    # (`lk_eq`: the alternative term types have no `==`)
    @test lk_eq(
        LK._value_term(ld, LK._PL_get_atomic(ld, _cf_float(ld, 1.5))), lk_gnd(_CF, 1.5)
    )
    s = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_string_chars(ld, s, _cf_b("ga6 s"))
    @test lk_eq(LK._value_term(ld, LK._PL_get_atomic(ld, s)), lk_gnd(_CF, "ga6 s"))
    # the atomic term unifies with the reference it was read from (`PL_unify_atomic` takes the term)
    @test LK.PL_unify_atomic(ld, s, lk_gnd(_CF, "ga6 s"))
    # DIVERGES (declared): 0 for an unbound variable; a compound gives its word, as upstream
    @test LK._PL_get_atomic(ld, _cf_var(ld)) == 0
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor(ld, t, _cf_fd(ld, "ga6_f", 1), _cf_int(ld, 1))
    @test LK._is_gcompound(LK._PL_get_atomic(ld, t))
end
