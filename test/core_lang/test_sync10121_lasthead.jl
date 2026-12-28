# ORIGINAL: the unit test of swipl-devel V10.1.21's compilation of a compound in the last head argument: H_RFUNCTOR or H_RLIST, no H_POP
# (pl-comp.c compileClause, decompile_head; pl-gc.c setStartOfVMI, walk_and_mark). The code (lh01) is read from the C of 10.1.21; lh02 and lh03
# are upstream's own cases (tests/db/test_db.pl last_arg_compound, tests/core_lang/test_gc.pl alt_last_arg) and lh04 has the answers of swipl 10.1.20.
# NOT RUN when written (edit-only lane); the answers of lh02 ok2 and lh04 were asked of swipl 10.1.20.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the clauses run in the virtual machine: src/pl-comp.jl, src/pl-gc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LH = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

function _lh_new(text::String)
    gd = LK.PL_global_data{_LH}()
    ld = LK.PL_local_data{_LH}(gd)
    f = joinpath(mktempdir(), "lasthead.pl")
    write(f, text)
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("load failed")
    return gd, ld
end

"Whether `name/0` of `user` succeeds."
function _lh_ok(gd, ld, name::Symbol)::Bool
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_LH, name)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    flags = LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS
    qid = LK.PL_open_query(gd, ld, nothing, flags, proc, LK.PL_new_term_refs(ld, 1))
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

"The instruction names of the first clause of `name/arity`."
function _lh_code(gd, name::Symbol, arity::Int)::Vector{Symbol}
    def =
        LK.isCurrentProcedure(sym_key(lk_sym(_LH, name)), arity, LK.MODULE_user(gd)).definition
    codes = def.impl_clauses.first_clause.clause.codes
    out = Symbol[]
    pc = 1
    while pc <= length(codes)
        push!(out, LK.codeTable(codes[pc]).name)
        pc += 1 + LK.codeTable(codes[pc]).arguments
    end
    return out
end

@testset "lh01 the code of a compound in the last head argument" begin
    gd, _ = _lh_new("""
        a(x, f(y)).
        b(f(y), _).
        c(f(x), g(h(y), z)).
        d(x, [y|z]).
        e(x, f(y, _)) :- e.
        f(X) :- X = f(y), e.
        e.
        g(x, [_|_]) => true.
        """)
    @test _lh_code(gd, :a, 2) == [:H_ATOM, :H_RFUNCTOR, :H_ATOM, :I_EXITFACT]
    @test _lh_code(gd, :b, 2) == [:H_FUNCTOR, :H_ATOM, :H_POP, :I_EXITFACT]
    @test _lh_code(gd, :c, 2) ==
        [
        :H_FUNCTOR,
        :H_ATOM,
        :H_POP,
        :H_RFUNCTOR,
        :H_FUNCTOR,
        :H_ATOM,
        :H_POP,
        :H_ATOM,
        :I_EXITFACT
    ]
    @test _lh_code(gd, :d, 2) == [:H_ATOM, :H_RLIST, :H_ATOM, :H_ATOM, :I_EXITFACT]
    @test _lh_code(gd, :e, 2)[1:4] == [:H_ATOM, :H_RFUNCTOR, :H_ATOM, :I_ENTER]
    @test _lh_code(gd, :f, 1)[1:3] == [:H_RFUNCTOR, :H_ATOM, :I_ENTER]     # the unification moved into the head
    @test _lh_code(gd, :g, 2)[1:4] == [:I_CHP, :H_ATOM, :H_RLIST, :I_SSU_COMMIT]
end

@testset "lh02 clause/2 rebuilds a head that ends inside the last argument" begin
    gd, ld = _lh_new("""
        :- dynamic lac/2.
        ok :-
            Expected = [ (lac(a, f(g(X), [X|_])) :- true),
                         (lac(b, f(_, _)) :- true),
                         (lac(c, [Y|T]) :- lac(Y, T)),
                         (lac(d, s(Z)) :- Z = d)
                       ],
            forall(member(C, Expected), assertz(C)),
            findall((lac(A,B):-Body), clause(lac(A,B), Body), Clauses),
            retractall(lac(_,_)),
            Clauses =@= Expected.
        mv(a, X) :- X = f(b, _), mv(b, X).
        ok2 :- clause(mv(A, B), Body), A-B-Body =@= a-X-(X = f(b, _), mv(b, X)).
        """)
    @test _lh_ok(gd, ld, :ok)
    @test _lh_ok(gd, ld, :ok2)
end

@testset "lh03 the collector finds the last argument of the alternative clause" begin
    gd, ld = _lh_new("""
        alt_last_arg :- alt_mk(T), alt_p(1, T).
        alt_mk(T) :- numlist(1, 1000, L), atom_codes(A, "abc"), T = f(x, A-L).
        alt_p(_, _) :- garbage_collect, fail.
        alt_p(_, f(_, Z)) :- Z = abc-L, length(L, 1000).
        """)
    @test _lh_ok(gd, ld, :alt_last_arg)
end

@testset "lh04 a head in write mode, then a body and a next call in read mode" begin
    gd, ld = _lh_new(
        """
app([], L, L).
app([H|T], L, [H|R]) :- app(T, L, R).
mk(X, f(X, [X|_], g(X))).
both(X, f(X, Y)) :- Y = h(Z), Z = X, sub(Y, X).
sub(h(A), A).
ok1 :- app(X, [c], [a,b,c]), X == [a,b], !, app([a,b], [c], L), L == [a,b,c].
ok2 :- mk(1, T), T = f(A, [B|C], g(D)), A-B-D == 1-1-1, var(C).
ok3 :- both(1, T), T == f(1, h(1)).
ok4 :- \\+ mk(1, f(2, _, _)), \\+ mk(1, f(_, _, g(2))), \\+ mk(1, a), mk(Q, f(_, [k|z], _)), Q == k.
"""
    )
    for name in (:ok1, :ok2, :ok3, :ok4)
        @test (name, _lh_ok(gd, ld, name)) == (name, true)
    end
end
