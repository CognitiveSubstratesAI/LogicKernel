# ORIGINAL: white-box rows of the pl-fli.c functions FLI10 ports (get_value_text, PL_get_arg_values, PL_get_list_slice,
# PL_atom_mbchars, PL_atom_chars, PL_atom_nchars, PL_atom_wchars, PL_new_functor_sz, PL_new_functor, PL_functor_name,
# PL_functor_arity_sz, PL_term_type) on an unbooted database — no swipl-devel counterpart for a C call of the foreign interface.
# Expected values are the C text's (pl-fli.c at 18168e629eab, line numbers in the testset names); no swipl 11.1.0 oracle exists locally.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
const _F10 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f10a(x::String) = lk_sym(_F10, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f10_engine()
    gd = LK.setupProlog(_F10)
    ld = LK.PL_local_data{_F10}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

"A new term reference holding the atom `x`."
function _f10_atom(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, _f10a(x))
    return t
end

"A new term reference holding the integer `i`."
function _f10_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
    return t
end

"A new term reference holding a fresh variable."
function _f10_var(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_variable(ld, t)
    return t
end

"A new term reference holding the string `x` (its grounded value, put without the functions under test)."
function _f10_str(ld, x::String)
    t = LK.PL_new_term_refs(ld, 1)
    LK.setSlotValue!(ld, t + 1, LK.mk_gnd(_F10, x))
    return t
end

"A new term reference holding `[]`."
function _f10_nil(ld)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_nil(ld, t)
    return t
end

"A new term reference holding the list of the integers `xs`."
function _f10_list(ld, xs::Vector{Int})
    l = _f10_nil(ld)
    for x in reverse(xs)
        h = _f10_int(ld, x)
        @test LK.PL_cons_list(ld, l, h, l)
    end
    return l
end

"A new term reference holding `name(args...)`, argument `i` put by `putters[i](ld, ref)`."
function _f10_cmp(ld, name::String, putters)
    n = length(putters)
    base = LK.PL_new_term_refs(ld, n)
    for (i, p) in enumerate(putters)
        @test p(base + i - 1)
    end
    f = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _f10a(name)), n)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor_v(ld, t, f, base)
    return t
end

"The name of the atom `a` (a symbol or its text)."
_f10n(a) = String(lk_name(a))

const _F10_U = LK.REP_UTF8
const _F10_B = collect(codeunits("abc"))

@testset "get_value_text (pl-fli.c:1739)" begin
    _, ld = _f10_engine()
    # the text of an atom, as cvt allows it
    r = LK.get_value_text(ld, _f10_atom(ld, "abc"), LK.CVT_ATOM, _F10_U)
    @test r !== nothing && r[1] == _F10_B && r[2] == 3
    # cvt replaces the CVT_* of flags: a string is no text of CVT_ATOM, though flags says CVT_ALL
    @test LK.get_value_text(ld, _f10_str(ld, "x"), LK.CVT_ATOM, LK.CVT_ALL | _F10_U) ===
        nothing
    r = LK.get_value_text(ld, _f10_str(ld, "hi"), LK.CVT_STRING, _F10_U)
    @test r !== nothing && r[1] == collect(codeunits("hi")) && r[2] == 2
    # an atom needs CVT_ATOM (flags 0 gave none)
    @test LK.get_value_text(
        ld, _f10_atom(ld, "abc"), LK.CVT_STRING, LK.CVT_ATOM | _F10_U
    ) === nothing
    # an integer as text: the bytes of its digits
    r = LK.get_value_text(ld, _f10_int(ld, 42), LK.CVT_INTEGER, _F10_U)
    @test r !== nothing && r[1] == collect(codeunits("42")) && r[2] == 2
    # UTF-8: the length is the byte count
    r = LK.get_value_text(ld, _f10_atom(ld, "é"), LK.CVT_ATOM, _F10_U)
    @test r !== nothing && r[1] == UInt8[0xc3, 0xa9] && r[2] == 2
    # no text, no answer
    @test LK.get_value_text(ld, _f10_var(ld), LK.CVT_ATOM, _F10_U) === nothing
    # neither REP_UTF8 nor REP_MB: the target is ISO Latin-1
    r = LK.get_value_text(ld, _f10_atom(ld, "é"), LK.CVT_ATOM, UInt32(0))
    @test r !== nothing && r[1] == UInt8[0xe9] && r[2] == 1
