# ORIGINAL: SMALLGAP5 — pl-wam.c `debug_yield` and `is_yieled_exception` (white-box), and the three pl-atom.c names declared
# equivalent: `static_assert` (the PL_blob_t layout), `track_atom` (`$track_atom/2`, O_DEBUG_ATOMGC) and
# `atom_generator_create_key` (no test yet: `atom_generator` is on wip/atomgap1 only).
# test/core_lang/test_smallgap5.jl — on every term type:
#   * `debug_yield(ld, port)` (pl-wam.c:2436): the port is stored, `saveWakeup(…, true)` opens a frame (flags 0 with nothing
#     pending, the EXCEPTION flag with a ball pending and the ball cleared), the query frame's `yield_term` is
#     `YIELD_TERM_DEBUG`, the status `PL_S_YIELD_DEBUG`; `PL_open_query` sets `yield_term` and `yield_wstate.fid` to 0 on a reused
#     pool record;
#   * `is_yieled_exception(ld, ex)` (pl-wam.c:2899): true only at the exception port and for the ball set aside;
#     it calls `wakeup_state_exception` (SMALLGAP3, wip/smallgap3 ace99ec01): this file needs that branch below it;
#   * the (c) rows: `$track_atom/2` is undefined in swipl 10.1.20 (evidence/SMALLGAP5/probe_track_atom.pl) and in the kernel;
#     `PL_blob_t` has no `reserved` fields for a layout check to guard.
# Expected values of the (c) rows are swipl 10.1.20's, re-run LIVE when swipl is on PATH; the yield rows are hand-written from
# pl-wam.c at the pin (swipl has no Prolog-visible yield port).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

"A database with one fact `sg5_goal`, and the goal."
function _sg5_db()
    db = _rdb([(_rs("sg5_goal"), nothing)])
    return db, _rs("sg5_goal")
end

@testset "debug_yield: the port, the saved state, YIELD_TERM_DEBUG, PL_S_YIELD_DEBUG" begin
    @test LK.PL_S_YIELD_DEBUG == 254
    @test LK.YIELD_TERM_FOREIGN == -1 && LK.YIELD_TERM_DEBUG == -2
    db, g = _sg5_db()
    ld = db.ld
    @test ld.trace_yield_port == 0
    ran = Ref(0)
    _rcall(
        db, g;
        at=(qid, k) -> begin
            ran[] += 1
            qf = ld.queries[ld.query]
            @test qf.yield_term == 0 && qf.yield_wstate.fid == 0
            # nothing pending: forceframe opens a frame, flags 0
            rc = LK.debug_yield(ld, LK.CALL_PORT)
            @test rc == LK.PL_S_YIELD_DEBUG
            @test ld.trace_yield_port == Int(LK.CALL_PORT) == 1
            @test qf.yield_term == LK.YIELD_TERM_DEBUG
            @test qf.yield_wstate.fid != 0 && qf.yield_wstate.flags == 0
            LK.restoreWakeup(ld, qf.yield_wstate)
            # a ball pending: set aside (EXCEPTION flag), the pending ball cleared; restoreWakeup puts it back
            ex = LK.PL_new_term_ref(ld)
            @test LK.PL_unify_atomic(ld, ex, _rs("boom"))
            @test !LK.PL_raise_exception(ld, ex)
            rc = LK.debug_yield(ld, LK.EXCEPTION_PORT)
            @test rc == LK.PL_S_YIELD_DEBUG
            @test ld.trace_yield_port == Int(LK.EXCEPTION_PORT) == 256
            @test qf.yield_wstate.flags == LK.WAKEUP_STATE_EXCEPTION
            @test ld.exception_term == 0
            LK.restoreWakeup(ld, qf.yield_wstate)
            @test ld.exception_term != 0
            LK.PL_clear_exception(ld)
            # the last port stays: the debugger reads it when the query resumes
            @test ld.trace_yield_port == 256
            qf.yield_term = LK.YIELD_TERM_DEBUG             # left set: the next query must reset it
        end
    )
    @test ran[] == 1
    # PL_open_query on the reused pool record: qf->yield.term = 0, qf->yield.wstate.fid = 0
    _rcall(
        db, g;
        at=(qid, k) -> begin
            qf = ld.queries[ld.query]
            @test qf.yield_term == 0
            @test qf.yield_wstate.fid == 0
        end
    )
end

