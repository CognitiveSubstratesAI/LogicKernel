# ORIGINAL: white-box rows of `'$btree_avl_put'/4` and `'$btree_avl_get'/3` (src/pl-btree.jl, pl-btree.c at af9e2e7e, 11.1.0) on an unbooted
# database. Upstream's own rows are the units assoc_put and assoc_get of tests/library/test_assoc.pl. EXPECTED VALUES: the trees of bt1 are
# what the Prolog definition of put_assoc/4 answers in swipl 10.1.20 (24 Dec 2026), which the C must agree with; the others follow from the C text
# (cited per testset), as 10.1.20 has neither predicate.
# test/core_lang/test_sync1110_btree.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/S13TGTA.py.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the walk rides the term layer: src/pl-btree.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A fresh engine without a boot: `(ld, ctx)` with the foreign frame open."
function _bt_engine()
    gd = LK.setupProlog(_BT)
    ld = LK.PL_local_data{_BT}(gd)
    LK.PL_open_foreign_frame(ld)
    return ld, LK.foreign_context{_BT}(LK.FRG_FIRST_CALL, UInt(0), nothing)
end

"A new term reference holding `x`: an atom, an integer, or (nothing) an unbound variable."
function _bt_put(ld, x::Union{Symbol, Int, Float64, Nothing})
    t = LK.PL_new_term_refs(ld, 1)
    if x isa Symbol
        @test LK.PL_put_atom(ld, t, LK.mk_sym(_BT, x))
    elseif x isa Int
        @test LK.PL_put_integer(ld, t, x)
    elseif x isa Float64
        @test LK.PL_put_float(ld, t, x)
    else
        @test LK.PL_put_variable(ld, t)
    end
    return t
end

"A new term reference holding `name(args...)`, the arguments term references."
function _bt_node(ld, name::Symbol, args::Int...)
    n = length(args)
    a = LK.PL_new_term_refs(ld, n)
    for (i, r) in enumerate(args)
        @test LK.PL_put_term(ld, a + i - 1, r)
    end
    fd = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, LK.mk_sym(_BT, name)), n)
    h = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_cons_functor_v(ld, h, fd, a)
    return h
end

"`t(K, V, B, L, R)` with an integer key and value, an atom as balance."
_bt_t(ld, k::Int, v::Int, b::Symbol, l::Int, r::Int) =
    _bt_node(ld, :t, _bt_put(ld, k), _bt_put(ld, v), _bt_put(ld, b), l, r)

"The text of the term the reference `t` holds, as `write/1` shows it (a variable is `_`)."
function _bt_show(ld, t::Int)::String
    LK.PL_is_variable(ld, t) && return "_"
    a = LK.PL_get_atom(ld, t)
    a === nothing || return String(lk_name(a))
    i = LK.PL_get_integer(ld, t)
    i === nothing || return string(i)
    na = LK.PL_get_name_arity(ld, t)
    na === nothing && return "?"
    args = String[]
    for i in 1:na[2]
        x = LK.PL_new_term_refs(ld, 1)
        @test LK._PL_get_arg(ld, i, t, x)
        push!(args, _bt_show(ld, x))
    end
    return String(lk_name(na[1])) * "(" * join(args, ",") * ")"
end

"Call `\$btree_avl_put(K, T0, V, T)` on term references: `(succeeded, the reference of T)`."
function _bt_avl_put(ld, ctx, k::Int, t0::Int, v::Int, out::Int=_bt_put(ld, nothing))
    a = LK.PL_new_term_refs(ld, 4)
    for (i, r) in enumerate((k, t0, v, out))
        @test LK.PL_put_term(ld, a + i - 1, r)
    end
    return LK.pl_btree_avl_put4_va(ld, a, 4, ctx) == LK.FTRUE, a + 3
end

"Call `\$btree_avl_get(K, T, V)` on term references: `(succeeded, the reference of V)`."
function _bt_avl_get(ld, ctx, k::Int, t::Int, v::Int=_bt_put(ld, nothing))
    a = LK.PL_new_term_refs(ld, 3)
    for (i, r) in enumerate((k, t, v))
        @test LK.PL_put_term(ld, a + i - 1, r)
    end
    return LK.pl_btree_avl_get3_va(ld, a, 3, ctx) == LK.FTRUE, a + 2
end

