# ORIGINAL: rows of the wait-for graph of the threads of shared tables (pl-tabling.c:12073-12230 at the pin, swipl-devel 18168e62, 10.1.20,
# `#ifdef O_PLMT`: register_waiting, unregister_waiting, thread_waits_for_trie, stat_deadlock, is_deadlock, wait_for_table_to_complete) and
# `cv_wait` (pl-thread.h:379). Group: tabwait.
#   * The graph functions are unit rows on a hand-built state: `trie.tid` (the owner thread of a shared table) and `gd.tabling_waiting` are set
#     by the test, because the kernel's tables are never shared yet (`claim_answer_table` and `take_trie` are TH1's).
#   * The two-thread cycle row (tw04) has swipl's numbers: probe_deadlock.pl (evidence/TABWAIT1, swipl 10.1.20, 5 of 6 runs) answers
#     `a deadlock=2 wait=0; b deadlock=1 wait=1` for thread 1 owning a/0 and waiting for b/0 and thread 2 owning b/0 and asking for a/0: the
#     asked table counts itself once and every table of the chain once. A sixth run answered 8 and 4 (retries of the same cycle): the pin is the
#     single pass.
#   * The `$trie_property` wait and deadlock branches read the counters: swipl answers 0 and 0 for a fresh trie (probe_stats.pl).
#   * KNOWN DIFFERENCE (named): `wait_for_table_to_complete`'s interrupted branch (`CV_INTR` and `PL_handle_signals() < 0`) needs a signal
#     raised in a thread; no row reaches it.
#   * UNVERIFIED on the kernel (nothing was compiled when these rows were written): every kernel answer; the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — the graph functions read the trie records and the global data only; the `$trie_property` rows ride the
# term layer through the FLI (unify, get, the trie blobs)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TW = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_tws(x) = lk_sym(_TW, Symbol(x))

"A fresh database, its local data, and `n` empty tries owned by the threads in `tids`."
function _tw_state(tids::Vector{Int})
    gd = LK.PL_global_data{_TW}()
    ld = LK.PL_local_data{_TW}(gd)
    ts = LK.trie{_TW}[]
    for tid in tids
        t = LK.trie_create(_TW)
        t.tid = tid
        push!(ts, t)
    end
    return gd, ld, ts
end

@testset "tw01: register_waiting, thread_waits_for_trie, unregister_waiting (pl-tabling.c:12098-12150)" begin
    gd, ld, (a, b) = _tw_state([2, 3])
    @test isempty(gd.tabling_waiting)                                  # GD->tabling.waiting is NULL at the start
    @test LK.thread_waits_for_trie(gd, 2) === nothing
    @test LK.thread_waits_for_trie(gd, 0) === nothing
    @test LK.thread_waits_for_trie(gd, -1) === nothing
    @test LK.register_waiting(gd, 3, a) === nothing
    @test LK.thread_waits_for_trie(gd, 3) === a
    @test LK.thread_waits_for_trie(gd, 2) === nothing                  # a lower thread id, no entry
    @test LK.thread_waits_for_trie(gd, 1) === nothing
    @test LK.thread_waits_for_trie(gd, 9) === nothing                  # beyond the array
    @test LK.register_waiting(gd, 2, b) === nothing
    @test LK.thread_waits_for_trie(gd, 2) === b && LK.thread_waits_for_trie(gd, 3) === a
    @test LK.register_waiting(gd, 3, b) === nothing                    # a thread waits for one table: the entry is replaced
    @test LK.thread_waits_for_trie(gd, 3) === b
    @test LK.unregister_waiting(gd, 3, b) === nothing
    @test LK.thread_waits_for_trie(gd, 3) === nothing
    @test LK.thread_waits_for_trie(gd, 2) === b                        # the other thread's entry stays
    @test LK.register_waiting(gd, 4, b) === nothing                    # exactly one past the end: the array grows by one
    @test LK.thread_waits_for_trie(gd, 4) === b &&
        LK.thread_waits_for_trie(gd, 3) === nothing
    @test LK.register_waiting(gd, 40, a) === nothing                   # the array grows for a high thread id
    @test LK.thread_waits_for_trie(gd, 40) === a &&
        LK.thread_waits_for_trie(gd, 39) === nothing
    @test LK.thread_waits_for_trie(gd, 2) === b
    # must-fail variant: the table a thread waits for is not the one of another thread
    @test LK.thread_waits_for_trie(gd, 40) !== b
end