@testset "is_yieled_exception: only at the exception port, only for the ball set aside" begin
    db, g = _sg5_db()
    ld = db.ld
    _rcall(
        db, g;
        at=(qid, k) -> begin
            ex = LK.PL_new_term_ref(ld)
            @test LK.PL_unify_atomic(ld, ex, _rs("boom"))
            other = LK.PL_new_term_ref(ld)
            @test LK.PL_unify_atomic(ld, other, _rs("bang"))
            # no yield yet: the port is NO_PORT
            @test !LK.is_yieled_exception(ld, ex)
            @test !LK.PL_raise_exception(ld, ex)
            LK.debug_yield(ld, LK.EXCEPTION_PORT)
            @test LK.is_yieled_exception(ld, ex)            # the same atom as the ball set aside
            @test !LK.is_yieled_exception(ld, other)        # another ball
            ld.trace_yield_port = Int(LK.CALL_PORT)         # another port: never
            @test !LK.is_yieled_exception(ld, ex)
            ld.trace_yield_port = Int(LK.EXCEPTION_PORT)
            LK.restoreWakeup(ld, ld.queries[ld.query].yield_wstate)
            LK.PL_clear_exception(ld)
            # EXCEPTION port, but nothing was set aside (flags 0, no exception pending when yielding)
            LK.debug_yield(ld, LK.EXCEPTION_PORT)
            @test !LK.is_yieled_exception(ld, ex)
            LK.restoreWakeup(ld, ld.queries[ld.query].yield_wstate)
        end
    )
end

"swipl's answer to the probe goal `Goal` (printed with `format`), or nothing when swipl is not on PATH."
function _sg5_swipl(goal::String)::Union{Nothing, String}
    sw = Sys.which("swipl")
    sw === nothing && return nothing
    return read(`$sw -q -g $goal -t halt`, String)
end

@testset "track_atom (declared equivalent): \$track_atom/2 is undefined, as in a release swipl" begin
    # swipl 10.1.20 (evidence/SMALLGAP5/probe_track_atom.out): current=no, defined=no, call -> existence_error(procedure, '$track_atom'/2)
    live = _sg5_swipl(
        "( catch(current_predicate(system:'\$track_atom'/2),_,fail) -> format(\"cur=yes~n\") ; format(\"cur=no~n\") )," *
        "catch(call('\$track_atom'(x,[])), error(E,_), (format(\"err=~q~n\", [E])))"
    )
    live === nothing ||
        @test live == "cur=no\nerr=existence_error(procedure,'\$track_atom'/2)\n"
    db, _ = _sg5_db()
    @test LK.isCurrentProcedure(
        sym_key(_rs("\$track_atom")), 2, LK.MODULE_system(db.gd)
    ) === nothing
    @test !("\$track_atom" in [e.predicate_name for e in LK.PL_predicates_from_atom])
    @test !("track_atom" in [e.predicate_name for e in LK.PL_predicates_from_atom])
    goal = _rf(
        "catch", _rf("\$track_atom", _rs("x"), _rnil()), _rf("error", _rv(1), _rv(2)),
        _rs("true")
    )
    ans = _rcall(db, goal)
    @test length(ans) == 1
    # the harness writes the answer as write_canonical does (ignore_ops): swipl 10.1.20 prints
    # error(existence_error(procedure,/('$track_atom',2)),context(:(system,/(catch,3)),_)) for it
    @test occursin("existence_error(procedure,/('\$track_atom',2))", ans[1][1])
end

@testset "static_assert (declared equivalent): PL_blob_t keeps no reserved words a layout check could guard" begin
    # pl-atom.c:233 asserts sizeof(reserved) + 5*sizeof(size_t) == 8*sizeof(void*) on the C struct (foreign ABI); the Julia
    # record is the type's identity plus the four hook slots (src/SWI-Prolog.jl, `struct PL_blob_t`; MUTEX1 added the
    # slots, test_mutex1.jl r01 asserts all six): flags and name first, no reserved words, the statistics live in the database
    @test fieldnames(LK.PL_blob_t)[1:2] == (:flags, :name)
    @test !(:reserved in fieldnames(LK.PL_blob_t))
    b = LK.PL_blob_t(LK.PL_BLOB_TEXT, "sg5")
    @test b.flags == LK.PL_BLOB_TEXT && b.name == "sg5"
end

@testset "API_STUB (declared equivalent): the one PL_open_foreign_frame(ld) opens and closes nested frames" begin
    # pl-wam.c:366 `API_STUB(fid_t)(PL_open_foreign_frame)(void)` is the macro that makes upstream's exported no-LD wrapper of
    # `PL_open_foreign_frame()`; the Julia function takes `ld` itself (src/pl-wam.jl:646), so there is one function, not two
    db, _ = _sg5_db()
    ld = db.ld
    top0 = ld.lTop
    f1 = LK.PL_open_foreign_frame(ld)
    @test f1 != 0
    f2 = LK.PL_open_foreign_frame(ld)
    @test f2 > f1                                   # nested: the newer frame is above
    @test ld.lTop > top0
    LK.PL_close_foreign_frame(ld, f2)
    LK.PL_close_foreign_frame(ld, f1)
    @test ld.lTop == f1                             # lTop = (LocalFrame) fr: the frame's base
end
