# ORIGINAL: white-box rows of `'$btree_find_node'/5` (src/pl-btree.jl, pl-btree.c at the pin 18168e62) on an unbooted database — no
# swipl-devel counterpart in this file: the predicate is UNREGISTERED here (the boot-image pin step adds the PL_extension row), so the
# rows call the `_va` function directly. The installed swipl 10.1.20 has it as a system predicate: its answers for every row below were
# probed on 2026-12-09 (`'$btree_find_node'(K, Tree, Pos, N, A)` over the same trees) and agree with pl-btree.c's loop (comment per row),
# never from this kernel's own output; the one row without a swipl answer is marked DIVERGES.
# test/core_lang/test_btree_leftrows17.jl
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
# Mutation-tested by tools/mutants/LEFTROWS17.py.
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

"A new term reference holding the atom `s`."
function _bt_atom(ld, s::Symbol)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_atom(ld, t, LK.mk_sym(_BT, s))
    return t
end

"A new term reference holding the integer `i`."
function _bt_int(ld, i::Int)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_integer(ld, t, i)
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

"`x(K, L, R)` with the key the integer `k`."
_bt_x(ld, k::Int, l::Int, r::Int) = _bt_node(ld, :x, _bt_int(ld, k), l, r)

"The tree x(5, x(2, e, x(3, e, e)), x(8, e, e)): the second row of each lookup below is read off it by hand."
function _bt_tree(ld)
    e = _bt_atom(ld, :e)
    leaf(k) = _bt_x(ld, k, e, e)
    return _bt_x(ld, 5, _bt_x(ld, 2, e, leaf(3)), leaf(8)), e
end

"The five argument references of a call: key `k` (a term reference), `tree`, the position integer, and two unbound answers."
function _bt_args(ld, k::Int, tree::Int, pos::Union{Int, Symbol})
    a = LK.PL_new_term_refs(ld, 5)
    @test LK.PL_put_term(ld, a, k)
    @test LK.PL_put_term(ld, a + 1, tree)
    if pos isa Int
        @test LK.PL_put_integer(ld, a + 2, pos)
    else
        @test LK.PL_put_atom(ld, a + 2, LK.mk_sym(_BT, pos))
    end
    @test LK.PL_put_variable(ld, a + 3)
    @test LK.PL_put_variable(ld, a + 4)
    return a
end

"Packed positions: `256*256*KeyPos + 256*LeftPos + RightPos` (pl-btree.c)."
_bt_pos(kp, lp, rp) = 256 * 256 * kp + 256 * lp + rp

"The text of the atom the reference `t` holds (`nothing` when it is no atom)."
function _bt_text(ld, t)
    a = LK.PL_get_atom(ld, t)
    return a === nothing ? nothing : String(lk_name(a))
end

"The integer key of the node (its first argument) the reference `t` holds."
function _bt_key(ld, t)
    k = LK.PL_new_term_refs(ld, 1)
    @test LK._PL_get_arg(ld, 1, t, k)
    return LK.PL_get_integer(ld, k)
end

"The pending exception's formal as `(name, first argument text)`, and clear the exception."
function _bt_formal(ld)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    f = LK.PL_new_term_refs(ld, 2)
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

const _BT_POS = _bt_pos(1, 2, 3)

