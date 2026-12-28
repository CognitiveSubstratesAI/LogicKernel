# ORIGINAL: the lock order of the shared answer tables and the failing path of `claim_answer_table` (audit D-1621 item 6) — pl-tabling.c
# `claim_answer_table` (:11991-12070 at swipl-devel 18168e629eab); no swipl-devel test counterpart.
# test/core_lang/test_s13es_lock_order.jl
#   * lo (LOCK ORDER): the shared-table mutex (`gd.tabling_cvar`), then a stripe (`gd.tries_stripes`), then the shared pool's own leaf lock.
#     The main task holds one of the three, a second task runs the operation, and what the second task holds while it waits is read: a held
#     lock that the main task does not hold is held by that task.
#   * pr: the operations on private tables finish while the main task holds the mutex, every stripe and the shared pool's lock.
#   * cl: `compile_trie` fails inside `claim_answer_table` because `assertDefinition!` refuses the clause (the test marks the predicate
#     trie_gen_compiled/2, which then holds a normal clause, as an SSU predicate): false, a permission_error, the mutex free for another task.
#     The other failing answer of `compile_trie` (the atom `error`) has no row: it needs a resource error inside `compile_trie_node`.
#   * Every wait is bounded (`timedwait`) and ends in a failed test. The expected values are hand-written from the code and the C.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13ES); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the locks are those of the trie and tabling layers, built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LO = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"The stripe of the edge set `set` (pl-idgset.c:82-83), as test_th1_idgset.jl's `_th_stripe_index`."
_lo_stripe(gd, set) =
    gd.tries_stripes.locks[Int(((objectid(set) % UInt64) * 0x9e3779b97f4a7c15) >> 56) + 1]

"Whether a task other than this one can take `l` now (a ReentrantLock is re-entrant in its own task)."
function _lo_free_elsewhere(l::ReentrantLock)::Bool
    return fetch(Threads.@spawn begin
        got = trylock(l)
        got && unlock(l)
        got
    end)
end

"""
Run `f()` on another task while this one holds the locks `held`; wait at most `bound` seconds for it to end or for `reached()`, then read
`observe()`, release, and wait for the end. Answers (what `f` answered or `nothing`, whether `f` ended while the locks were held, `observe()`).
"""
function _lo_hold(f, held, reached, bound, observe)
    foreach(lock, held)
    local t, early, seen
    try
        started = Threads.Atomic{Int}(0)
        t = Threads.@spawn begin
            started[] = 1
            f()
        end
        @test timedwait(() -> started[] == 1, 30.0; pollint=0.005) === :ok
        timedwait(() -> istaskdone(t) || reached(), bound; pollint=0.005)
        seen = observe()
        early = istaskdone(t)
    finally
        foreach(unlock, reverse(held))
    end
    ended = timedwait(() -> istaskdone(t), 30.0; pollint=0.005) === :ok
    @test ended
    return (ended ? fetch(t) : nothing), early, seen
end

"A fresh trie with its IDG node; `shared`: flagged TRIE_ISSHARED before the node is made, so it is in the database's registry."
function _lo_node(ld, shared::Bool)
    tr = LK.trie_create(_LO)
    shared && (tr.flags |= LK.TRIE_ISSHARED)
    n = LK.idg_new(ld, tr)::LK.idg_node{_LO}
    tr.IDG = n
    return tr, n
end

"A database with the shared pool, one shared child with one edge (so the next edge needs a block from the pool) and a second parent."
function _lo_shared()
    gd = LK.PL_global_data{_LO}()
    ld = LK.PL_local_data{_LO}(gd)
    @test LK.shared_variant_table_create(gd, ld) !== nothing     # makes gd.tabling_node_pool, with its own lock
    pool = (@atomic :acquire gd.tabling_node_pool).lock::ReentrantLock
    _, p1 = _lo_node(ld, true)
    _, p2 = _lo_node(ld, true)
    _, c = _lo_node(ld, true)
    @test LK.idg_add_child(ld, p1, c, 0, 0)
    mutex = gd.tabling_cvar.lock
    stripe = _lo_stripe(gd, c.affected)
    return (; gd, ld, p2, c, mutex, stripe, pool)
end

@testset "lo01: idg_add_child of a shared child waits for the mutex first: no stripe and no pool lock held meanwhile" begin
    s = _lo_shared()
    r, early, seen = _lo_hold(
        () -> LK.idg_add_child(s.ld, s.p2, s.c, 0, 0), [s.mutex], () -> false, 0.5,
        () -> (islocked(s.stripe), islocked(s.pool))
    )
    @test !early
    @test seen == (false, false)
    @test r === true
    @test !islocked(s.mutex) && !islocked(s.stripe) && !islocked(s.pool)
end

@testset "lo02: idg_add_child waits for the stripe with the mutex held and the pool lock free" begin
    s = _lo_shared()
    r, early, seen = _lo_hold(
        () -> LK.idg_add_child(s.ld, s.p2, s.c, 0, 0), [s.stripe], () -> false, 0.5,
        () -> (islocked(s.mutex), islocked(s.pool))
    )
    @test !early
    @test seen == (true, false)
    @test r === true
    @test !islocked(s.mutex) && !islocked(s.stripe) && !islocked(s.pool)
end