end

"The compound f10(7, abc, \"hi\", 2.5, _, g(1), [], [1]) and the big integer 2^64-1 as references."
function _f10_args(ld)
    g = _f10_cmp(ld, "g10", [t -> LK.PL_put_integer(ld, t, 1)])
    l = _f10_list(ld, [1])
    big = _f10_var(ld)
    @test LK.PL_put_uint64(ld, big, typemax(UInt64))
    t = _f10_cmp(
        ld, "f10",
        [
            t -> LK.PL_put_integer(ld, t, 7),
            t -> LK.PL_put_atom(ld, t, _f10a("abc")),
            t -> (LK.setSlotValue!(ld, t + 1, LK.mk_gnd(_F10, "hi")); true),
            t -> LK.PL_put_float(ld, t, 2.5),
            t -> LK.PL_put_variable(ld, t),
            t -> LK.PL_put_term(ld, t, g),
            t -> LK.PL_put_nil(ld, t),
            t -> LK.PL_put_term(ld, t, l)
        ]
    )
    return t, big
end

@testset "PL_get_arg_values (pl-fli.c:1756)" begin
    _, ld = _f10_engine()
    t, big = _f10_args(ld)
    # every kind of argument, flags: only the target
    v = LK.PL_get_arg_values(ld, t, 1, 8, _F10_U)
    @test v !== nothing && length(v) == 8
    @test v[1] == (LK.PL_INT64, 7, 0)
    @test v[2][1] == LK.PL_ATOM && _f10n(v[2][2]) == "abc" && v[2][3] == 0
    @test v[3] == (LK.PL_STRING, collect(codeunits("hi")), 2)               # a string is always read as text
    @test v[4] == (LK.PL_FLOAT, 2.5, 0)
    @test v[5] == (LK.PL_VARIABLE, nothing, 0)
    @test v[6][1] == LK.PL_TERM && _f10n(v[6][2][1]) == "g10" && v[6][2][2] == 1 &&
        v[6][3] == 0
    @test v[7][1] == LK.PL_NIL && _f10n(v[7][2]) == "[]" && v[7][3] == 0
    @test v[8][1] == LK.PL_LIST_PAIR && _f10n(v[8][2][1]) == "[|]" && v[8][2][2] == 2 &&
        v[8][3] == 0
    # CVT_ATOM: the atom is read as text; the integer is not (CVT_INTEGER absent)
    v = LK.PL_get_arg_values(ld, t, 2, 1, LK.CVT_ATOM | _F10_U)
    @test v == [(LK.PL_ATOM, _F10_B, 3)]
    @test LK.PL_get_arg_values(ld, t, 1, 1, LK.CVT_ATOM | _F10_U) == [(LK.PL_INT64, 7, 0)]
    # CVT_FLOAT: a small integer is a double, a float stays one
    v = LK.PL_get_arg_values(ld, t, 1, 4, LK.CVT_FLOAT | _F10_U)
    @test v !== nothing && v[1] == (LK.PL_INT64, 7.0, 0) && v[4] == (LK.PL_FLOAT, 2.5, 0)
    # a slice: from and count
    v = LK.PL_get_arg_values(ld, t, 4, 2, _F10_U)
    @test v == [(LK.PL_FLOAT, 2.5, 0), (LK.PL_VARIABLE, nothing, 0)]
    @test LK.PL_get_arg_values(ld, t, 8, 1, _F10_U)[1][1] == LK.PL_LIST_PAIR       # the last argument
    # count 0: the empty vector, also one past the last argument
    @test LK.PL_get_arg_values(ld, t, 1, 0, _F10_U) == []
    @test LK.PL_get_arg_values(ld, t, 9, 0, _F10_U) == []
    # out of range: nothing (from 0, from past arity+1, too many, a negative count)
    @test LK.PL_get_arg_values(ld, t, 0, 1, _F10_U) === nothing
    @test LK.PL_get_arg_values(ld, t, 9, 1, _F10_U) === nothing
    @test LK.PL_get_arg_values(ld, t, 10, 0, _F10_U) === nothing
    @test LK.PL_get_arg_values(ld, t, 2, 8, _F10_U) === nothing
    @test LK.PL_get_arg_values(ld, t, 1, -1, _F10_U) === nothing
    @test LK.PL_exception(ld, 0) == 0
    # the big integer is no int64: no CVT flag, refused; CVT_INTEGER reads its digits; CVT_FLOAT a double
    b = _f10_cmp(ld, "b10", [t -> LK.PL_put_term(ld, t, big)])
    @test LK.PL_get_arg_values(ld, b, 1, 1, _F10_U) === nothing
    @test LK.PL_exception(ld, 0) == 0
    v = LK.PL_get_arg_values(ld, b, 1, 1, LK.CVT_INTEGER | _F10_U)
    @test v == [(LK.PL_INTEGER, collect(codeunits("18446744073709551615")), 20)]
    v = LK.PL_get_arg_values(ld, b, 1, 1, LK.CVT_FLOAT | _F10_U)
    @test v == [(LK.PL_INTEGER, 1.8446744073709552e19, 0)]
    # CVT_EXCEPTION: the refusal raises an error (the big integer I: representation_error(int64_t(I)))
    @test LK.PL_get_arg_values(ld, b, 1, 1, LK.CVT_EXCEPTION | _F10_U) === nothing
    @test LK.PL_exception(ld, 0) != 0
    f10 = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, LK.PL_exception(ld, 0), f10) &&
        LK._PL_get_arg(ld, 1, f10, f10 + 1)
    @test lk_culprit_text(ld, f10 + 1) == "int64_t(18446744073709551615)"      # pl-error.c int_range_error: the term itself
    LK.PL_clear_exception(ld)
    # not a compound: nothing, and an exception only with CVT_EXCEPTION
    for x in (_f10_atom(ld, "f10"), _f10_int(ld, 1), _f10_var(ld), _f10_str(ld, "f10"))
        @test LK.PL_get_arg_values(ld, x, 1, 0, _F10_U) === nothing
        @test LK.PL_exception(ld, 0) == 0
    end
    @test LK.PL_get_arg_values(
        ld, _f10_atom(ld, "f10"), 1, 0, LK.CVT_EXCEPTION | _F10_U
    ) === nothing
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # no REP_ flag: the target is ISO Latin-1 (pl-text.c PL_mb_text), which "hi" fits
    @test LK.PL_get_arg_values(ld, t, 3, 1, UInt32(0)) ==
        [(LK.PL_STRING, collect(codeunits("hi")), 2)]
    # a failed read, and a good one, leave no term reference behind
    before = LK.PL_new_term_ref(ld)
    LK.PL_get_arg_values(ld, b, 1, 1, _F10_U)
    @test LK.PL_get_arg_values(ld, t, 1, 8, _F10_U) !== nothing
    @test LK.PL_new_term_ref(ld) == before + 1