@testset "pl-btree.c \$btree_find_node/5" begin
    @testset "found: the key of a node is the key" begin
        ld, ctx = _bt_engine()
        tree, _ = _bt_tree(ld)
        # key 5 is the root's: `d == CMP_EQUAL`, Node = the root, Arg = `=`
        a = _bt_args(ld, _bt_int(ld, 5), tree, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 5
        @test _bt_text(ld, a + 4) == "="
        # key 3: 3 < 5 left, 3 > 2 right: Node = x(3, e, e), Arg `=` (two descents, each into a node of the same functor)
        a = _bt_args(ld, _bt_int(ld, 3), tree, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 3
        @test _bt_text(ld, a + 4) == "="
        # key 8: 8 > 5, right: the node x(8, e, e)
        a = _bt_args(ld, _bt_int(ld, 8), tree, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 8
        @test _bt_text(ld, a + 4) == "="
    end

    @testset "not found: the place of a new node" begin
        ld, ctx = _bt_engine()
        tree, _ = _bt_tree(ld)
        # key 1: 1 < 5, left x(2, ..); 1 < 2, its left argument is the atom e (no term): Node = x(2, ..), Arg `<` (ATOM_smaller)
        a = _bt_args(ld, _bt_int(ld, 1), tree, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 2
        @test _bt_text(ld, a + 4) == "<"
        # key 9: 9 > 5, right x(8, ..); 9 > 8, right is e: Node = x(8, ..), Arg `>` (ATOM_larger)
        a = _bt_args(ld, _bt_int(ld, 9), tree, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 8
        @test _bt_text(ld, a + 4) == ">"
        # key 4: 4 < 5 left x(2, ..); 4 > 2 right x(3, e, e); 4 > 3 right is e: Node = x(3, e, e), Arg `>`
        a = _bt_args(ld, _bt_int(ld, 4), tree, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 3
        @test _bt_text(ld, a + 4) == ">"
        # a one-node tree: the root itself is the place, either side
        e = _bt_atom(ld, :e)
        one = _bt_x(ld, 5, e, e)
        a = _bt_args(ld, _bt_int(ld, 1), one, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 5
        @test _bt_text(ld, a + 4) == "<"
        a = _bt_args(ld, _bt_int(ld, 10), one, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 5
        @test _bt_text(ld, a + 4) == ">"
    end

    @testset "a sub-tree of another functor ends the walk (`f->definition != fd`)" begin
        ld, ctx = _bt_engine()
        e = _bt_atom(ld, :e)
        y = _bt_node(ld, :y, _bt_int(ld, 1), e, e)             # y/3: a compound, but not x/3
        root = _bt_x(ld, 5, y, e)
        a = _bt_args(ld, _bt_int(ld, 1), root, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 5                           # Node = the root: the left argument is no x/3
        @test _bt_text(ld, a + 4) == "<"
        # an x/2 sub-tree has another arity, so another functor
        x2 = _bt_node(ld, :x, _bt_int(ld, 1), e)
        root = _bt_x(ld, 5, x2, e)
        a = _bt_args(ld, _bt_int(ld, 1), root, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 5
        @test _bt_text(ld, a + 4) == "<"
    end

    @testset "the position is 256*256*KeyPos + 256*LeftPos + RightPos" begin
        ld, ctx = _bt_engine()
        e = _bt_atom(ld, :e)
        # the node n(L, K, R): key at 2, left at 1, right at 3; key 1 goes to the left
        left = _bt_node(ld, :n, e, _bt_int(ld, 0), e)
        root = _bt_node(ld, :n, left, _bt_int(ld, 5), e)
        a = _bt_args(ld, _bt_int(ld, 1), root, _bt_pos(2, 1, 3))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_text(ld, a + 4) == ">"                        # 1 > 0, the right argument of n(e, 0, e) is e
        k = LK.PL_new_term_refs(ld, 1)
        @test LK._PL_get_arg(ld, 2, a + 3, k)
        @test LK.PL_get_integer(ld, k) == 0                     # Node = n(e, 0, e)
        # lp == rp: the answer is `<` whatever the order says (`arg == lp ? ATOM_smaller : ATOM_larger`), pl-btree.c:117
        one = _bt_x(ld, 5, e, e)
        a = _bt_args(ld, _bt_int(ld, 9), one, _bt_pos(1, 3, 3))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_text(ld, a + 4) == "<"
        a = _bt_args(ld, _bt_int(ld, 9), one, _bt_pos(1, 2, 3))   # the same key with distinct positions: `>`
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_text(ld, a + 4) == ">"
    end

    @testset "the keys are compared by the standard order of terms" begin
        ld, ctx = _bt_engine()
        e = _bt_atom(ld, :e)
        root = _bt_x(ld, 2, e, e)
        # a float 2.0 compares before the integer 2 (equal by value: the float is first): Arg `<`
        f = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_put_float(ld, f, 2.0)
        a = _bt_args(ld, f, root, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_text(ld, a + 4) == "<"
        # an atom sorts after every number: Arg `>`
        a = _bt_args(ld, _bt_atom(ld, :zz), root, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_text(ld, a + 4) == ">"
        # an unbound key sorts before every number: Arg `<`
        v = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_put_variable(ld, v)
        a = _bt_args(ld, v, root, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_text(ld, a + 4) == "<"
    end

    @testset "the tree is dereferenced; Node and Arg are unified with what is there" begin
        ld, ctx = _bt_engine()
        tree, _ = _bt_tree(ld)
        # Tree is a variable bound to the tree: deRef(t) reaches the compound
        tv = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_put_variable(ld, tv)
        @test LK.PL_unify(ld, tv, tree)
        a = _bt_args(ld, _bt_int(ld, 8), tv, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
        @test _bt_key(ld, a + 3) == 8
        # Node bound to another term: the unification fails, the call fails (`unify_ptrs(t, valTermRef(A4)) && ...`)
        a = _bt_args(ld, _bt_int(ld, 5), tree, _BT_POS)
        @test LK.PL_put_integer(ld, a + 3, 7)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        # Arg bound to the wrong atom: the call fails (found: `=`, here `<`)
        a = _bt_args(ld, _bt_int(ld, 5), tree, _BT_POS)
        @test LK.PL_put_atom(ld, a + 4, LK.mk_sym(_BT, :<))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        # Arg bound to the right atom: the call succeeds
        a = _bt_args(ld, _bt_int(ld, 5), tree, _BT_POS)
        @test LK.PL_put_atom(ld, a + 4, LK.mk_sym(_BT, :(=)))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FTRUE
    end

    @testset "errors" begin
        ld, ctx = _bt_engine()
        tree, e = _bt_tree(ld)
        # Tree is no term: type_error(btree, e)
        a = _bt_args(ld, _bt_int(ld, 5), e, _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        # Tree is an integer: no term either
        a = _bt_args(ld, _bt_int(ld, 5), _bt_int(ld, 3), _BT_POS)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        # a position beyond the arity (`arity < kp`): key at 5 of an x/3 (swipl 10.1.20: type_error(btree, Tree))
        a = _bt_args(ld, _bt_int(ld, 5), tree, _bt_pos(5, 2, 3))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        # left at 9, right at 9
        a = _bt_args(ld, _bt_int(ld, 5), tree, _bt_pos(1, 9, 3))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        a = _bt_args(ld, _bt_int(ld, 5), tree, _bt_pos(1, 2, 9))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        # position byte 0: `(p & 0xff)-1` is the unsigned 0xffffffff, so `arity < rp` (swipl 10.1.20: type_error(btree, Tree), also for left 0)
        a = _bt_args(ld, _bt_int(ld, 5), tree, _bt_pos(1, 0, 3))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        a = _bt_args(ld, _bt_int(ld, 5), tree, _bt_pos(1, 2, 0))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        a = _bt_args(ld, _bt_int(ld, 5), tree, 0)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        # DIVERGES (pl-btree.jl): a position equal to arity+1 (key at 4 of an x/3), kernel-only row: a type_error(btree, Tree)
        a = _bt_args(ld, _bt_int(ld, 5), tree, _bt_pos(4, 2, 3))
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "btree")
        # Pos is not an integer: PL_cvt_i_uint raises type_error(integer, a)
        a = _bt_args(ld, _bt_int(ld, 5), tree, :a)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("type_error", "integer")
        # Pos is negative or above 32 bits: representation_error(uint)
        a = _bt_args(ld, _bt_int(ld, 5), tree, -1)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("representation_error", "uint")
        a = _bt_args(ld, _bt_int(ld, 5), tree, 1 << 32)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("representation_error", "uint")
        # the Tree check comes before any key is looked at: an unbound Tree is no term either
        a = _bt_args(ld, _bt_int(ld, 5), _bt_atom(ld, :e), _BT_POS)
        v = LK.PL_new_term_refs(ld, 1)
        @test LK.PL_put_variable(ld, v)
        @test LK.PL_put_term(ld, a + 1, v)
        @test LK.pl_btree_find_node5_va(ld, a, 5, ctx) == LK.FFALSE
        @test _bt_formal(ld) == ("instantiation_error", "")   # ERR_TYPE of a variable (pl-error.c:176); swipl the same
    end
end
