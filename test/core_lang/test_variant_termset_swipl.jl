# ORIGINAL: SURGE-S8's gate — pl-termset.c (src/pl-termset.jl: the AA tree of term references), the named helpers of pl-variant.c's `=@=` walk on cells
# (src/pl-variant.jl: init_agenda, univ, reset_terms) and two O_DEBUG functions of pl-tabling.c (idg_flag_name, put_delay_info); upstream has no such test.
# test/core_lang/test_variant_termset_swipl.jl — on every term type (the values are built with term_under_test.jl's interface; the engine is `_R`'s).
#
# EXPECTED VALUES. Where swipl 10.1.20 can be asked, the value is its answer, probed with the `swipl` of the pin:
#   * the 23 `=@=` rows of the `variant` testset (`A =@= B`, probed 2026-12-05; `\=@=` printed the negation on every row), among them the rows on
#     a SHARED compound cell (`T = g(_), f(T,T)`), the only rows that take `isomorphic` and so `univ` on the kernel's cells;
# Hand-written, because no Prolog goal reaches the function (a data structure of the C, a debug print helper): pl-termset.c's tree (its invariants are
# the AA tree's: a left child is one level below, a right child at most the same, no two right links in a row of one level; its chunks hold 256 nodes,
# a new chunk is made when the first is full); `univ`, `reset_terms`, `init_agenda`; `idg_flag_name` (the names in pl-tabling.c's order, joined by `|`);
# `put_delay_info` (`true` for an unconditional answer, `undefined` for the undefined sentinel, pl-tabling.c unify_delay_info).
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-variant.jl, src/pl-termset.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# ── term sets (pl-termset.c) ────────────────────────────────────────────────────────────────────────────
"The in-order keys of the tree `n`, and whether every node holds the AA tree's invariants; `(ok, keys)`."
function _s8_aa(n::Union{Nothing, LK.TermNode})::Tuple{Bool, Vector{Int}}
    n === nothing && return (true, Int[])
    okl, kl = _s8_aa(n.left)
    okr, kr = _s8_aa(n.right)
    ok = okl && okr
    ok &= n.level >= 1
    ok &= n.left === nothing || n.left.level == n.level - 1       # a left child is one level below
    ok &= n.right === nothing || n.right.level == n.level || n.right.level == n.level - 1
    ok &= n.right === nothing || n.right.right === nothing || n.right.right.level < n.level
    ok &= n.level == 1 || (n.left !== nothing && n.right !== nothing)    # a node above the leaves has two children
    return (ok, vcat(kl, [n.key], kr))
end

"The height of the tree `n` (0 for the empty tree)."
_s8_height(n::Union{Nothing, LK.TermNode})::Int =
    n === nothing ? 0 : 1 + max(_s8_height(n.left), _s8_height(n.right))

"The chunks of `s`, first to last, as their `used` counts."
function _s8_chunks(s::LK.term_set)::Vector{Int}
    r = Int[]
    c = s.chunks
    while c !== nothing
        push!(r, c.used)
        c = c.next
    end
    return r
end

