# ORIGINAL: the lock order of the shared answer tables and the release of their mutexes while tables are created, completed, abandoned and
# abolished (audit D-1623 item 5b) — pl-tabling.c at swipl-devel 18168e629eab; no swipl-devel test counterpart. The two checks of
# test_s13es_lock_order.jl, applied to the operations of test_shared_tables_swipl.jl.
# test/core_lang/test_s13lockt.jl
#   * Oracle (lt01, lt02): each row `rN(R)` of `_LT_PROGRAM` has its answer in `_LT_ROWS`, printed by the pin's swipl (10.1.20): an exception
#     leaving a shared table, a failing one, abolishing one and all tables, between calls and during an evaluation.
#   * lt02..lt07 (RELEASE): after success, failure and an exception, and after direct calls of each branch, the shared-table mutex, the trie
#     table's lock, every stripe and the shared pool's lock are free.
#   * lo (LOCK ORDER): as test_s13es_lock_order.jl: the mutex (`gd.tabling_cvar`) before the trie table's lock, a stripe and the pool's lock.
#     The main task holds one, a second task runs the operation, and what the second task holds while it waits is read.
#   * No row for the unlocked push into the shared variant trie (open, with the audit): no two tasks evaluate at once here.
#   * Every wait is bounded (`timedwait`) and ends in a failed test. lt03..lt07: the expected values are hand-written from the code and the C.
# UNVERIFIED on the kernel: nothing in this file was run when it was written (edit-only, S13LOCKT); the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the locks are those of the trie and tabling layers, built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _LT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _LT_PROGRAM = raw"""
:- dynamic n/2.
n(se, 0). n(sp, 0). n(sa, 0). n(st, 0).
bump(P) :- retract(n(P,N)), N1 is N+1, assertz(n(P,N1)).
abc(a). abc(b). abc(c).
s(G, L) :- findall(G, G, L0), msort(L0, L).

:- table se/1 as shared.
se(X) :- bump(se), abc(X), ( X == b -> throw(oops) ; true ).
:- table sp/1 as shared.
sp(X) :- bump(sp), abc(X).
:- table sn/1 as shared.
sn(_) :- fail.
:- table sa/1 as shared.
sa(X) :- bump(sa), abc(X), ( X == a -> abolish_all_tables ; true ).
:- table st/1 as shared.
st(X) :- bump(st), abc(X), ( X == a -> abolish_table_subgoals(st(_)) ; true ).

% an exception leaves the table: it is abandoned and evaluated again
r1([E1,E2,N]) :-
    catch((s(se(_),_), E1=none), E1, true), catch((s(se(_),_), E2=none), E2, true), n(se,N).
% another thread does not wait for the abandoned table
r2([S,N]) :-
    catch(s(se(_),_), oops, true),
    thread_create(catch(s(se(_),_), oops, true), Id, []), thread_join(Id, S), n(se,N).