end

@testset "PL_get_list_slice (pl-fli.c:1894)" begin
    _, ld = _f10_engine()
    got = Int[]
    ns = Int[]
    collect_cb(elem, n) = (push!(got, LK.PL_get_integer(ld, elem)); push!(ns, n); true)
    stop_at_1(elem, n) = (push!(got, LK.PL_get_integer(ld, elem)); n < 1)
    function run(l, start, len, f=collect_cb, flags=UInt32(0))
        empty!(got)
        empty!(ns)
        return LK.PL_get_list_slice(ld, l, start, len, f, flags)
    end
    l = _f10_list(ld, [1, 2, 3])
    @test run(l, 0, -1) == (true, 3) && got == [1, 2, 3] && ns == [0, 1, 2]
    @test run(l, 1, -1) == (true, 2) && got == [2, 3] && ns == [0, 1]
    @test run(l, 1, 1) == (true, 1) && got == [2]
    @test run(l, 0, 2) == (true, 2) && got == [1, 2]
    @test run(l, 0, 0) == (true, 0) && isempty(got)
    @test run(l, 0, 3) == (true, 3) && got == [1, 2, 3]
    # a window beyond the end: false, the cells that exist are passed
    @test run(l, 0, 5) == (false, 3) && got == [1, 2, 3]
    @test run(l, 2, 5) == (false, 1) && got == [3]
    # the start at the end of the list, and past it
    @test run(l, 3, -1) == (true, 0) && isempty(got)
    @test run(l, 4, -1) == (false, 0) && isempty(got)
    @test run(l, -1, -1) == (false, 0) && isempty(got)                      # a negative start is huge
    # the callback stops the walk
    @test run(l, 0, -1, stop_at_1) == (false, 1) && got == [1, 2]
    # the empty list
    e = _f10_nil(ld)
    @test run(e, 0, -1) == (true, 0)
    @test run(e, 1, -1) == (false, 0)
    @test run(e, 0, 1) == (false, 0)
    # no list: false, no exception without CVT_EXCEPTION
    @test run(_f10_atom(ld, "a"), 0, -1) == (false, 0)
    @test run(_f10_int(ld, 1), 0, -1) == (false, 0)
    @test run(_f10_var(ld), 0, -1) == (false, 0)
    @test LK.PL_exception(ld, 0) == 0
    # a partial list [1|_] and [1|a]: the cell passed, then false
    p = _f10_var(ld)
    h = _f10_int(ld, 1)
    @test LK.PL_cons_list(ld, p, h, _f10_var(ld))
    @test run(p, 0, -1) == (false, 1) && got == [1]
    @test LK.PL_exception(ld, 0) == 0
    @test run(p, 0, -1, collect_cb, LK.CVT_EXCEPTION) == (false, 1)
    @test LK.PL_exception(ld, 0) != 0                                       # instantiation_error
    LK.PL_clear_exception(ld)
    q = _f10_var(ld)
    @test LK.PL_cons_list(ld, q, _f10_int(ld, 1), _f10_atom(ld, "a"))
    @test run(q, 0, -1, collect_cb, LK.CVT_EXCEPTION) == (false, 1)
    @test LK.PL_exception(ld, 0) != 0                                       # type_error(list, _)
    LK.PL_clear_exception(ld)
    @test run(_f10_atom(ld, "a"), 0, -1, collect_cb, LK.CVT_EXCEPTION) == (false, 0)
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # a cyclic list [1|L]: the walk stops after SLICE_CYCLE_CHECK + 1 cells, false (a type error with CVT_EXCEPTION)
    tl = _f10_var(ld)
    c = _f10_var(ld)
    @test LK.PL_cons_list(ld, c, _f10_int(ld, 1), tl)
    @test LK.PL_unify(ld, tl, c)
    r = run(c, 0, -1)
    @test r == (false, LK.SLICE_CYCLE_CHECK + 1)
    @test run(c, 0, 5) == (true, 5)                                         # a window inside the cycle is no error
    @test run(c, 0, -1, collect_cb, LK.CVT_EXCEPTION) == (false, LK.SLICE_CYCLE_CHECK + 1)
    @test LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # no term reference is left behind
    before = LK.PL_new_term_ref(ld)
    run(l, 0, -1)
    @test LK.PL_new_term_ref(ld) == before + 1
