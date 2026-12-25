# UPSTREAM: swipl-devel tests/db/test_db.pl @ 18168e629eab
# CLASS: code
# COPYRIGHT: Copyright (c)  2009-2020, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
#
# SWI-Prolog's own tests of the core database functions: the `assert` units, assert/1 called through
# the query API (since V9c; src/pl-comp.jl `assert_term!`), and the `retract` and `retractall` units
# the clause database can run (src/pl-proc.jl), through test/db/index_testlib.jl.
#
# NOT PORTED YET: `assert` cut_cond (`->` in a body, V9), `retract` theorist ×2 (rules with
# bodies), `qhead` (modules), `concurrent` (threads), `retractall` type(callable) (the API takes a
# predicate, not a term), and the `dynamic`, `protect` and `res_compiler` units.
include(joinpath(@__DIR__, "index_testlib.jl"))

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _D = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_ds(n) = lk_sym(_D, Symbol(n))
_dg(v) = lk_gnd(_D, v)
_de(f, xs...) = mk_expr(_D, _D[_ds(f), xs...])
let n = UInt64(0)
    global _dv() = mk_var(_D, n += 1)
end
"The head `name(_, …)` of predicate `p`, every argument a fresh variable."
_dall(p::IxPred{_D}, name::Symbol) = _de(name, (_dv() for _ in 1:(p.def.arity))...)

"""
The built-in `name`/1 (`assert`, `assertz`, `asserta`) of database `db` called on `arg` through the
query API: `(rc, ball)` — the return code, and the error term raised (`PL_exception`), resolved, or
`nothing`. With `bind = X => T`, `X = T` is unified on the cells first, `X` shared with `arg`.
"""
function _dassert(
    db::IxDB{_D}, name::String, arg::_D; bind::Union{Nothing, Pair}=nothing
)
    gd, ld = db.gd, db.ld
    proc = LK.isCurrentProcedure(sym_key(_ds(name)), 1, LK.MODULE_system(gd))
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    pvm = LK.PutVarMap()                    # one record: `arg` and the binding share their variables
    LK.putSlotValue!(ld, a + 1, arg, pvm)
    if bind !== nothing
        b = LK.PL_new_term_refs(ld, 2)
        LK.putSlotValue!(ld, b + 1, first(bind), pvm)
        LK.putSlotValue!(ld, b + 2, last(bind), pvm)
        @test LK.PL_unify(ld, b, b + 1)
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ball = if rc == LK.PL_S_EXCEPTION
        lk_answer(ld, LK.PL_exception(ld, qid))
    else
        nothing
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return (rc, ball)
end

"Whether `(rc, ball)` is the error `error(Formal, _)` with formal `formal`."
_derror(r, formal::_D) =
    r[1] == LK.PL_S_EXCEPTION && r[2] !== nothing && lk_eq(child(r[2]::_D, 2), formal)

@testset "assert" begin
    db = IxDB{_D}()                                 # :- dynamic term/0, f/1, f/2, f/0.
    for (n, a) in ((:term, 0), (:f, 1), (:f, 2), (:f, 0))
        ix_pred(_D, n, a; dynamic=true, db=db)
    end
    cyclic = _de(:representation_error, _ds(:cyclic_term))
    maxarity = _de(:representation_error, _ds(:max_procedure_arity))
    "`X = Term(X)` under the default `occurs_check` (sto(rational_trees)), then `assert(Clause(X))`."
    # (L1f f3: `X = Term(X)` bound on the cells — until then a keyed variable bound in the store by
    # the term `pl_unify!`)
    function cyclic_assert(term, clause)
        X = _dv()
        m = LK.Mark(db.ld)
        try
            return _dassert(db, "assert", clause(X); bind=X => term(X))
        finally
            LK.Undo!(db.ld, m)
        end
    end
    # PORT: test_db.pl right_cyclic_head
    @testset "right_cyclic_head" begin              # X = f(X), assert(X)
        @test _derror(cyclic_assert(x -> _de(:f, x), identity), cyclic)
    end
    # PORT: test_db.pl cyclic_head
    @testset "cyclic_head" begin                    # X = f(X, 1), assert(X)
        @test _derror(cyclic_assert(x -> _de(:f, x, _dg(1)), identity), cyclic)
    end
    # PORT: test_db.pl cyclic_body
    @testset "cyclic_body" begin                    # X = f(X), assert((f(a) :- X))
        @test _derror(
            cyclic_assert(x -> _de(:f, x), x -> _de(Symbol(":-"), _de(:f, _ds(:a)), x)),
            cyclic
        )
    end
    # PORT: test_db.pl max_procedure_arity
    @testset "max_procedure_arity" begin            # functor(F, f, Max*2), assert(F)
        F = _de(:f, (_dv() for _ in 1:(2 * LK.MAXARITY))...)
        @test _derror(_dassert(db, "assert", F), maxarity)
        # functor(F, f, Max*2), assert((p :- F))
        @test _derror(_dassert(db, "assert", _de(Symbol(":-"), _ds(:p), F)), maxarity)
    end
    @test db.ld.exception_term == 0                 # every error was caught at the query
