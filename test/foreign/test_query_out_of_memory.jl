# ORIGINAL: a Julia `OutOfMemoryError` out of a step of a query reaches the HOST (audit D-1160 (3)); upstream ends the process there (pl-alloc.c `outOfCore`: `fatalError`), so no upstream test mirrors this file.
# test/foreign/test_query_out_of_memory.jl — pl-wam.jl `PL_next_solution`'s handler and `_abandon_query`, the code under test
#
# EXPECTED VALUES ARE HAND-WRITTEN: swipl cannot answer them. `outOfCore` calls `fatalError`, which ends
# the process: there is no answer, ball or return code to compare with, and reaching it takes real memory
# exhaustion.
#
# THE INJECTION: a host value whose equality throws `OutOfMemoryError()`. Head unification of
# `oomeq(X, X)` on two such values asks the term type's `gnd_equal`, in the middle of a step. A quiet
# value of the same type takes the same path and unifies: the control. This raises the error at ONE point
# of a step; it exhausts no memory.
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "db", "index_testlib.jl"))

"A host value; `throws` makes its equality raise what an allocation Julia cannot make raises."
struct _HostEq
    throws::Bool
end
function Base.isequal(a::_HostEq, b::_HostEq)::Bool
    (a.throws || b.throws) && throw(OutOfMemoryError())
    return true
end

const _M = lk_term_type(Union{Int64, Float64, String, _HostEq})
_ms(x) = lk_sym(_M, Symbol(x))
_mg(v) = lk_gnd(_M, v)
_mv(k::Int) = mk_var(_M, UInt64(k))
_mf(f, xs::_M...) = mk_expr(_M, _M[_ms(f), xs...])

"The clause `head :- body`, added to the new predicate `name`/`arity` of `db`."
function _mrule!(db::IxDB{_M}, name::Symbol, arity::Int, head::_M, body::_M)
    p = ix_pred(_M, name, arity; db=db)
    cl = LK.compileClause(db.gd, db.ld, head, body, p.proc, LK.MODULE_user(db.gd))
    LK.assertDefinition!(db.gd, p.def, cl, LK.CL_END)
    return p
end

"`oomeq(X, X).`, `oc(A, B) :- catch(oomeq(A, B), _, true).` and `ct(B) :- catch(throw(B), _, true).`"
function _mdb()
    db = IxDB{_M}()
    X, A, B, C = _mv(1), _mv(2), _mv(3), _mv(4)
    eq = ix_pred(_M, :oomeq, 2; db=db)
    ix_assertz!(eq, _mf("oomeq", X, X))
    oc = _mrule!(
        db, :oc, 2, _mf("oc", A, B), _mf("catch", _mf("oomeq", A, B), C, _ms("true"))
    )
    ct = _mrule!(db, :ct, 1, _mf("ct", B), _mf("catch", _mf("throw", B), C, _ms("true")))
    return db, eq, oc, ct
end

"""
Open a query of `p` on `args` under `flags`, in a new foreign frame, and ask for one answer:
`(the return code, or what `PL_next_solution` threw, the query, the frame)`.
"""
function _mfirst(p::IxPred{_M}, flags, args::_M...)
    ld = p.db.ld
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, length(args))
    pvm = LK.PutVarMap()
    for (i, t) in enumerate(args)
        LK.putSlotValue!(ld, a + i, t, pvm)
    end
    qid = LK.PL_open_query(p.db.gd, ld, nothing, flags, p.proc, a)
    got = try
        LK.PL_next_solution(p.db.gd, ld, qid)
    catch e
        e
    end
    return got, qid, fid
end

"The return code of the first answer of `p` on `args`; the query and its frame closed."
function _mrc(p::IxPred{_M}, args::_M...)
    got, qid, fid = _mfirst(p, LK.PL_Q_NORMAL | LK.PL_Q_EXT_STATUS, args...)
    p.db.ld.query != 0 && LK.PL_close_query(p.db.ld, qid)
    LK.PL_close_foreign_frame(p.db.ld, fid)
    return got
end

@testset "an OutOfMemoryError in a step: rethrown to the host, the query closed" begin
    db, eq, oc, ct = _mdb()
    ld = db.ld
    quiet, loud = _mg(_HostEq(false)), _mg(_HostEq(true))
    # the controls, on this database: two quiet values unify, alone and under catch/3, and that
    # catch/3, its catcher a variable, takes a Prolog ball
    @test _mrc(eq, quiet, quiet) == LK.PL_S_LAST
    @test _mrc(oc, quiet, quiet) == LK.PL_S_LAST
    @test _mrc(ct, _ms("ball")) == LK.PL_S_LAST
    # no query flag and no catch/3 turns the Julia error into a Prolog one
    for p in (eq, oc),
        flags in (LK.PL_Q_NORMAL, LK.PL_Q_CATCH_EXCEPTION, LK.PL_Q_PASS_EXCEPTION)

        got, qid, fid = _mfirst(p, flags | LK.PL_Q_EXT_STATUS, loud, loud)
        @test got isa OutOfMemoryError
        # closed as `PL_close_query` closes: no query, frame or choice point record left
        @test ld.query == 0 && ld.nqueries == 0 && ld.lTop == qid
        @test ld.nframes == 0 && ld.nchoices == 0
        # no Prolog ball was made of it
        @test ld.exception_term == 0 && !ld.exception_processing
        LK.PL_close_foreign_frame(ld, fid)
        # after an error raised at this point, the engine takes the next query
        @test _mrc(p, quiet, quiet) == LK.PL_S_LAST
    end
end