end

@testset "PL_atom_mbchars (pl-fli.c:2075)" begin
    _, ld = _f10_engine()
    r = LK.PL_atom_mbchars(ld, _f10a("abc"), _F10_U)
    @test r !== nothing && r[1] == 3 && r[2] == _F10_B
    r = LK.PL_atom_mbchars(ld, _f10a("é"), _F10_U)
    @test r !== nothing && r[1] == 2 && r[2] == UInt8[0xc3, 0xa9]           # the length is the byte count
    r = LK.PL_atom_mbchars(ld, _f10a(""), _F10_U)
    @test r !== nothing && r[1] == 0 && isempty(r[2])
    # no REP_ flag: ISO Latin-1 (pl-fli.c:2091, PL_mb_text); U+0100 does not fit, and without CVT_EXCEPTION no error
    r = LK.PL_atom_mbchars(ld, _f10a("é"), UInt32(0))
    @test r !== nothing && r[1] == 1 && r[2] == UInt8[0xe9]
    @test LK.PL_atom_mbchars(ld, _f10a("\u100"), UInt32(0)) === nothing
    @test LK.PL_exception(ld, 0) == 0
    # the atom of `[]` is no text atom: nothing; an error raised only under CVT_EXCEPTION
    nl = _f10_nil(ld)
    na = LK.PL_get_atom(ld, nl)
    if na !== nothing
        @test LK.PL_atom_mbchars(ld, na, _F10_U) === nothing
        @test LK.PL_exception(ld, 0) == 0
        @test LK.PL_atom_mbchars(ld, na, LK.CVT_EXCEPTION | _F10_U) === nothing
        @test LK.PL_exception(ld, 0) != 0                                   # type_error(atom, [])
        LK.PL_clear_exception(ld)
    end