@testset "term_set: insert, contains, the AA tree and its chunks" begin
    s = LK.term_set()
    @test s.root === nothing && s.chunks === nothing
    @test !LK.term_set_contains(s, 5)                                   # contains_node on the empty tree
    @test LK.term_set_insert(s, 5)                                      # new
    @test !LK.term_set_insert(s, 5)                                     # already in: `inserted` false
    @test LK.term_set_contains(s, 5) && !LK.term_set_contains(s, 4) &&
        !LK.term_set_contains(s, 6)
    @test _s8_chunks(s) == [1]                                          # a duplicate takes no node
    for _ in 1:10
        LK.term_set_insert(s, 5)
    end
    @test _s8_chunks(s) == [1]

    # ascending 1..1000: the case that degrades a plain binary tree; AA keeps the height within 2*log2(n+1) (= 20 for 1000)
    asc = LK.term_set()
    for i in 1:1000
        @test LK.term_set_insert(asc, i)
    end
    ok, keys = _s8_aa(asc.root)
    @test ok && keys == collect(1:1000)
    @test _s8_height(asc.root) <= 20
    @test _s8_chunks(asc) == [232, 256, 256, 256]                       # 1000 = 3 * 256 + 232; the newest chunk first
    @test all(LK.term_set_contains(asc, i) for i in 1:1000)
    @test !LK.term_set_contains(asc, 0) && !LK.term_set_contains(asc, 1001)

    # descending, and a permutation of 1..1008 (1009 is prime): the keys come out sorted, the same as a Set
    desc = LK.term_set()
    for i in 1000:-1:1
        LK.term_set_insert(desc, i)
    end
    ok, keys = _s8_aa(desc.root)
    @test ok && keys == collect(1:1000) && _s8_height(desc.root) <= 20
    perm = LK.term_set()
    ref = Set{Int}()
    for i in 1:1008
        k = (i * 7919) % 1009
        @test LK.term_set_insert(perm, k) == !(k in ref)
        push!(ref, k)
    end
    ok, keys = _s8_aa(perm.root)
    @test ok && keys == sort!(collect(ref)) && length(keys) == 1008
    @test all(LK.term_set_contains(perm, k) == (k in ref) for k in -3:1012)

    # exactly TERMNODE_CHUNK nodes fill one chunk; the next key opens a second
    ex = LK.term_set()
    for i in 1:LK.TERMNODE_CHUNK
        LK.term_set_insert(ex, i)
    end
    @test _s8_chunks(ex) == [256]
    LK.term_set_insert(ex, 257)
    @test _s8_chunks(ex) == [1, 256]

    # term_set_destroy and new_term_set empty a set (and it is usable again)
    LK.term_set_destroy(asc)
    @test asc.root === nothing && asc.chunks === nothing && !LK.term_set_contains(asc, 1)
    @test LK.term_set_insert(asc, 1) && LK.term_set_contains(asc, 1) &&
        _s8_chunks(asc) == [1]
    LK.new_term_set(perm)
    @test perm.root === nothing && perm.chunks === nothing && !LK.term_set_contains(perm, 5)
end

@testset "term_set: alloc_node, skew, split" begin
    s = LK.term_set()
    n = LK.alloc_node(s, 42)
    @test n.key == 42 && n.level == 1 && n.left === nothing && n.right === nothing
    @test _s8_chunks(s) == [1]
    n2 = LK.alloc_node(s, 43)
    @test n2 !== n && _s8_chunks(s) == [2]

    # skew: a left child on the node's own level rotates right
    top = LK.TermNode(2, nothing, nothing, 1)
    l = LK.TermNode(1, nothing, nothing, 1)
    top.left = l
    r = LK.skew(top)
    @test r === l && l.right === top && top.left === nothing
    # skew leaves everything else alone: a lower left child, no left child, nothing
    top2 = LK.TermNode(2, LK.TermNode(1, nothing, nothing, 1), nothing, 2)
    @test LK.skew(top2) === top2 && top2.left.key == 1
    @test LK.skew(LK.TermNode(2, nothing, nothing, 1)).key == 2
    @test LK.skew(nothing) === nothing

    # split: two right links on one level rotate left, the middle node rises a level
    a = LK.TermNode(1, nothing, nothing, 1)
    b = LK.TermNode(2, nothing, nothing, 1)
    c = LK.TermNode(3, nothing, nothing, 1)
    a.right = b
    b.right = c
    m = LK.termset_split(a)
    @test m === b && b.left === a && b.right === c && b.level == 2 && a.right === nothing
    # split leaves everything else alone: one right link; a grandchild one level below the node's own; nothing
    a2 = LK.TermNode(1, nothing, LK.TermNode(2, nothing, nothing, 1), 1)
    @test LK.termset_split(a2) === a2 && a2.level == 1
    a3 = LK.TermNode(
        1, nothing, LK.TermNode(2, nothing, LK.TermNode(3, nothing, nothing, 1), 2), 2
    )
    @test LK.termset_split(a3) === a3 && a3.level == 2                  # n.right.right.level (1) != n.level (2)
    @test LK.termset_split(nothing) === nothing