@testset "lo03: idg_add_child waits for the pool lock with the mutex and the stripe held" begin
    s = _lo_shared()
    r, early, seen = _lo_hold(
        () -> LK.idg_add_child(s.ld, s.p2, s.c, 0, 0), [s.pool],
        () -> islocked(s.mutex) && islocked(s.stripe), 10.0,
        () -> (islocked(s.mutex), islocked(s.stripe))
    )
    @test !early
    @test seen == (true, true)
    @test r === true
    @test !islocked(s.mutex) && !islocked(s.stripe) && !islocked(s.pool)
end

@testset "lo04: idg_new of a shared table takes the mutex, then the pool lock" begin
    s = _lo_shared()
    tr = LK.trie_create(_LO)
    tr.flags |= LK.TRIE_ISSHARED
    # the mutex held: the pool is not touched
    r, early, seen = _lo_hold(
        () -> LK.idg_new(s.ld, tr) !== nothing, [s.mutex], () -> false, 0.5,
        () -> islocked(s.pool)
    )
    @test !early && seen == false && r === true
    # the pool held: the mutex is held while the node is charged
    r, early, seen = _lo_hold(
        () -> LK.idg_new(s.ld, tr) !== nothing, [s.pool], () -> islocked(s.mutex), 10.0,
        () -> islocked(s.mutex)
    )
    @test !early && seen == true && r === true
    @test !islocked(s.mutex) && !islocked(s.pool)
end

@testset "pr01: private tables take no lock: they finish while the mutex, every stripe and the shared pool lock are held" begin
    gd = LK.PL_global_data{_LO}()
    ld = LK.PL_local_data{_LO}(gd)
    @test LK.shared_variant_table_create(gd, ld) !== nothing
    held = ReentrantLock[
        gd.tabling_cvar.lock; collect(gd.tries_stripes.locks);
        (@atomic :acquire gd.tabling_node_pool).lock
    ]
    tr = LK.trie_create(_LO)
    r, early, _ = _lo_hold(held, () -> false, 30.0, () -> nothing) do
        claimed = LK.claim_answer_table(ld, tr, 0)
        _, p1 = _lo_node(ld, false)
        _, p2 = _lo_node(ld, false)
        ct, c = _lo_node(ld, false)
        edges = LK.idg_add_child(ld, p1, c, 0, 0) && LK.idg_add_child(ld, p2, c, 0, 0)
        made = LK.with_new_idg(a -> true, ld, ct)
        (claimed, edges, made)
    end
    @test early
    @test r == (true, true, true)
    @test tr.tid == 0
end

const _LO_PROGRAM = raw"""
:- table sp/1 as shared.
sp(a).
sp(b).
sp(c).
go0 :- sp(_), fail.
go0.
"""

"The program consulted and `go0` run once: the database, the engine and the complete shared table of `sp(_)`."
function _lo_load()
    f = joinpath(realpath(mktempdir()), "lockorder.pl")
    write(f, _LO_PROGRAM)
    gd = LK.PL_global_data{_LO}()
    ld = LK.PL_local_data{_LO}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    proc = LK.isCurrentProcedure(sym_key(lk_sym(_LO, :go0)), 0, LK.MODULE_user(gd))
    fid = LK.PL_open_foreign_frame(ld)
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
        LK.PL_new_term_ref(ld)
    )
    t = Threads.@spawn LK.PL_next_solution(gd, ld, qid)
    @test timedwait(() -> istaskdone(t), 60.0) === :ok
    rc = fetch(t)
    @test rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    vt = gd.tries[gd.tabling_variant_table]
    tables = [LK.value_trie(gd, n.value) for n in vt.nodes if n.value != 0]
    @test length(tables) == 1
    return gd, ld, tables[1]
end

@testset "cl01: claim_answer_table: a refused compile gives false, the exception, and leaves the mutex free for another task" begin
    gd, ld, a = _lo_load()
    @test (a.flags & LK.TRIE_ISSHARED) != 0 && (a.flags & LK.TRIE_COMPLETE) != 0
    @test a.tid == 0 && a.value_count > 0
    def = gd.procedures_trie_gen_compiled2.definition
    mutex = gd.tabling_cvar.lock

    # control: the helper sees a held mutex, and the unmarked predicate takes the clause
    lock(mutex)
    try
        @test !_lo_free_elsewhere(mutex)
    finally
        unlock(mutex)
    end
    a.clause = LK.word(0)
    clref = Ref(LK.word(0))
    @test LK.claim_answer_table(ld, a, 0, clref)
    @test clref[] != 0 && clref[] == a.clause
    @test def.impl_clauses.number_of_clauses > 0
    @test _lo_free_elsewhere(mutex)

    # the predicate holds a normal clause and is marked SSU: the next normal clause is refused
    a.clause = LK.word(0)
    def.flags |= LK.P_SSU_DET
    clref[] = LK.word(0)
    @test ld.exception_term == 0
    @test !LK.claim_answer_table(ld, a, 0, clref)
    @test _lo_free_elsewhere(mutex)
    @test clref[] == 0 && a.clause == 0 && a.tid == 0
    @test ld.exception_term != 0
    ball = lk_answer(ld, ld.exception_term)
    @test lk_name(child(ball, 1)) == :error
    formal = child(ball, 2)
    @test lk_name(child(formal, 1)) == :permission_error
    @test lk_name(child(formal, 2)) == :assert && lk_name(child(formal, 3)) == :procedure
    pi = child(formal, 4)
    @test lk_name(child(pi, 2)) == :trie_gen_compiled && lk_value(child(pi, 3)) == 2
end