end

@testset "PL_atom_chars, PL_atom_nchars, PL_atom_wchars (pl-fli.c)" begin
    _, ld = _f10_engine()
    a = _f10a("abc")
    @test LK.PL_atom_chars(ld, a) == UInt8[_F10_B; 0x00]             # `return stringAtom(a)`: the 0-terminated C string
    r = LK.PL_atom_nchars(ld, a)
    @test r !== nothing && r[1] == 3 && r[2][1:3] == _F10_B
    r = LK.PL_atom_wchars(ld, a)
    @test r !== nothing && r[1] == 3 && r[2] == UInt32[97, 98, 99]
    @test r[2] isa Vector{UInt32}
    # the empty atom
    e = _f10a("")
    r = LK.PL_atom_nchars(ld, e)
    @test r !== nothing && r[1] == 0
    r = LK.PL_atom_wchars(ld, e)
    @test r !== nothing && r[1] == 0 && isempty(r[2])
    # an ISO Latin-1 character: one wide character, its `char` converted to a wchar_t
    r = LK.PL_atom_wchars(ld, _f10a("é"))
    @test r !== nothing && r[1] == 1 && r[2] == UInt32[(0xe9 % Cchar) % UInt32]
    # a character above Latin-1 (a wide text atom): no narrow text, one wide character
    w = _f10a("α")
    @test LK.PL_atom_nchars(ld, w) === nothing
    r = LK.PL_atom_wchars(ld, w)
    @test r !== nothing && r[1] == 1 && r[2] == UInt32[0x03b1]
    r = LK.PL_atom_wchars(ld, _f10a("aα"))
    @test r !== nothing && r[1] == 2 && r[2] == UInt32[0x61, 0x03b1]
end

