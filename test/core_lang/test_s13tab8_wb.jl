# ORIGINAL: S13TAB8 — functions of pl-tabling.c from C line 6956 on that differed from the pin 18168e629eab. The rows s1 to s4 are true in swipl
# (10.1.20, each goal run with `swipl -q`); the last testset looks at a flag swipl does not show, its expected value is read from the C text.
# NOT RUN when written (edit-only lane).
using Test
using LogicKernel
const LK = LogicKernel
# TERM TYPES PER CHUNK: ALL — the conditions of moded answers: src/pl-trie.jl, src/pl-tabling.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _T8B = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"A kernel with the program `text` loaded: `(gd, ld, load status)`."
function _t8b_load(text::String)
    f = joinpath(mktempdir(), "s13tab8.pl")
    write(f, text)
    gd = LK.PL_global_data{_T8B}()
    ld = LK.PL_local_data{_T8B}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    return gd, ld, st
end

"Whether the goal `name/0` of module user succeeds (an exception counts as no)."
function _t8b_holds(gd, ld, name::String)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_T8B, Symbol(name))), 0, LK.MODULE_user(gd))
    @assert proc !== nothing "$name/0 is not there"
    return LK.PL_call_predicate(gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION, proc, 0)
end

# The condition of a moded answer names the variables of its skeleton (`ret(C, D)`), not those of the moded argument: s4 needs a redo.
const _T8B_MODED = raw"""
:- table nn/2, y(_,_,max), z(_,max), o(_,max), w2/1, v(_,max).
nn(_, _) :- undefined.
y(X, Y, m(X)) :- nn(X, Y).
z(X, 7) :- nn(X, _).
z(f(X), 9) :- nn(X, _), nn(_, X).
o(X, 4) :- nn(X, Y), nn(Y, X).
w2(f(_)) :- undefined.
w2(g) :- undefined.
v(X, 1) :- w2(X).
v(X, 2) :- w2(X).
ans(G, L) :- forall(G, true), G =.. [N|_], '$tbl_variant_table'(VT), trie_gen(VT, _:V, T), V =.. [VN|_], atomic_list_concat(['$', N, '$1'], VN), !,
    '$tbl_table_status'(T, _, _, Sk), functor(Sk, F, A), functor(S, F, A),
    findall(a(S, M, C), ( trie_gen(T, S), '$tbl_answer_c'(T, S, M, C) ), L0), sort(2, @>=, L0, L).
s1 :- ans(y(_, _, _), L), L =@= [a(ret(C, D), m(_), user:nn(C, D))].
s2 :- ans(z(_, _), L), L =@= [a(ret(f(B)), 9, (user:nn(_, B), user:nn(B, _))), a(ret(E), 7, user:nn(E, _))].
s3 :- ans(o(_, _), L), L =@= [a(ret(B), 4, (user:nn(C, B), user:nn(B, C)))].
s4 :- ans(v(_, _), L0), sort(1, @>=, L0, L1), sort(2, @>=, L1, L),
    L =@= [a(ret(f(A)), 2, user:w2(f(A))), a(ret(g), 2, user:w2(g)), a(ret(f(B)), 1, user:w2(f(B))), a(ret(g), 1, user:w2(g))].
"""

@testset "S13TAB8: the condition of a moded answer shares the variables of the skeleton (pl-tabling.c tbl_answer_c, ctx.skel = A2)" begin
    gd, ld, st = _t8b_load(_T8B_MODED)
    @test st === :ok
    @test [_t8b_holds(gd, ld, "s$i") for i in 1:4] == [true, true, true, true]
end

@testset "S13TAB8: a shared table that is made fresh keeps TRIE_ISTRACKED (pl-tabling.c reset_answer_table)" begin
    gd, ld, st = _t8b_load("a.\n")
    @test st === :ok
    for flags in (LK.TRIE_ISSHARED, LK.TRIE_ISSHARED | LK.TRIE_ISTRACKED)
        tr = LK.trie_create(_T8B)
        tr.flags |= flags | LK.TRIE_COMPLETE
        LK.reset_shared_answer_table(ld, tr)
        @test (tr.flags & LK.TRIE_COMPLETE) == 0
        @test (tr.flags & LK.TRIE_ISTRACKED) == (flags & LK.TRIE_ISTRACKED)
    end
end