@testset "tw02: is_deadlock is false without a cycle and leaves the counters alone (pl-tabling.c:12184-12203)" begin
    gd, ld, (a, b, c) = _tw_state([2, 3, 0])
    @test LK.is_deadlock(gd, a) == false                               # nobody waits
    LK.register_waiting(gd, 2, c)                                      # thread 2 waits for c, which has no owner (tid 0)
    @test LK.is_deadlock(gd, a) == false
    LK.unregister_waiting(gd, 2, c)
    LK.register_waiting(gd, 2, b)                                      # thread 2 waits for b (owner 3); thread 3 waits for nothing
    @test LK.is_deadlock(gd, a) == false                               # a chain, no cycle: 2 -> 3 -> (nothing)
    @test LK.is_deadlock(gd, b) == false
    @test (a.stats_deadlock, b.stats_deadlock, c.stats_deadlock) == (0, 0, 0)
end

@testset "tw03: a thread that waits for a table it owns is a deadlock; the table counts twice (pl-tabling.c:12184-12203)" begin
    gd, ld, (a,) = _tw_state([2])
    LK.register_waiting(gd, 2, a)
    @test LK.is_deadlock(gd, a) == true
    @test a.stats_deadlock == 2                                        # the asked table, then once as the chain entry of thread 2
end

@testset "tw04: the two-thread cycle of swipl's probe_deadlock.pl: a deadlock=2, b deadlock=1 (pl-tabling.c:12150-12203)" begin
    gd, ld, (a, b) = _tw_state([2, 3])                                 # thread 2 owns a, thread 3 owns b
    LK.register_waiting(gd, 2, b)                                      # thread 2 waits for b
    LK.register_waiting(gd, 3, a)                                      # thread 3 asks for a: is_deadlock(a)
    @test LK.is_deadlock(gd, a) == true
    @test (a.stats_deadlock, b.stats_deadlock) == (2, 1)               # swipl: `a deadlock=2 ...; b deadlock=1 ...`
    @test (a.stats_wait, b.stats_wait) == (0, 0)                       # is_deadlock does not count a wait: claim_answer_table does
    # a longer cycle: 2 owns a, waits for b; 3 owns b, waits for c; 4 owns c, asks for a
    gd, ld, (a, b, c) = _tw_state([2, 3, 4])
    LK.register_waiting(gd, 2, b)
    LK.register_waiting(gd, 3, c)
    LK.register_waiting(gd, 4, a)
    @test LK.is_deadlock(gd, a) == true
    @test (a.stats_deadlock, b.stats_deadlock, c.stats_deadlock) == (2, 1, 1)
    # the walk stops at the first thread that waits for nothing: no cycle through 3
    gd, ld, (a, b, c) = _tw_state([2, 3, 4])
    LK.register_waiting(gd, 2, b)
    LK.register_waiting(gd, 4, a)                                      # 3 waits for nothing
    @test LK.is_deadlock(gd, a) == false
    @test (a.stats_deadlock, b.stats_deadlock, c.stats_deadlock) == (0, 0, 0)
end

@testset "tw05: stat_deadlock counts the asked table and the chain, and stops at an owner of 0 or at its own thread (pl-tabling.c:12158-12181)" begin
    gd, ld, (a, b, c) = _tw_state([2, 3, 0])
    LK.register_waiting(gd, 2, b)                                      # a's owner waits for b; b's owner waits for c, whose tid is 0
    LK.register_waiting(gd, 3, c)
    @test LK.stat_deadlock(gd, a) === nothing
    @test (a.stats_deadlock, b.stats_deadlock, c.stats_deadlock) == (1, 1, 1)   # c is counted, then tid 0 ends the walk
    LK.stat_deadlock(gd, a)
    @test (a.stats_deadlock, b.stats_deadlock, c.stats_deadlock) == (2, 2, 2)
    gd, ld, (a, b) = _tw_state([2, 3])
    @test LK.stat_deadlock(gd, a) === nothing                          # no one waits: only a
    @test (a.stats_deadlock, b.stats_deadlock) == (1, 0)
end

@testset "tw06: wait_for_table_to_complete returns after the owner clears tid and signals (pl-tabling.c:12205-12225, pl-thread.h:379)" begin
    gd, ld, (a,) = _tw_state([2])
    cv = gd.tabling_cvar
    done = Ref(false)
    t0 = time()
    lock(cv)                                                           # the caller holds LOCK_SHARED_TABLE
    task = @async begin
        sleep(0.4)                                                     # longer than the 0.25 s slice of `cv_wait`: one spurious wake first
        lock(cv)
        try
            a.tid = 0
            done[] = true
            notify(cv; all=true)                                       # cv_broadcast(&GD->tabling.cvar)
        finally
            unlock(cv)
        end
    end
    rc = try
        LK.wait_for_table_to_complete(ld, a)
    finally
        unlock(cv)
    end
    wait(task)
    @test rc == true
    @test done[] && a.tid == 0
    @test time() - t0 >= 0.35                                          # it waited through the spurious wake: the loop tests `tid` again
    # a table with no owner still waits one slice (a do-while): then returns true
    gd, ld, (b,) = _tw_state([0])
    t1 = time()
    lock(gd.tabling_cvar)
    rc = try
        LK.wait_for_table_to_complete(ld, b)
    finally
        unlock(gd.tabling_cvar)
    end
    @test rc == true && time() - t1 >= 0.2