% a table without answers
r3([L1,L2]) :- s(sn(_),L1), s(sn(_),L2).
% one table abolished, then all of them
r4([L1,L2,N]) :- s(sp(_),L1), abolish_table_subgoals(sp(_)), s(sp(_),L2), n(sp,N).
r5([L1,L2,N]) :- s(sp(_),L1), abolish_all_tables, s(sp(_),L2), n(sp,N).
% abolished while it is being evaluated: it completes, then goes
r6([L1,L2,N]) :- s(sa(_),L1), s(sa(_),L2), n(sa,N).
r7([L1,L2,N]) :- s(st(_),L1), s(st(_),L2), n(st,N).
c0 :- s(sp(_), _).
"""

const _LT_ROWS = [
    ("r1", "[oops,oops,2]"),
    ("r2", "[true,2]"),
    ("r3", "[[],[]]"),
    ("r4", "[[sp(a),sp(b),sp(c)],[sp(a),sp(b),sp(c)],2]"),
    ("r5", "[[sp(a),sp(b),sp(c)],[sp(a),sp(b),sp(c)],2]"),
    ("r6", "[[sa(a),sa(b),sa(c)],[sa(a),sa(b),sa(c)],2]"),
    ("r7", "[[st(a),st(b),st(c)],[st(a),st(b),st(c)],2]")
]

function _lt_file()
    f = joinpath(realpath(mktempdir()), "lockt.pl")
    write(
        f,
        _LT_PROGRAM * join(["c$(r[2:end]) :- $r(R), R == $a.\n" for (r, a) in _LT_ROWS])
    )
    return f
end

function _lt_load()
    gd = LK.PL_global_data{_LT}()
    ld = LK.PL_local_data{_LT}(gd)
    st, _ = LK.load_file!(gd, ld, _lt_file())
    @test st === :ok
    return gd, ld
end

"`name`/0 called once, on a task of its own: \"true\", \"false\", \"exception\" or \"timeout\"."
function _lt_ask(gd, ld, name::String)::String
    t = Threads.@spawn begin
        proc = LK.isCurrentProcedure(
            sym_key(lk_sym(_LT, Symbol(name))), 0, LK.MODULE_user(gd)
        )
        fid = LK.PL_open_foreign_frame(ld)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc,
            LK.PL_new_term_ref(ld)
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            "true"
        else
            rc == LK.PL_S_EXCEPTION ? "exception" : "false"
        end
    end
    timedwait(() -> istaskdone(t), 60.0) === :ok || return "timeout"
    return fetch(t)
end

"The answer tables of the shared variant table."
function _lt_tables(gd)
    vt = gd.tries[gd.tabling_variant_table]
    return [LK.value_trie(gd, n.value) for n in vt.nodes if n.value != 0]
end

"Whether the trie table's lock, every stripe and the shared pool's lock are free (called when no task runs)."
function _lt_leaves_free(gd)::Bool
    pool = @atomic :acquire gd.tabling_node_pool
    return !islocked(gd.tries.lock) && !any(islocked, gd.tries_stripes.locks) &&
           (pool === nothing || !islocked(pool.lock))
end

"Whether the mutex and every lock under it are free."
_lt_free(gd)::Bool = !islocked(gd.tabling_cvar.lock) && _lt_leaves_free(gd)

"""
Run `f()` on another task while this one holds the locks `held`; wait at most `bound` seconds for it to end or for `reached()`, then read
`observe()`, release, and wait for the end. Answers (what `f` answered or `nothing`, whether `f` ended while the locks were held, `observe()`).
As `_lo_hold` of test_s13es_lock_order.jl.
"""
function _lt_hold(f, held, reached, bound, observe)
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

"A fresh database with the complete shared table of `sp(_)`."
function _lt_table()
    gd, ld = _lt_load()
    @test _lt_ask(gd, ld, "c0") == "true"
    tables = _lt_tables(gd)
    @test length(tables) == 1
    a = tables[1]
    @test (a.flags & LK.TRIE_ISSHARED) != 0 && (a.flags & LK.TRIE_COMPLETE) != 0
    return gd, ld, a
end

@testset "lt01: swipl answers the rows as pinned (live)" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    if swipl === nothing
        @info "S13LOCKT DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here (the kernel is compared with the pinned answers)."
        # without swipl the pins are all there is: one for each row predicate of the program, in its order
        @test first.(_LT_ROWS) ==
            [m[1] for m in eachmatch(r"^(r\d+)\("m, _LT_PROGRAM)]
    else
        for (r, _) in _LT_ROWS
            g = "consult('$(_lt_file())'),(c$(r[2:end])->write(yes);write(no)),halt"
            cmd = `$swipl -q -f none -F none -g $g`
            @test (r, read(pipeline(cmd; stdin=devnull, stderr=devnull), String)) ==
                (r, "yes")
        end
    end
end

@testset "lt02: the rows as swipl; after success, failure and an exception every lock is free and no table has an owner" begin
    for (r, _) in _LT_ROWS
        gd, ld = _lt_load()
        @test (r, _lt_ask(gd, ld, "c$(r[2:end])")) == (r, "true")
        @test (r, _lt_free(gd)) == (r, true)
        @test (r, all(a -> a.tid == 0, _lt_tables(gd))) == (r, true)
    end
end

@testset "lt03: the operations on a complete shared table leave every lock free" begin
    gd, ld, a = _lt_table()
    @test LK.complete_answer_clause(ld, a) == a.clause
    @test _lt_free(gd)
    @test LK.shared_variant_table_create(gd, ld) === gd.tries[gd.tabling_variant_table]
    @test _lt_free(gd)
    vt = gd.tries[gd.tabling_variant_table]
    other = LK.trie_create(_LT)
    @test LK.install_shared_table(gd, vt, a.variant, other) === a    # the variant has a table: the early return
    @test _lt_free(gd)
    @test LK.abolish_table(ld, a)
    @test (a.flags & LK.TRIE_COMPLETE) == 0 && a.tid == 0
    @test _lt_free(gd)
    @test LK.destroy_answer_trie(ld, a)
    @test a.tid == 0
    @test _lt_free(gd)
end

@testset "lt04: COMPLETE_WORKLIST releases the mutex when its code throws" begin
    gd, ld, a = _lt_table()
    @test_throws ErrorException LK.COMPLETE_WORKLIST(ld, a) do
        error("thrown by the owner's code")
    end
    @test _lt_free(gd)
end

@testset "lt05: a shared table waits for the mutex first: no lock under it is held meanwhile" begin
    gd, ld, a = _lt_table()
    mutex = gd.tabling_cvar.lock
    vt = gd.tries[gd.tabling_variant_table]
    other = LK.trie_create(_LT)
    ran = Ref(false)
    operations = [
        ("abolish_table", () -> LK.abolish_table(ld, a)),
        ("destroy_answer_trie", () -> LK.destroy_answer_trie(ld, a)),
        ("COMPLETE_WORKLIST", () -> LK.COMPLETE_WORKLIST(() -> (ran[] = true), ld, a)),
        ("install_shared_table", () -> LK.install_shared_table(gd, vt, a.variant, other))
    ]
    for (name, f) in operations
        ran[] = false                                    # COMPLETE_WORKLIST's code sets it, once it has the mutex
        _, early, seen = _lt_hold(
            f, [mutex], () -> false, 0.5, () -> (_lt_leaves_free(gd), ran[])
        )
        @test (name, early) == (name, false)
        @test (name, seen) == (name, (true, false))
        @test (name, _lt_free(gd)) == (name, true)
        @test ran[] == (name == "COMPLETE_WORKLIST")    # with the mutex free, its code ran
    end
end

@testset "lt06: creating the shared variant table: the mutex, then the trie table's lock" begin
    gd = LK.PL_global_data{_LT}()
    ld = LK.PL_local_data{_LT}(gd)
    mutex = gd.tabling_cvar.lock
    # the mutex held: nothing is made and nothing else is taken
    r, early, seen = _lt_hold(
        () -> LK.shared_variant_table_create(gd, ld) !== nothing, [mutex], () -> false,
        0.5,
        () ->
            (islocked(gd.tries.lock), (@atomic :acquire gd.tabling_node_pool) === nothing)
    )
    @test !early && seen == (false, true) && r === true
    @test _lt_free(gd)

    gd = LK.PL_global_data{_LT}()
    ld = LK.PL_local_data{_LT}(gd)
    mutex = gd.tabling_cvar.lock
    # the trie table's lock held: the mutex is held while the trie is registered
    r, early, seen = _lt_hold(
        () -> LK.shared_variant_table_create(gd, ld) !== nothing, [gd.tries.lock],
        () -> islocked(mutex), 10.0, () -> islocked(mutex)
    )
    @test !early && seen == true && r === true
    @test _lt_free(gd)
end

@testset "lt07: abolishing a table another thread owns marks it and releases the mutex" begin
    gd, ld, a = _lt_table()
    owner = LK.PL_thread_self(ld) + 1
    a.tid = owner
    @test LK.abolish_table(ld, a)
    @test (a.flags & LK.TRIE_ABOLISH_ON_COMPLETE) != 0
    @test (a.flags & LK.TRIE_COMPLETE) != 0 && a.tid == owner
    @test _lt_free(gd)
    a.tid = 0
end