@testset "PL_new_functor_sz, PL_new_functor, PL_functor_name, PL_functor_arity_sz (pl-fli.c)" begin
    _, ld = _f10_engine()
    a = _f10a("f10new")
    aw = LK._atom_word!(ld, a)
    @test LK.isCurrentFunctor(ld.functors, aw, 5) == 0                      # not yet a functor
    f = LK.PL_new_functor_sz(ld, a, 5)
    @test f == LK.lookupFunctorDef(ld.functors, aw, 5)
    @test LK.isCurrentFunctor(ld.functors, aw, 5) != 0                      # entered in the table
    @test LK.isCurrentFunctor(ld.functors, aw, 4) == 0                      # only that arity
    @test LK.PL_functor_name(ld, f) === a
    @test LK.PL_functor_arity_sz(ld, f) == 5
    # the int arity
    g = LK.PL_new_functor(ld, a, 3)
    @test g == LK.lookupFunctorDef(ld.functors, aw, 3)
    @test LK.isCurrentFunctor(ld.functors, aw, 3) != 0
    @test LK.PL_functor_arity_sz(ld, g) == 3
    # arity 0 is a functor (the table has name/0)
    z = LK.PL_new_functor_sz(ld, _f10a("f10zero"), 0)
    @test LK.PL_functor_arity_sz(ld, z) == 0
    @test _f10n(LK.PL_functor_name(ld, z)) == "f10zero"
    z0 = LK.PL_new_functor(ld, _f10a("f10z0"), 0)                   # arity 0 is no fatal error
    @test LK.PL_functor_arity_sz(ld, z0) == 0
    # the functor names what PL_get_functor reads back from a compound made of its table word
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_functor(ld, t, LK.lookupFunctorDef(ld.functors, aw, 5))
    r = LK.PL_get_functor(ld, t)
    @test r !== nothing && r[2] == 5 && _f10n(r[1]) == "f10new"
    # a negative int arity is a fatal error (the last row: the process end empties the stacks)
    @test fatal_text(() -> LK.PL_new_functor(ld, a, -1), ld) == "Arity out of range: -1"
end

@testset "PL_term_type (pl-fli.c)" begin
    _, ld = _f10_engine()
    @test LK.PL_term_type(ld, _f10_var(ld)) == LK.PL_VARIABLE
    @test LK.PL_term_type(ld, _f10_int(ld, 5)) == LK.PL_INTEGER
    @test LK.PL_term_type(ld, _f10_int(ld, -5)) == LK.PL_INTEGER
    big = _f10_var(ld)
    @test LK.PL_put_uint64(ld, big, typemax(UInt64))                        # a big integer: still an integer
    @test LK.PL_term_type(ld, big) == LK.PL_INTEGER
    f = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_float(ld, f, 2.5)
    @test LK.PL_term_type(ld, f) == LK.PL_FLOAT
    @test LK.PL_term_type(ld, _f10_str(ld, "s")) == LK.PL_STRING
    @test LK.PL_term_type(ld, _f10_atom(ld, "abc")) == LK.PL_ATOM
    @test LK.PL_term_type(ld, _f10_atom(ld, "")) == LK.PL_ATOM
    @test LK.PL_term_type(ld, _f10_nil(ld)) == LK.PL_NIL
    @test LK.PL_term_type(ld, _f10_list(ld, [1, 2])) == LK.PL_LIST_PAIR
    c = _f10_cmp(ld, "g10", [t -> LK.PL_put_integer(ld, t, 1)])
    @test LK.PL_term_type(ld, c) == LK.PL_TERM
    # a bound variable reads as what it is bound to
    v = _f10_var(ld)
    @test LK.PL_unify_integer(ld, v, 3)
    @test LK.PL_term_type(ld, v) == LK.PL_INTEGER
    # PL_term_type agrees with the type PL_get_arg_values reads off the same cell
    k, _ = _f10_args(ld)
    vals = LK.PL_get_arg_values(ld, k, 1, 8, _F10_U)
    a = LK.PL_new_term_refs(ld, 1)
    for i in 1:8
        @test LK.PL_get_arg_sz(ld, i, k, a)
        ty = LK.PL_term_type(ld, a)
        @test ty == (vals[i][1] == LK.PL_INT64 ? LK.PL_INTEGER : vals[i][1])
    end
end