end

@testset "term_set: keys are term references (cell order)" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    ld = db.ld
    LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 6)
    s = LK.term_set()
    @test LK.keyval(t) < LK.keyval(t + 1)                               # the cells' addresses follow the references
    @test LK.term_set_insert(s, t + 3) && LK.term_set_insert(s, t + 1) &&
        LK.term_set_insert(s, t + 5)
    @test !LK.term_set_insert(s, t + 3)
    @test [LK.term_set_contains(s, t + i) for i in 0:5] ==
        [false, true, false, true, false, true]
    _, keys = _s8_aa(s.root)
    @test keys == [t + 1, t + 3, t + 5]
end

# ── =@= on cells: init_agenda, univ, reset_terms (pl-variant.c) ─────────────────────────────────────────
const _S8LD = LK.PL_local_data{_R}(LK.PL_global_data{_R}())
const _S8PVM = Ref(LK.PutVarMap())

"A new term reference holding the value `v`."
function _s8_put(v::_R)::Int
    t = LK.PL_new_term_ref(_S8LD)
    LK.putSlotValue!(_S8LD, t + 1, v, _S8PVM[])
    return t
end
"A new term reference holding a fresh variable."
_s8_var()::Int = LK.PL_new_term_ref(_S8LD)
"`name(args...)` of the term references `args` in a new term reference (the arguments are the cells themselves, so a repeated reference is a SHARED cell)."
function _s8_cons(name::Symbol, args::Int...)::Int
    t = LK.PL_new_term_ref(_S8LD)
    LK.PL_cons_functor(_S8LD, t, LK._err_functor(_S8LD, name, length(args)), args...)
    return t
end
"`A =@= B` on the cells of the term references `a` and `b`."
_s8_vr(a::Int, b::Int)::Bool = LK.is_variant_ptr_cells(_S8LD, -(a + 1), -(b + 1))
"`f()` in its own foreign frame, with a fresh variable map."
function _s8_case(f)
    fid = LK.PL_open_foreign_frame(_S8LD)
    _S8PVM[] = LK.PutVarMap()
    try
        return f()
    finally
        LK.PL_discard_foreign_frame(_S8LD, fid)
    end
end

