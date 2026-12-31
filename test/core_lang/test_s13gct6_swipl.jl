# ORIGINAL: LK-ONLY — clause GC beside running engines (S13GCT6): the frames and the predicate references of another thread keep the
# clauses it can still see (pl-proc.c `pl_garbage_collect_clauses`, pl-gc.c `markPredicatesInEnvironments`, pl-thread.c
# `pushPredicateAccessObj`, `popPredicateAccess`, `markAccessedPredicates`, `forThreadLocalDataUnsuspended`), swipl-devel 18168e629eab.
# allow-new-artifact: S13GCT6, the white-box cases of step S2 of the clause GC plan, asked for by the step's brief
# test/core_lang/test_s13gct6_swipl.jl
#   * Rows g1-g3: the values are swipl 10.1.20's for this program (`set_prolog_gc_thread(false)` first). The threads meet by messages.
#   * The rows on the blocks and the lock are hand-written from the C: no goal reads them. Every wait there is bounded.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-gc.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _S6 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _S6_PROGRAM = raw"""
:- dynamic(f/1).
:- dynamic(tick/0).
fill :- retractall(f(_)), forall(member(X, [1,2,3,4,5]), assertz(f(X))).
stop(M, 1) :- !, thread_send_message(M, at1), thread_get_message(go).
stop(_, _).
enum(call, X) :- f(X).
enum(clause, X) :- clause(f(X), true).
enum(retract, X) :- retract(f(X)).
worker(How, M) :- findall(X, (enum(How, X), stop(M, X)), L), thread_send_message(M, seen(L)).
collected(N) :- assertz(tick), garbage_collect_clauses, ( '$get_predicate_attribute'(user:f(_), erased_clauses, N) -> true ; N = 0 ).
g(How, r(L, During, After)) :- fill, thread_self(M), thread_create(worker(How, M), Id, []), thread_get_message(at1),
    retractall(f(_)), collected(During), thread_send_message(Id, go), thread_get_message(seen(L)), thread_join(Id, _), collected(After).
