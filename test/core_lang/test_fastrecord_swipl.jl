# ORIGINAL: a LIVE differential of $fast_record/2 and $fast_recorded/2 against swipl; upstream has no such test of its own.
# test/core_lang/test_fastrecord_swipl.jl — pl-copyterm.c's two testing bindings of the fast heap terms (src/pl-copyterm.jl
# `pl_fast_record2_va`, `pl_fast_recorded2_va`), through the query API, on a program of callers, against a LIVE swipl.
# The pointer a record is named by is an address upstream and a number here (DIVERGES): no row prints it, every row
# reads the copy back (`$fast_recorded/2`) or compares two pointers. Rows: variables met twice stay one variable, a copy is
# fresh at every `$fast_recorded/2`, the original stays untouched, bound variables are seen through, atomic cells
# (integer, float, string), a list, two records are two pointers, a non-pointer second argument fails and a
# non-integer first argument raises type_error(address, T).
# (An integer that names no record is undefined behaviour upstream (a wild pointer): not in the differential; pinned for the
# kernel in the last testset, a KNOWN DIFFERENCE with swipl, which has no answer.)
# Mutants: tools/mutants/FASTREC.py.
using Test, LogicKernel
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

_rfr_rec(t, p) = _rf("\$fast_record", t, p)
_rfr_get(p, t) = _rf("\$fast_recorded", p, t)

function _rfr_clauses()
    X, Y, Z, P, Q, R, A, B, T = (_rv(k) for k in 1:9)
    return Tuple{_R, Union{Nothing, _R}}[
        # the variables of a record: one variable met twice is one, and fresh at every read
        (
            _rf("fr1", R),
            _rconj(
                _rfr_rec(_rf("f", X, Y, X, _rs("a"), _rg(1), _rg("s"), _rg(1.5)), P),
                _rfr_get(P, R)
            )
        ),
        (
            _rf("fr2", R),
            _rconj(_rfr_rec(_rf("f", X, Y), P), _rfr_get(P, A), _rfr_get(P, B),
                _rf("=", A, _rf("f", _rg(1), Z)), _rf("=", B, _rf("f", Z, _rg(2))),
                _rf("=", R, _rf("r", A, B)))
        ),
        # the original stays what it was: unbound after a record and a read
        (
            _rf("fr3", R),
            _rconj(_rfr_rec(_rf("f", X), P), _rfr_get(P, A), _rf("=", A, _rf("f", _rg(1))),
                _rf(";", _rf("->", _rf("var", X), _rf("=", R, _rs("original_unbound"))),
                    _rf("=", R, _rs("original_bound"))))
        ),
        # a record is a copy: binding the original after it does not reach the record
        (
            _rf("fr4", R),
            _rconj(_rfr_rec(_rf("f", X, Y), P), _rf("=", X, _rg(7)), _rfr_get(P, R))
        ),
        # bound variables are seen through
        (
            _rf("fr5", R),
            _rconj(_rf("=", X, _rf("g", Y)), _rf("=", Y, _rg(1)),
                _rfr_rec(_rf("f", X, Z, Y), P), _rfr_get(P, R))
        ),
        # atomic terms, a string, the empty list, a list sharing a variable
        (_rf("fr6", R), _rconj(_rfr_rec(_rs("a"), P), _rfr_get(P, R))),
        (_rf("fr7", R), _rconj(_rfr_rec(_rg("hello"), P), _rfr_get(P, R))),
        (_rf("fr8", R), _rconj(_rfr_rec(_rnil(), P), _rfr_get(P, R))),
        (
            _rf("fr9", R),
            _rconj(_rfr_rec(_rlist(X, Y, X, _rg(1)), P), _rfr_get(P, R))
        ),
        (_rf("fr10", R), _rconj(_rfr_rec(X, P), _rfr_get(P, R))),
        # the record's variable is fresh at each read: unifying the two reads makes them one
        (
            _rf("fr11", R),
            _rconj(_rfr_rec(_rf("f", X), P), _rfr_get(P, A), _rfr_get(P, B),
                _rf(";", _rf("->", _rf("==", A, B), _rf("=", R, _rs("same"))),
                    _rf("=", R, _rs("distinct"))))
        ),
        # two records are two pointers; the same pointer is read twice
        (
            _rf("fr12", R),
            _rconj(_rfr_rec(_rf("f", X), P), _rfr_rec(_rf("f", X), Q),
                _rf(";", _rf("->", _rf("==", P, Q), _rf("=", R, _rs("same"))),
                    _rf("=", R, _rs("distinct"))))
        ),
        # the pointer is an integer
        (
            _rf("fr13", R),
            _rconj(_rfr_rec(_rf("f", X), P),
                _rf(";", _rf("->", _rf("integer", P), _rf("=", R, _rs("integer"))),
                    _rf("=", R, _rs("other"))))
        ),
        # a second argument that is no pointer: the unification fails
        (_rf("fr14", R), _rconj(_rfr_rec(_rf("f", X), _rs("a")), _rf("=", R, _rs("yes")))),
        # the second argument of $fast_recorded/2 is unified with the copy: it fails when it does not unify
        (
            _rf("fr15", R),
            _rconj(
                _rfr_rec(_rf("f", X), P),
                _rfr_get(P, _rf("g", _rg(1))),
                _rf("=", R, _rs("no"))
            )
        ),
        (
            _rf("fr16", R),
            _rconj(
                _rfr_rec(_rf("f", X), P),
                _rfr_get(P, _rf("f", _rg(1))),
                _rf("=", R, _rs("ok"))
            )
        ),
        # the first argument of $fast_recorded/2: type_error(address, T), or the instantiation error
        (_rf("er1", R), _rfr_get(_rs("a"), R)),
        (_rf("er2", R), _rfr_get(T, R)),
        (_rf("er3", R), _rfr_get(_rf("f", _rs("a")), R)),
        (_rf("er4", R), _rfr_get(_rg("s"), R)),
        (_rf("er5", R), _rfr_get(_rnil(), R))
    ]