@testset "variant: =@= on cells against swipl 10.1.20" begin
    # (id, goal text, the case, swipl's `=@=`): every value is swipl's (probed 2026-12-05).
    cases = Tuple{Int, String, Function, Bool}[
        (
            1,
            "f(A,B) f(C,D)",
            () -> _s8_vr(
                _s8_cons(:f, _s8_var(), _s8_var()), _s8_cons(:f, _s8_var(), _s8_var())
            ),
            true
        ),
        (
            2,
            "f(A,A) f(B,C)",
            () -> (
                a=_s8_var();
                _s8_vr(_s8_cons(:f, a, a), _s8_cons(:f, _s8_var(), _s8_var()))
            ),
            false
        ),
        (
            3,
            "f(A,B) f(C,C)",
            () -> (
                c=_s8_var();
                _s8_vr(_s8_cons(:f, _s8_var(), _s8_var()), _s8_cons(:f, c, c))
            ),
            false
        ),
        (4, "f(g(X),g(X)) f(g(Y),g(Z))",
            () -> (x=_s8_var();
                _s8_vr(_s8_cons(:f, _s8_cons(:g, x), _s8_cons(:g, x)),
                    _s8_cons(:f, _s8_cons(:g, _s8_var()), _s8_cons(:g, _s8_var())))), false
        ),
        (5, "f(g(X),g(X)) f(g(Y),g(Y))",
            () -> (x=_s8_var(); y=_s8_var();
                _s8_vr(_s8_cons(:f, _s8_cons(:g, x), _s8_cons(:g, x)),
                    _s8_cons(:f, _s8_cons(:g, y), _s8_cons(:g, y)))), true),
        (
            6,
            "f(a,B) f(a,C)",
            () -> _s8_vr(
                _s8_cons(:f, _s8_put(_rs("a")), _s8_var()),
                _s8_cons(:f, _s8_put(_rs("a")), _s8_var())
            ),
            true
        ),
        (
            7,
            "f(a,B) f(b,C)",
            () -> _s8_vr(
                _s8_cons(:f, _s8_put(_rs("a")), _s8_var()),
                _s8_cons(:f, _s8_put(_rs("b")), _s8_var())
            ),
            false
        ),
        (
            8,
            "f(1) f(1.0)",
            () -> _s8_vr(
                _s8_cons(:f, _s8_put(_rg(Int64(1)))), _s8_cons(:f, _s8_put(_rg(1.0)))
            ),
            false
        ),
        (9, "f(g(A),g(A)) f(g(B),g(C))",
            () -> (a=_s8_var();
                _s8_vr(_s8_cons(:f, _s8_cons(:g, a), _s8_cons(:g, a)),
                    _s8_cons(:f, _s8_cons(:g, _s8_var()), _s8_cons(:g, _s8_var())))), false
        ),
        (10, "f(g(A),g(B)) f(T,T), T=g(_)",
            () -> (t=_s8_cons(:g, _s8_var());
                _s8_vr(
                    _s8_cons(:f, _s8_cons(:g, _s8_var()), _s8_cons(:g, _s8_var())),
                    _s8_cons(:f, t, t)
                )), false),
        (11, "f(T,T) f(g(B),g(B)), T=g(_)",
            () -> (t=_s8_cons(:g, _s8_var()); b=_s8_var();
                _s8_vr(_s8_cons(:f, t, t), _s8_cons(:f, _s8_cons(:g, b), _s8_cons(:g, b)))),
            true),
        (12, "f(g(A),g(A)) f(T,T), T=g(_)",
            () -> (a=_s8_var(); t=_s8_cons(:g, _s8_var());
                _s8_vr(_s8_cons(:f, _s8_cons(:g, a), _s8_cons(:g, a)), _s8_cons(:f, t, t))),
            true),
        (13, "f(g(A),B) f(h(A),B)",
            () -> (a=_s8_var(); b=_s8_var();
                _s8_vr(_s8_cons(:f, _s8_cons(:g, a), b), _s8_cons(:f, _s8_cons(:h, a), b))),
            false),
        (14, "f(g(A),B) f(g(A,C),B)",
            () -> (a=_s8_var(); b=_s8_var();
                _s8_vr(
                    _s8_cons(:f, _s8_cons(:g, a), b),
                    _s8_cons(:f, _s8_cons(:g, a, _s8_var()), b)
                )), false),
        (15, "f(g(A,B),g(A,B)) f(g(C,D),g(D,C))",
            () -> (a=_s8_var(); b=_s8_var(); c=_s8_var(); d=_s8_var();
                _s8_vr(_s8_cons(:f, _s8_cons(:g, a, b), _s8_cons(:g, a, b)),
                    _s8_cons(:f, _s8_cons(:g, c, d), _s8_cons(:g, d, c)))), false),
        (18, "f(g(A),g(A)) f(g(B),g(B))",
            () -> (a=_s8_var(); b=_s8_var();
                _s8_vr(
                    _s8_cons(:f, _s8_cons(:g, a), _s8_cons(:g, a)),
                    _s8_cons(:f, _s8_cons(:g, b), _s8_cons(:g, b))
                )), true),
        # the left compound met twice AS ONE CELL: `isomorphic` (and `univ`) compare it with the right one
        (19, "f(T,T) f(g(B),g(C)), T=g(_)",
            () -> (t=_s8_cons(:g, _s8_var());
                _s8_vr(
                    _s8_cons(:f, t, t),
                    _s8_cons(:f, _s8_cons(:g, _s8_var()), _s8_cons(:g, _s8_var()))
                )), false),
        (20, "f(T,T) f(S,S), T=g(_), S=g(_)",
            () -> (t=_s8_cons(:g, _s8_var()); s=_s8_cons(:g, _s8_var());
                _s8_vr(_s8_cons(:f, t, t), _s8_cons(:f, s, s))), true),
        (21, "f(T,T) f(g(a),g(b)), T=g(a)",
            () -> (t=_s8_cons(:g, _s8_put(_rs("a")));
                _s8_vr(
                    _s8_cons(:f, t, t),
                    _s8_cons(
                        :f,
                        _s8_cons(:g, _s8_put(_rs("a"))),
                        _s8_cons(:g, _s8_put(_rs("b")))
                    )
                )), false),
        (22, "f(T,T) f(g(a),g(a)), T=g(a)",
            () -> (t=_s8_cons(:g, _s8_put(_rs("a")));
                _s8_vr(
                    _s8_cons(:f, t, t),
                    _s8_cons(
                        :f,
                        _s8_cons(:g, _s8_put(_rs("a"))),
                        _s8_cons(:g, _s8_put(_rs("a")))
                    )
                )), true),
        (23, "f(T,T) f(g(h(B),1),g(h(C),1)), T=g(h(_),1)",
            () -> (t=_s8_cons(:g, _s8_cons(:h, _s8_var()), _s8_put(_rg(Int64(1))));
                _s8_vr(_s8_cons(:f, t, t),
                    _s8_cons(:f,
                        _s8_cons(:g, _s8_cons(:h, _s8_var()), _s8_put(_rg(Int64(1)))),
                        _s8_cons(:g, _s8_cons(:h, _s8_var()), _s8_put(_rg(Int64(1))))))),
            false),
        (24, "f(T,T) f(g(h(B),1),g(h(B),1)), T=g(h(_),1)",
            () -> (t=_s8_cons(:g, _s8_cons(:h, _s8_var()), _s8_put(_rg(Int64(1))));
                b=_s8_var();
                _s8_vr(_s8_cons(:f, t, t),
                    _s8_cons(:f, _s8_cons(:g, _s8_cons(:h, b), _s8_put(_rg(Int64(1)))),
                        _s8_cons(:g, _s8_cons(:h, b), _s8_put(_rg(Int64(1))))))), true),
        (25, "f(T,T) f(g(h(B),1),g(h(B),1.0)), T=g(h(_),1)",
            () -> (t=_s8_cons(:g, _s8_cons(:h, _s8_var()), _s8_put(_rg(Int64(1))));
                b=_s8_var();
                _s8_vr(_s8_cons(:f, t, t),
                    _s8_cons(:f, _s8_cons(:g, _s8_cons(:h, b), _s8_put(_rg(Int64(1)))),
                        _s8_cons(:g, _s8_cons(:h, b), _s8_put(_rg(1.0)))))), false)
    ]
    for (id, text, run, want) in cases
        got = _s8_case(run)
        @test got == want                                               # `swipl: A =@= B`, case $id: $text
        # reset_terms: no node and no number is left behind (every case numbers its variables and compounds)
        @test isempty(_S8LD.vt_nodes) && all(iszero, _S8LD.vt_ids) &&
            isempty(_S8LD.vt_agenda.stack)
    end
    @test length(cases) == 23