"The pending exception's formal as `(name, first argument text)`, and clear the exception."
function _bt_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    ex == 0 && return "", ""
    f = LK.PL_new_term_refs(ld, 2)
    @test LK._PL_get_arg(ld, 1, ex, f)                      # error(Formal, _)
    na = LK.PL_get_name_arity(ld, f)
    @test na !== nothing
    a1 = ""
    if na[2] >= 1 && LK._PL_get_arg(ld, 1, f, f + 1)
        a1 = _bt_show(ld, f + 1)
    end
    LK.PL_clear_exception(ld)
    return String(lk_name(na[1])), a1
end

# the keys inserted in this order into the empty tree, the i-th with value i; swipl 10.1.20's tree (put_assoc/4 in Prolog)
const _BT_ROWS = [
    ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
        "t(4,4,>,t(2,2,-,t(1,1,-,t,t),t(3,3,-,t,t)),t(8,8,-,t(6,6,-,t(5,5,-,t,t),t(7,7,-,t,t)),t(9,9,>,t,t(10,10,-,t,t))))"
    ),
    ([10, 9, 8, 7, 6, 5, 4, 3, 2, 1],
        "t(7,4,<,t(3,8,-,t(2,9,<,t(1,10,-,t,t),t),t(5,6,-,t(4,7,-,t,t),t(6,5,-,t,t))),t(9,2,-,t(8,3,-,t,t),t(10,1,-,t,t)))"
    ),
    ([3, 1, 2], "t(2,3,-,t(1,2,-,t,t),t(3,1,-,t,t))"),
    ([1, 3, 2], "t(2,3,-,t(1,1,-,t,t),t(3,2,-,t,t))"),
    ([5, 2, 8, 1, 3, 4],
        "t(3,5,-,t(2,2,<,t(1,4,-,t,t),t),t(5,1,-,t(4,6,-,t,t),t(8,3,-,t,t)))"),
    ([5, 2, 8, 1, 4, 3],
        "t(4,5,-,t(2,2,-,t(1,4,-,t,t),t(3,6,-,t,t)),t(5,1,>,t,t(8,3,-,t,t)))"),
    ([5, 2, 8, 6, 9, 7],
        "t(6,4,-,t(5,1,<,t(2,2,-,t,t),t),t(8,3,-,t(7,6,-,t,t),t(9,5,-,t,t)))"),
    ([5, 2, 8, 7, 9, 6],
        "t(7,4,-,t(5,1,-,t(2,2,-,t,t),t(6,6,-,t,t)),t(8,3,>,t,t(9,5,-,t,t)))"),
    ([13, 4, 17, 1, 8, 20, 15, 6, 10, 2, 19, 11, 3, 16, 9, 7, 12, 5, 14, 18],
        "t(13,1,<,t(8,5,-,t(4,2,-,t(2,10,-,t(1,4,-,t,t),t(3,13,-,t,t)),t(6,8,-,t(5,18,-,t,t),t(7,16,-,t,t))),t(10,9,>,t(9,15,-,t,t),t(11,12,>,t,t(12,17,-,t,t)))),t(17,3,-,t(15,7,-,t(14,19,-,t,t),t(16,14,-,t,t)),t(19,11,-,t(18,20,-,t,t),t(20,6,-,t,t))))"
    ),
    ([2, 1, 3, 1, 3, 2], "t(2,6,-,t(1,4,-,t,t),t(3,5,-,t,t))")   # replaced values
]

@testset "bt1 \$btree_avl_put/4: the trees of put_assoc/4's Prolog definition; the old tree is left as it was" begin
    for (keys, want) in _BT_ROWS
        ld, ctx = _bt_engine()
        t = _bt_put(ld, :t)
        for (i, k) in enumerate(keys)
            old = _bt_show(ld, t)
            ok, t2 = _bt_avl_put(ld, ctx, _bt_put(ld, k), t, _bt_put(ld, i))
            @test ok
            @test _bt_show(ld, t) == old
            t = t2
        end
        @test _bt_show(ld, t) == want
        # every key is found with its last value
        for k in unique(keys)
            ok, v = _bt_avl_get(ld, ctx, _bt_put(ld, k), t)
            @test ok && _bt_show(ld, v) == string(findlast(==(k), keys))
        end
        @test !_bt_avl_get(ld, ctx, _bt_put(ld, 0), t)[1]
        @test !_bt_avl_get(ld, ctx, _bt_put(ld, 99), t)[1]
    end
end