end

@testset "retract" begin
    db = IxDB{_D}()                                 # one module: one database
    foo = ix_pred(_D, :foo, 1; dynamic=true, db=db) # :- dynamic foo/1, insect/1, icopy/1.
    insect = ix_pred(_D, :insect, 1; dynamic=true, db=db)
    icopy = ix_pred(_D, :icopy, 1; dynamic=true, db=db)
    # PORT: test_db.pl fact
    @testset "fact" begin
        try
            ix_assertz!(foo, _de(:foo, _dg(1)))                    # assert(foo(1))
            r = ix_retract!(foo, _de(:foo, _dv()); after=_ -> false)   # retract(foo(X))
            @test length(r) == 1 && lk_eq(child(r[1], 2), _dg(1))       # X == 1
        finally
            ix_retractall!(foo, _dall(foo, :foo))
        end
    end
    # PORT: test_db.pl rule
    @testset "rule" begin
        # retract((foo(X):-true)): a fact's body is `true`, so this is retract(foo(X))
        try
            ix_assertz!(foo, _de(:foo, _dg(1)))
            r = ix_retract!(foo, _de(:foo, _dv()); after=_ -> false)
            @test length(r) == 1 && lk_eq(child(r[1], 2), _dg(1))
        finally
            ix_retractall!(foo, _dall(foo, :foo))
        end
    end
    # PORT: test_db.pl update_view
    @testset "update_view" begin
        ix_retractall!(insect, _dall(insect, :insect))             # retractall(insect(_))
        ix_retractall!(icopy, _dall(icopy, :icopy))                # retractall(icopy(_))
        ix_assertz!(insect, _de(:insect, _ds(:ant)))
        ix_assertz!(insect, _de(:insect, _ds(:bee)))
        # (retract(insect(I)), assertz(icopy(I)), retract(insect(bee)), fail ; …)
        ix_retract!(
            insect, _de(:insect, _dv());
            after=inst -> begin
                ix_assertz!(icopy, _de(:icopy, child(inst, 2)))
                ix_retract!(insect, _de(:insect, _ds(:bee)); after=_ -> false)
                true                                                # fail: backtrack
            end
        )
        # findall(I, retract(icopy(I)), L)
        l = [child(i, 2) for i in ix_retract!(icopy, _de(:icopy, _dv()))]
        @test lk_eq(l, [_ds(:ant), _ds(:bee)])                          # L == [ant,bee]
    end
end

@testset "retractall" begin
    db = IxDB{_D}()
    dbp = ix_pred(_D, :db, 2; dynamic=true, db=db)                 # :- dynamic db/2.
    # PORT: test_db.pl init_db
    "init_db :- forall(between(1,2,X), forall(between(1,2,Y), assert(db(X,Y))))."
    function init_db()
        for x in 1:2, y in 1:2
            ix_assertz!(dbp, _de(:db, _dg(x), _dg(y)))
        end
    end
    # PORT: test_db.pl clear_db
    "clear_db :- retractall(db(_,_))."
    clear_db() = ix_retractall!(dbp, _dall(dbp, :db))
    "findall(db(X,Y), db(X,Y), All)"
    all_db() = [a for (a, _) in ix_call(dbp, _de(:db, _dv(), _dv()))]
    # PORT: test_db.pl all
    @testset "all" begin
        init_db()
        try
            ix_retractall!(dbp, _de(:db, _dv(), _dv()))           # retractall(db(_,_))
            @test lk_eq(all_db(), _D[])                                 # All=[]
        finally
            clear_db()
        end
    end
    # PORT: test_db.pl one
    @testset "one" begin
        init_db()
        try
            ix_retractall!(dbp, _de(:db, _dg(1), _dv()))          # retractall(db(1,_))
            @test lk_eq(all_db(), [_de(:db, _dg(2), _dg(1)), _de(:db, _dg(2), _dg(2))])
        finally
            clear_db()
        end
    end
    # PORT: test_db.pl shared
    @testset "shared" begin
        init_db()
        try
            x = _dv()
            ix_retractall!(dbp, _de(:db, x, x))                    # retractall(db(X,X))
            @test lk_eq(all_db(), [_de(:db, _dg(1), _dg(2)), _de(:db, _dg(2), _dg(1))])
        finally
            clear_db()
        end
    end
    # PORT: test_db.pl type
    @testset "type" begin
        # retractall(retractall(_)): permission_error(modify, static_procedure, _) — a static
        # predicate with clauses
        st = ix_pred(_D, :static, 1; db=db)
        ix_assertz!(st, _de(:static, _dg(1)))
        @test_throws ErrorException ix_retractall!(st, _de(:static, _dv()))
    end
end