end

@testset "variant: init_agenda, univ, reset_terms" begin
    ld = LK.PL_local_data{_R}(LK.PL_global_data{_R}())
    # init_agenda: the agenda's stack is emptied (the work in hand is left as push_start_args sets it)
    a = LK.vt_pairs(1, 2, 3, 4, NTuple{4, Int}[(1, 2, 3, 4), (5, 6, 7, 8)])
    LK.init_agenda(a)
    @test isempty(a.stack)
    LK.init_agenda(a)                                                   # an empty stack stays empty
    @test isempty(a.stack)

    # univ: the definition word of a compound and the position of its first argument
    LK.PL_open_foreign_frame(ld)
    function mk(name::Symbol, n::Int)
        t = LK.PL_new_term_ref(ld)
        args = LK.PL_new_term_refs(ld, n)
        LK.PL_cons_functor(
            ld, t, LK._err_functor(ld, name, n), (args + i - 1 for i in 1:n)...
        )
        return ld.slots[t + 1]
    end
    wf1, wf2, wg = mk(:f, 2), mk(:f, 2), mk(:g, 2)
    wf3 = mk(:f, 3)
    @test LK._is_gcompound(wf1) && LK._is_gcompound(wf3)
    d1, a1 = LK.univ(ld, wf1)
    d2, a2 = LK.univ(ld, wf2)
    dg, _ = LK.univ(ld, wg)
    d3, _ = LK.univ(ld, wf3)
    @test d1 == ld.gstack[LK.valPtr(wf1)] && a1 == LK.valPtr(wf1) + 1   # *d = f->definition; *a = f->arguments
    @test a2 == LK.valPtr(wf2) + 1 && a1 != a2                          # two cells of one functor
    @test d1 == d2                                                      # the same functor: the same definition
    @test d1 != dg && d1 != d3                                          # another name, another arity
    @test LK.arityFunctor(ld.functors, d1) == 2 && LK.arityFunctor(ld.functors, d3) == 3

    # reset_terms: a numbered cell (bp > 0) is unnumbered; a slot (bp <= 0) and the dummy node touch nothing
    LK._vt_id!(ld, 3, 5)
    LK._vt_id!(ld, 4, 7)
    @test LK._vt_id(ld, 3) == 5 && LK._vt_id(ld, 4) == 7
    LK.reset_terms(ld, LK.vt_node(3, UInt64(0), 0, 0))
    @test LK._vt_id(ld, 3) == 0 && LK._vt_id(ld, 4) == 7
    LK.reset_terms(ld, LK.vt_node(-3, UInt64(0), 0, 0))
    LK.reset_terms(ld, LK.vt_node(0, UInt64(0), 0, 0))
    @test LK._vt_id(ld, 4) == 7
    LK.reset_terms(ld, LK.vt_node(4, UInt64(0), 0, 0))
    @test all(iszero, ld.vt_ids)