# pl-btree.c:130-147: *t is no t/5; :176-222: the balances
@testset "bt2 \$btree_avl_put/4 fails on what is not an AVL tree and leaves the stack's top" begin
    ld, ctx = _bt_engine()
    e = _bt_put(ld, :t)
    one = _bt_put(ld, 1)
    refused(k, t0) = begin
        a = LK.PL_new_term_refs(ld, 4)
        for (i, r) in enumerate((_bt_put(ld, k), t0, one, _bt_put(ld, nothing)))
            @test LK.PL_put_term(ld, a + i - 1, r)
        end
        top = ld.gTop
        rc = LK.pl_btree_avl_put4_va(ld, a, 4, ctx)
        @test LK.PL_exception(ld, 0) == 0
        rc == LK.FFALSE && ld.gTop == top
    end
    @test refused(0, _bt_put(ld, :foo))
    @test refused(0, _bt_put(ld, nothing))
    @test refused(0, _bt_put(ld, 7))
    @test refused(0, _bt_node(ld, :t, one, one, _bt_put(ld, :-), e))         # t/4
    @test refused(0, _bt_node(ld, :u, one, one, _bt_put(ld, :-), e, e))      # u/5
    @test refused(0, _bt_t(ld, 5, 1, :-, _bt_put(ld, :x), e))                # below the root
    @test refused(0, _bt_t(ld, 5, 1, :nobal, e, e))
    @test refused(0, _bt_node(ld, :t, _bt_put(ld, 5), one, _bt_put(ld, nothing), e, e))
    # a rotation at 5 whose child did not get deeper on either side: 9 is a new leaf with `-` under a `>`
    @test refused(9, _bt_t(ld, 5, 1, :>, e, e))
    @test refused(0, _bt_t(ld, 5, 1, :<, e, e))
    # the bad balance does not matter where the depth did not change: key 5 is replaced
    ok, t = _bt_avl_put(
        ld, ctx, _bt_put(ld, 5), _bt_t(ld, 5, 1, :nobal, e, e), _bt_put(ld, 2)
    )
    @test ok && _bt_show(ld, t) == "t(5,2,nobal,t,t)"
end

# pl-btree.c:103: only with occurs_check = false
@testset "bt3 \$btree_avl_put/4 fails with the flag occurs_check" begin
    ld, ctx = _bt_engine()
    for (flag, want) in (
        (LK.OCCURS_CHECK_TRUE, false), (LK.OCCURS_CHECK_ERROR, false),
        (LK.OCCURS_CHECK_FALSE, true)
    )
        ld.prolog_flag_occurs_check = flag
        ok, _ = _bt_avl_put(ld, ctx, _bt_put(ld, 1), _bt_put(ld, :t), _bt_put(ld, 1))
        @test ok == want
    end
end

# pl-btree.c:55, :134: a node at depth AVL_MAX_DEPTH (128) is refused, the empty tree there is not
@testset "bt4 \$btree_avl_put/4: a path of 128 nodes is walked, one of 129 is not" begin
    for (n, want) in ((128, true), (129, false))
        ld, ctx = _bt_engine()
        e = _bt_put(ld, :t)
        t = e
        for k in n:-1:1
            t = _bt_t(ld, k, k, :-, e, t)
        end
        ok, _ = _bt_avl_put(ld, ctx, _bt_put(ld, n + 1), t, _bt_put(ld, 0))
        @test ok == want
        ok, v = _bt_avl_get(ld, ctx, _bt_put(ld, n), t)     # the look-up has no limit
        @test ok && _bt_show(ld, v) == string(n)
    end
end