g1 :- g(call, R), R == r([1,2,3,4,5], 5, 0).
g2 :- g(clause, R), R == r([1,2,3,4,5], 5, 0).
g3 :- g(retract, R), R == r([1,2,3,4,5], 5, 0).
dirty :- fill, retractall(f(_)).
limited(G) :- catch((G, fail), error(representation_error(W), _), W == 'predicate references').
l1 :- limited(clause(f(_), _)).
l2 :- limited(retract(f(_))).
l3 :- limited(retractall(f(_))).
l4 :- limited(nth_clause(f(_), _, _)).
"""

function _s6_load()
    f = joinpath(realpath(mktempdir()), "s13gct6.pl")
    write(f, _S6_PROGRAM)
    gd = LK.PL_global_data{_S6}()
    ld = LK.PL_local_data{_S6}(gd)
    ld.GD = gd
    st, _ = LK.load_file!(gd, ld, f)
    st === :ok || error("the consult failed")
    return gd, ld
end

_s6_proc(gd, name, arity) =
    LK.isCurrentProcedure(sym_key(lk_sym(_S6, Symbol(name))), arity, LK.MODULE_user(gd))

function _s6_holds(gd, ld, name)
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS,
        _s6_proc(gd, name, 0), LK.PL_new_term_ref(ld)
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
end

_s6_done(t::Task, secs) = timedwait(() -> istaskdone(t), secs; pollint=0.01) === :ok

"Whether `f()` on another task waits while this one holds the scan lock of `ld`; it must end once the lock is free."
function _s6_waits(f, ld)
    local task, waited
    lock(ld.scan_lock)
    try
        task = Threads.@spawn f()
        waited = !_s6_done(task, 2.0)
    finally
        unlock(ld.scan_lock)
    end
    @test _s6_done(task, 60)
    return waited
end

@testset "clauses another thread enumerates outlive a clause GC: $g" for g in
                                                                         ("g1", "g2", "g3")
    gd, ld = _s6_load()
    @test _s6_holds(gd, ld, g)
end

@testset "the predicate references are blocks that do not move" begin
    gd, ld = _s6_load()
    refs = ld.predicate_references
    f = _s6_proc(gd, "f", 1).definition
    other = _s6_proc(gd, "fill", 0).definition
    @test length(refs) == 0
    block1 = refs.blocks[1]
    for _ in 1:20
        LK.pushPredicateAccessObj!(ld, gd, f)
    end
    @test length(refs) == 20
    @test refs.blocks[1] === block1
    @test [length(b) for b in refs.blocks if b !== nothing] == [1, 2, 4, 8, 16]
    @test all(i -> LK.def_ref(refs, i).predicate === f, 1:20)
    r = LK.pushPredicateAccessObj!(ld, gd, other)
    @test LK.def_ref(refs, 21) === r && r.generation == LK.global_generation(gd)
    LK.popPredicateAccess!(ld, f)                       # out of order: the entry above moves down
    @test length(refs) == 20
    @test LK.def_ref(refs, 20) === r && LK.def_ref(refs, 19).predicate === f
    LK.popPredicateAccess!(ld, other)
    @test length(refs) == 19 && LK.def_ref(refs, 20).predicate === nothing
    @test LK.popNPredicateAccess!(ld, 19) == 0
    @test all(i -> LK.def_ref(refs, i).predicate === nothing, 1:20)
end

# pl-thread.c:8655: from 2^20 - 1000 references on the push is refused, from 2^20 on while an exception is processed. swipl 10.1.20 answers
# representation_error('predicate references') for 1047600 open clause/2 calls and none for 1047570; here the top is set by hand.
@testset "the number of predicate references is limited" begin
    gd, ld = _s6_load()
    refs = ld.predicate_references
    f = _s6_proc(gd, "f", 1).definition
    @test length(refs.blocks) == LK.MAX_BLOCKS
    most = (1 << 20) - 1001
    @atomic refs.top = most - 1
    @test LK.pushPredicateAccessObj!(ld, gd, f).predicate === f
    @test length(refs) == most && LK.def_ref(refs, most).predicate === f
    ld.exception_processing = true
    @test LK.pushPredicateAccessObj!(ld, gd, f).predicate === f
    @atomic refs.top = (1 << 20) - 1
    @test LK.pushPredicateAccessObj!(ld, gd, f).predicate === nothing
    ld.exception_processing = false
    LK.PL_clear_exception(ld)
    @atomic refs.top = most
    @test LK.pushPredicateAccessObj!(ld, gd, f).predicate === nothing
    @test length(refs) == most                          # nothing was pushed
    @test ld.exception_term != 0                        # and the error is pending
    LK.PL_clear_exception(ld)
    @atomic refs.top = 0
    # a caller fails with the error: clause/2, retract/1, retractall/1 and nth_clause/3
    for goal in ("l1", "l2", "l3", "l4")
        @atomic refs.top = most
        @test _s6_holds(gd, ld, goal)
        @test length(refs) == most
        @atomic refs.top = 0
    end
end

@testset "the scan lock: a push takes none, growth and an out-of-order pop do" begin
    gd, ld = _s6_load()
    f = _s6_proc(gd, "f", 1).definition
    other = _s6_proc(gd, "fill", 0).definition
    # the first calls compile: not under the lock
    LK.pushPredicateAccessObj!(ld, gd, f)
    LK.popPredicateAccess!(ld, f)
    LK._resize_local!(ld, length(ld.slots))
    LK._more_frames!(ld, 1)
    @test !_s6_waits(() -> LK.pushPredicateAccessObj!(ld, gd, f), ld)
    @test !_s6_waits(() -> LK.pushPredicateAccessObj!(ld, gd, other), ld)
    @test _s6_waits(() -> LK.popPredicateAccess!(ld, f), ld)
    @test !_s6_waits(() -> LK.popPredicateAccess!(ld, other), ld)
    n = length(ld.frames)
    @test _s6_waits(() -> LK._resize_local!(ld, length(ld.slots)), ld)      # as grow_stacks: enterGC for every shift (S13ENTERGC)
    @test _s6_waits(() -> LK._more_frames!(ld, n + 1), ld)                  # the frame pool has no record left (S13POOL)
    @test length(ld.frames) > n
end

@testset "a transaction's start is marked; a frame gets the global generation" begin
    gd, ld = _s6_load()
    @test _s6_holds(gd, ld, "dirty")
    ddi = gd.procedures_dirty[_s6_proc(gd, "f", 1).definition]
    LK.ddi_reset!(ddi)
    LK.markPredicatesInEnvironments!(ld, gd)
    @test ddi.count == 0
    ld.transaction.gen_start = LK.gen_t(3)
    LK.markPredicatesInEnvironments!(ld, gd)
    ld.transaction.gen_start = LK.gen_t(0)
    @test ddi.count == 1 && ddi.access[1] == LK.gen_t(3)
    @test LK._membarrier() isa Bool
    LK.setGenerationFrame(gd, ld, 1)
    @test ld.frames[1].generation == LK.global_generation(gd)
end