end

# ── pl-tabling.c: idg_flag_name, put_delay_info ─────────────────────────────────────────────────────────
@testset "idg_flag_name: the names of the idg flags, joined by |" begin
    # hand-written from pl-tabling.c idg_flag_name (its order: NODE, MONO, FORCE); no Prolog goal prints it
    @test LK.IDG_CHANGED_NODE == 1 && LK.IDG_CHANGED_MONO == 2 &&
        LK.IDG_PROPAGATE_FORCE == 4
    want = [
        "",
        "NODE",
        "MONO",
        "NODE|MONO",
        "FORCE",
        "NODE|FORCE",
        "MONO|FORCE",
        "NODE|MONO|FORCE"
    ]
    @test [LK.idg_flag_name(f) for f in 0:7] == want
    @test LK.idg_flag_name(8) == ""                                     # a bit it does not know is not named
end

@testset "put_delay_info: the condition of an answer" begin
    db = _rdb(Tuple{_R, Union{Nothing, _R}}[])
    gd, ld = db.gd, db.ld
    LK.PL_open_foreign_frame(ld)
    tr = LK.trie_create(_R)
    LK.trie_serial!(gd, tr)
    key(k::Integer) = LK.consTagged(k, LK.TAG_ATOM | LK.STG_STATIC)
    n1 = LK.insert_child(tr, 1, key(5))
    n2 = LK.insert_child(tr, 1, key(6))
    LK.set_node_delayinfo(gd, tr, n2, LK.DL_UNDEFINED_INFO)             # the undefined answer of the well-founded semantics

    # an unconditional answer: `true` (pl-tabling.c unify_delay_info, the last arm); `t` held an atom before and is made a variable first
    function put_atom(v::_R)
        r = LK.PL_new_term_ref(ld)
        LK.putSlotValue!(ld, r + 1, v, LK.PutVarMap())
        return r
    end
    t = put_atom(_rs("something"))
    @test LK.put_delay_info(ld, t, tr, n1)
    @test lk_name(lk_answer(ld, t)) == Symbol("true")                  # `:true` parses as the Bool, not the atom's name
    # the undefined sentinel: `undefined`
    t2 = put_atom(_rs("something"))
    @test LK.put_delay_info(ld, t2, tr, n2)
    @test lk_name(lk_answer(ld, t2)) == :undefined
end