end

@testset "tw07: cv_wait is cv_timedwait without a queue: CV_MAYBE after the 0.25 s slice (pl-thread.h:379)" begin
    gd, ld, _ = _tw_state(Int[])
    lock(gd.tabling_cvar)
    t0 = time()
    rc = try
        LK.cv_wait(ld, gd.tabling_cvar)
    finally
        unlock(gd.tabling_cvar)
    end
    @test rc == LK.CV_MAYBE
    @test time() - t0 >= 0.2
    # signalled: CV_READY
    lock(gd.tabling_cvar)
    task = @async begin
        sleep(0.05)
        lock(gd.tabling_cvar)
        try
            notify(gd.tabling_cvar; all=true)
        finally
            unlock(gd.tabling_cvar)
        end
    end
    rc = try
        LK.cv_wait(ld, gd.tabling_cvar)
    finally
        unlock(gd.tabling_cvar)
    end
    wait(task)
    @test rc == LK.CV_READY
end

# tw08: `$trie_property(T, wait(N))` and `deadlock(N)` read the counters. swipl: 0 and 0 for a fresh trie (probe_stats.pl, evidence/TABWAIT1);
# the kernel after the counters are set: the numbers (no swipl row: a counter set by hand has no swipl counterpart here, the live counters are
# the probe_deadlock.pl numbers of tw04).
const _TW_PROGRAM = raw"""
tw_new :- trie_new(T), nb_setval(tw_trie, T).
tw_props(A) :- nb_getval(tw_trie, T),
    findall(P-V, ( member(P, [wait, deadlock]), Q =.. [P, V0], ( '$trie_property'(T, Q) -> V = V0 ; V = none ) ), L),
    format(atom(A), "~q", [L]).
"""

function _tw_ask(gd, ld, name::String, arity::Int)::String
    proc = LK.isCurrentProcedure(sym_key(_tws(name)), arity, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return "$name undefined"
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, arity)
    if arity == 1
        LK.putSlotValue!(ld, a + 1, mk_var(_TW, LK.fresh_var_keys!(1)), LK.PutVarMap())
    end
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    ans = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        if arity == 1
            t = lk_answer(ld, a)                                # the term reference of the one argument
            kind(t) === SYM ? sym_text(t) : "not an atom"
        else
            "true"
        end
    else
        rc == LK.PL_S_EXCEPTION ? "exception" : "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return ans
end

@testset "tw08: \$trie_property wait and deadlock read the trie's counters (pl-trie.c:4322-4324)" begin
    f = joinpath(mktempdir(), "tabwait1.pl")
    write(f, _TW_PROGRAM)
    gd = LK.PL_global_data{_TW}()
    ld = LK.PL_local_data{_TW}(gd)
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    @test _tw_ask(gd, ld, "tw_new", 0) == "true"
    @test _tw_ask(gd, ld, "tw_props", 1) == "[wait-0,deadlock-0]"      # swipl: [wait-0,deadlock-0]
    tr = last(gd.tries)                                                # the trie tw_new made
    tr.stats_wait = 3
    tr.stats_deadlock = 5
    @test _tw_ask(gd, ld, "tw_props", 1) == "[wait-3,deadlock-5]"
    tr.stats_deadlock = 0
    @test _tw_ask(gd, ld, "tw_props", 1) == "[wait-3,deadlock-0]"      # the two properties are not swapped
end

if Sys.which("swipl") !== nothing
    @testset "the pinned counters of a fresh trie are swipl's, live (tabwait1)" begin
        out = read(
            pipeline(
                addenv(
                    `swipl -q -g "trie_new(T), findall(P-V, (member(P,[wait,deadlock]), Q=..[P,V], ('\$trie_property'(T,Q)->true;V=none)), L), print(L), nl, halt"`,
                    "LC_ALL" => "C"
                );
                stdin=devnull,
                stderr=devnull
            ),
            String
        )
        @test chomp(out) == "[wait-0,deadlock-0]"
    end
end