# pl-btree.c:226-241: bArgVar of key and value, the output unified when it is bound
@testset "bt5 \$btree_avl_put/4: an unbound value is the caller's, a bound output is unified, undone by a rewind" begin
    ld, ctx = _bt_engine()
    e = _bt_put(ld, :t)
    v = _bt_put(ld, nothing)
    k = _bt_put(ld, nothing)
    fid = LK.PL_open_foreign_frame(ld)
    ok, t = _bt_avl_put(ld, ctx, k, e, v)
    @test ok && _bt_show(ld, t) == "t(_,_,-,t,t)"
    @test LK.PL_unify_integer(ld, v, 42) && LK.PL_unify_atom(ld, k, LK.mk_sym(_BT, :kk))
    @test _bt_show(ld, t) == "t(kk,42,-,t,t)"
    LK.PL_rewind_foreign_frame(ld, fid)
    @test LK.PL_is_variable(ld, v) && LK.PL_is_variable(ld, k)
    LK.PL_close_foreign_frame(ld, fid)

    # an unbound value of a node on the path stays the same variable in the copy of the node (linkValI)
    old = _bt_node(ld, :t, _bt_put(ld, 1), v, _bt_put(ld, :-), e, e)
    ok, t = _bt_avl_put(ld, ctx, _bt_put(ld, 2), old, _bt_put(ld, 2))
    @test ok && LK.PL_unify_integer(ld, v, 7)
    @test _bt_show(ld, t) == "t(1,7,>,t,t(2,2,-,t,t))"

    # the same where the variable is the node's own argument cell, not a reference to another cell (linkValI)
    own = _bt_put(ld, nothing)
    @test LK.PL_unify_functor(ld, own, LK.mk_sym(_BT, :t), 5)
    arg(i, x) = (r=_bt_put(ld, nothing); @test LK._PL_get_arg(ld, i, x, r); r)
    for (i, x) in ((1, 1), (3, :-), (4, :t), (5, :t))
        @test if x isa Int
            LK.PL_unify_integer(ld, arg(i, own), x)
        else
            LK.PL_unify_atom(ld, arg(i, own), LK.mk_sym(_BT, x))
        end
    end
    ok, t = _bt_avl_put(ld, ctx, _bt_put(ld, 2), own, _bt_put(ld, 2))
    @test ok && LK.PL_unify_integer(ld, arg(2, t), 7)
    @test _bt_show(ld, own) == "t(1,7,-,t,t)" &&
        _bt_show(ld, t) == "t(1,7,>,t,t(2,2,-,t,t))"

    t0 = _bt_t(ld, 1, 1, :-, e, e)
    two = _bt_put(ld, 2)
    want = _bt_t(ld, 1, 1, :>, e, _bt_t(ld, 2, 2, :-, e, e))
    @test _bt_avl_put(ld, ctx, two, t0, two, want)[1]
    @test !_bt_avl_put(ld, ctx, two, t0, _bt_put(ld, 3), want)[1]
    @test !_bt_avl_put(ld, ctx, two, t0, two, e)[1]
end

# pl-btree.c:264-272: the empty tree fails, a term without five arguments is a type error
@testset "bt6 \$btree_avl_get/3: the errors and the end of a path" begin
    ld, ctx = _bt_engine()
    e = _bt_put(ld, :t)
    one = _bt_put(ld, 1)
    @test !_bt_avl_get(ld, ctx, one, e)[1]
    @test LK.PL_exception(ld, 0) == 0
    for bad in (_bt_put(ld, :foo), _bt_put(ld, 42), _bt_node(ld, :t, one, one, one, e))
        @test !_bt_avl_get(ld, ctx, one, bad)[1]
        @test _bt_formal(ld) == ("type_error", "btree")
    end
    @test !_bt_avl_get(ld, ctx, one, _bt_put(ld, nothing))[1]
    @test _bt_formal(ld)[1] == "instantiation_error"
    # a node is a term with the functor of the root: another one ends the path without an error
    odd = _bt_node(ld, :f, one, one, _bt_put(ld, :-), e, e)
    root = _bt_t(ld, 5, 50, :-, odd, _bt_put(ld, nothing))
    @test !_bt_avl_get(ld, ctx, one, root)[1]
    @test !_bt_avl_get(ld, ctx, _bt_put(ld, 9), root)[1]
    @test LK.PL_exception(ld, 0) == 0
    # any functor with five arguments or more may be the root (:270)
    six = _bt_node(ld, :g, one, _bt_put(ld, :found), one, e, e, one)
    ok, v = _bt_avl_get(ld, ctx, one, six)
    @test ok && _bt_show(ld, v) == "found"
end

# pl-btree.c:283-296: small integers are compared here, everything else by the standard order (1.0 before 1; numbers before atoms)
@testset "bt7 \$btree_avl_get/3: keys of other types, a bound value" begin
    ld, ctx = _bt_engine()
    e = _bt_put(ld, :t)
    m = _bt_node(ld, :t, _bt_put(ld, :m), _bt_put(ld, :mv), _bt_put(ld, :-), e, e)
    f = _bt_node(ld, :t, _bt_put(ld, 1.0), _bt_put(ld, :fv), _bt_put(ld, :-), e, e)
    root = _bt_node(ld, :t, _bt_put(ld, 1), _bt_put(ld, :iv), _bt_put(ld, :-), f, m)
    for (k, want) in ((1, "iv"), (1.0, "fv"), (:m, "mv"))
        ok, v = _bt_avl_get(ld, ctx, _bt_put(ld, k), root)
        @test ok && _bt_show(ld, v) == want
    end
    for k in (0, 2, 0.5, :a, :z, nothing)
        @test !_bt_avl_get(ld, ctx, _bt_put(ld, k), root)[1]
    end
    @test _bt_avl_get(ld, ctx, _bt_put(ld, 1), root, _bt_put(ld, :iv))[1]
    @test !_bt_avl_get(ld, ctx, _bt_put(ld, 1), root, _bt_put(ld, :other))[1]
end