end

function _rfr_goals()
    X = _rv(51)
    goals = _R[_rf("fr$i", X) for i in 1:16]
    append!(goals, _R[_rf("er$i", X) for i in 1:5])
    return goals
end

@testset "\$fast_record/2 and \$fast_recorded/2 equal swipl's" begin
    clauses = _rfr_clauses()
    goals = _rfr_goals()
    db = _rdb(clauses)
    ours = String[]
    for g in goals
        for (a, det) in _rcall(db, g; at=(qid, k) -> (@test _rpools_live(db.ld)))
            push!(ours, a * (det ? " det" : " nondet"))
        end
        push!(ours, "end")
    end
    @test count(==("end"), ours) == length(goals)
    @test count(startswith("exception("), ours) == 5            # er1..er5
    @test count(endswith(" det"), ours) >= 19
    if _R_SWIPL
        theirs = _rswipl(clauses, goals)
        @test ours == theirs
        if ours != theirs
            k = findfirst(i -> i > length(theirs) || ours[i] != theirs[i], eachindex(ours))
            @info "first difference" k ours[something(k, 1)] get(
                theirs, something(k, 1), "—"
            )
        end
    elseif _R_SWIPL_REQUIRED
        @test false
    end
end

# The kernel's own registry (white box: no query can see it): `$fast_record/2` appends to `gd.fastheap_refs` and hands out the
# number, the first 1, the second 2 (upstream: the address, never 0); `$fast_recorded/2` reads the number back.
@testset "the fast heap registry: numbers, one record per call" begin
    ld = LK.PL_local_data{_R}(LK.PL_global_data{_R}())
    gd = LK._query_gd(ld)
    ctx = LK.foreign_context{_R}(0, UInt(0), nothing)
    @test isempty(gd.fastheap_refs)
    fid = LK.PL_open_foreign_frame(ld)
    t0 = LK.PL_new_term_refs(ld, 2)
    for k in 1:2
        LK.putSlotValue!(ld, t0 + 1, _rf("f", _rv(60 + k), _rv(60 + k)))
        LK.putSlotValue!(ld, t0 + 2, _rv(70 + k))
        @test LK.pl_fast_record2_va(ld, t0, 2, ctx) == LK.FTRUE
        @test length(gd.fastheap_refs) == k
        @test LK.compareStandard(lk_answer(ld, t0 + 1), mk_pointer(_R, Int64(k)), true) == 0   # A2: slot t0 + 2
    end
    # read the second back: a compound f(V, V), the two arguments one variable
    t1 = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t1 + 1, mk_pointer(_R, Int64(2)))
    LK.putSlotValue!(ld, t1 + 2, _rv(80))
    @test LK.pl_fast_recorded2_va(ld, t1, 2, ctx) == LK.FTRUE
    out = lk_answer(ld, t1 + 1)                             # term reference t1 + 1 = slot t1 + 2 (A2)
    @test kind(out) === EXPR && nchildren(out) == 3
    @test LK.compareStandard(child(out, 2), child(out, 3), true) == 0
    LK.PL_close_foreign_frame(ld, fid)
end

# KNOWN DIFFERENCE with swipl, pinned at the kernel's answer: an integer that names no record. Upstream casts it to a
# `fastheap_term *` and dereferences it (undefined behaviour: no answer to compare with); the kernel raises
# type_error(address, N) as `$fast_recorded/2` does for a non-integer. The number 0 is upstream's NULL: the same.
@testset "an integer that names no record: type_error(address, N) (kernel only)" begin
    clauses = Tuple{_R, Union{Nothing, _R}}[
        (_rf("nr1", _rv(1)), _rfr_get(_rg(0), _rv(1))),
        (_rf("nr2", _rv(1)), _rfr_get(_rg(1), _rv(1))),
        (_rf("nr3", _rv(1)), _rfr_get(_rg(-5), _rv(1)))
    ]
    db = _rdb(clauses)
    for (i, n) in enumerate((0, 1, -5))
        r = _rcall(db, _rf("nr$i", _rv(51)))
        @test r == [("exception(type_error(address,$n))", true)]
    end
end
