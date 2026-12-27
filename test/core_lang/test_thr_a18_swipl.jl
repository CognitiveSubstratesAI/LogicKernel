# ORIGINAL: LK-ONLY — the collector thread's request word and calls, `$gc_wait`/`$gc_clear`/`$gc_stop`, `cleanupThreads`, `PL_cleanup_fork` and the C stack guard of THR-A18 (pl-thread.c at swipl-devel 18168e62). Expected values from swipl 10.1.20 (queried): `'$gc_clear'("abort")` raises `domain_error(action, "abort")`, `'$gc_clear'(1)` raises `type_error(atom, 1)`, `'$gc_clear'(_)` raises `instantiation_error` (context `system:'$gc_clear'/1`); `'$gc_stop'` fails when no collector thread runs; `'$gc_clear'(garbage_collect_atoms)` succeeds. The request word, the ids of the collector thread, the thread table after its cleanup and the `c_stack_low` mark are fields that no Prolog goal reads, so those rows are hand-written from the C code (each testset names its functions and lines). `GCthread` does not start a thread here (its `pthread_create` is the failing branch): r06 pins that.
# allow-new-artifact: THR-A18, the test of gc_sig_request, signalGCThreadCond, gc_running, cancelGCThread, GCthread, $gc_wait, $gc_clear, $gc_stop, cleanupThreads, PL_cleanup_fork, stack_avail, require_c_stack and clear_low_c_stack (pl-thread.c)
# test/core_lang/test_thr_a18_swipl.jl — what THR-A18 added, checked on the code (pin 18168e62):
#   * the constants `GCREQUEST_*` (pl-thread.h:71-73), `PL_THREAD_CANCEL_*` (SWI-Prolog.h:1407-1410), `C_STACK_MIN` (pl-thread.h:617);
#   * the six `gc_*` members of `thread_state` and `PL_thread_info.c_stack_low`;
#   * `gc_sig_request` (7257), `signalGCThreadCond` (7273), `gc_running` (7286), `cancelGCThread` (7353), `GCthread` (7229);
#   * `$gc_wait` (7312), `$gc_clear` (7338), `$gc_stop` (7362);
#   * `cleanupThreads!` (1065), `PL_cleanup_fork` (977), `stack_avail`, `require_c_stack`, `clear_low_c_stack` (8795-8829).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set (as test/core_lang/test_thr_a17_swipl.jl)
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_key(name::Symbol) = LK.sym_key(_sym(name))

const _CTX = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)

# a term reference holding the atom `name`, the integer `n`, a fresh variable
function _ref_atom(ld, name::Symbol)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_atom(ld, t, _sym(name))
    return t
end
function _ref_int(ld, n::Int)::Int
    t = LK.PL_new_term_ref(ld)
    LK.PL_put_integer(ld, t, n)
    return t
end
_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# the formal part of the pending exception as texts, the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM && !LK.is_blob(c) ? LK.sym_text(c) : "<other>")
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# the text of the atom a term reference holds
_atom_text(ld, t::Int) = LK.sym_text(lk_answer(ld, t))

@testset "THR-A18 r01: constants and members (pl-thread.h:71-73, 617; SWI-Prolog.h:1407-1410)" begin
    @test (LK.GCREQUEST_AGC, LK.GCREQUEST_CGC, LK.GCREQUEST_ABORT) == (1, 2, 4)
    @test (LK.PL_THREAD_CANCEL_FAILED, LK.PL_THREAD_CANCEL_JOINED) == (0, 1)
    @test LK.PL_THREAD_CANCEL_MUST_JOIN == 2
    @test LK.C_STACK_MIN == 32 * 1024
    gd, ld = _gd_ld()
    ts = gd.thread
    @test ts.gc_id == 0 && !ts.gc_starting && !ts.gc_initialized && ts.gc_requests == 0
    @test !islocked(ts.gc_mutex) && ts.gc_cond.lock === ts.gc_mutex
    @test ts.gc_mutex !== gd.thread.queueTable_mutex
    # the C stack is not low at the start, on the main record and on a made one; a mark is set in place, a record at a time
    main = ts.infos[1]
    i2 = LK.alloc_thread(gd)
    @test !main.c_stack_low && !i2.c_stack_low
    i2.c_stack_low = true
    @test i2.c_stack_low && !main.c_stack_low
    # a second database has a mutex and a request word of its own
    gd2, _ = _gd_ld()
    @test gd2.thread.gc_mutex !== ts.gc_mutex && gd2.thread.gc_cond !== ts.gc_cond
end

@testset "THR-A18 r02: gc_sig_request (pl-thread.c:7257-7270)" begin
    @test LK.gc_sig_request(LK.SIG_ATOM_GC) == LK.GCREQUEST_AGC
    @test LK.gc_sig_request(LK.SIG_CLAUSE_GC) == LK.GCREQUEST_CGC
    @test LK.gc_sig_request(LK.SIG_PLABORT) == LK.GCREQUEST_ABORT
    # any other signal is an assertion error (`assert(0)`)
    @test_throws AssertionError LK.gc_sig_request(LK.SIG_GC)
    @test_throws AssertionError LK.gc_sig_request(0)
    @test_throws AssertionError LK.gc_sig_request(LK.SIG_ATOM_GC + 1)
end

@testset "THR-A18 r03: signalGCThreadCond (pl-thread.c:7273-7283)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test LK.signalGCThreadCond(gd, 1, LK.SIG_ATOM_GC) === true
    @test ts.gc_requests == LK.GCREQUEST_AGC
    @test !islocked(ts.gc_mutex)
    # the requests accumulate, whatever thread id is named
    @test LK.signalGCThreadCond(gd, 99, LK.SIG_CLAUSE_GC) === true
    @test ts.gc_requests == (LK.GCREQUEST_AGC | LK.GCREQUEST_CGC)
    @test LK.signalGCThreadCond(gd, 0, LK.SIG_PLABORT) === true
    @test ts.gc_requests == 7
    # a request that is already there stays
    @test LK.signalGCThreadCond(gd, 1, LK.SIG_ATOM_GC) === true
    @test ts.gc_requests == 7
    # a signal that is no collector request leaves the word as it is and the mutex free
    @test_throws AssertionError LK.signalGCThreadCond(gd, 1, LK.SIG_GC)
    @test ts.gc_requests == 7 && !islocked(ts.gc_mutex)
    # another database is not touched
    gd2, _ = _gd_ld()
    @test gd2.thread.gc_requests == 0
    # a task that waits on the condition is woken (pthread_cond_signal)
    gd3, _ = _gd_ld()
    t3 = gd3.thread
    woke = Ref(false)
    waiter = @async begin
        lock(t3.gc_mutex)
        try
            wait(t3.gc_cond)
        finally
            unlock(t3.gc_mutex)
        end
        woke[] = true
    end
    yield()
    @test !woke[] && !istaskdone(waiter)
    LK.signalGCThreadCond(gd3, 1, LK.SIG_CLAUSE_GC)
    @test timedwait(() -> istaskdone(waiter), 30.0) === :ok
    @test woke[] && t3.gc_requests == LK.GCREQUEST_CGC
    # one signal wakes ONE of two waiting tasks (pthread_cond_signal, not a broadcast); a second signal wakes the other
    gd4, _ = _gd_ld()
    t4 = gd4.thread
    ws = [
        @async begin
            lock(t4.gc_mutex)
            try
                wait(t4.gc_cond)
            finally
                unlock(t4.gc_mutex)
            end
        end for _ in 1:2
    ]
    yield()
    @test !any(istaskdone, ws)
    LK.signalGCThreadCond(gd4, 1, LK.SIG_ATOM_GC)
    @test timedwait(() -> any(istaskdone, ws), 30.0) === :ok
    @test count(istaskdone, ws) == 1
    LK.signalGCThreadCond(gd4, 1, LK.SIG_ATOM_GC)
    @test timedwait(() -> all(istaskdone, ws), 30.0) === :ok
end

@testset "THR-A18 r04: gc_running (pl-thread.c:7286-7296)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test LK.gc_running(gd) == 0                         # GC_id is 0
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    ts.gc_id = 2
    @test LK.gc_running(gd) == 0                         # thread 2 is only RESERVED
    i2.status = LK.PL_THREAD_RUNNING
    @test LK.gc_running(gd) == 2
    ts.gc_id = 3
    @test LK.gc_running(gd) == 0                         # thread 3 is RESERVED: the id names thread 3, not 2
    i3.status = LK.PL_THREAD_RUNNING
    @test LK.gc_running(gd) == 3
    # a thread that ended
    for st in (
        LK.PL_THREAD_EXITED,
        LK.PL_THREAD_SUCCEEDED,
        LK.PL_THREAD_FAILED,
        LK.PL_THREAD_CREATED
    )
        i3.status = st
        @test LK.gc_running(gd) == 0
    end
    i3.status = LK.PL_THREAD_RUNNING
    # an id that is 0, below 0, past the table, or of a freed slot
    ts.gc_id = 0
    @test LK.gc_running(gd) == 0
    ts.gc_id = -1
    @test LK.gc_running(gd) == 0
    ts.gc_id = 4
    @test LK.gc_running(gd) == 0
    ts.gc_id = 3
    @test LK.gc_running(gd) == 3
    LK.free_thread_info(gd, i3)
    @test ts.infos[3] === nothing && LK.gc_running(gd) == 0
    # the main thread can be the collector's id (the id is not tested against 1)
    ts.gc_id = 1
    @test LK.gc_running(gd) == 1                         # thread 1 is RUNNING
end

@testset "THR-A18 r05: cancelGCThread (pl-thread.c:7353-7358)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test LK.cancelGCThread(gd, 2) == LK.PL_THREAD_CANCEL_MUST_JOIN
    @test ts.gc_requests == LK.GCREQUEST_ABORT && !islocked(ts.gc_mutex)
    ts.gc_requests = LK.GCREQUEST_AGC
    @test LK.cancelGCThread(gd, 7) == 2
    @test ts.gc_requests == (LK.GCREQUEST_AGC | LK.GCREQUEST_ABORT)
    @test LK.cancelGCThread(gd, 7) == LK.PL_THREAD_CANCEL_MUST_JOIN !=
        LK.PL_THREAD_CANCEL_FAILED
    @test ts.gc_requests == 5
end

@testset "THR-A18 r06: GCthread (pl-thread.c:7229-7255; no main engine is entered here, so the new thread fails to attach)" begin
    # the start is over: at once with one Julia thread, else when `GCmain` has failed to attach (S13GCT7; the live thread: test/thread/test_s13gct7_swipl.jl)
    over(ts) = timedwait(() -> !ts.gc_starting, 30.0) === :ok
    gd, ld = _gd_ld()
    ts = gd.thread
    # the first start: the request mutex and condition are marked made, the requests are kept, the start did not happen
    ts.gc_requests = 1
    @test LK.GCthread(gd) == 0
    @test over(ts)
    @test ts.gc_initialized && !ts.gc_starting && ts.gc_requests == 1 &&
        !islocked(ts.gc_mutex)
    # a later start clears the requests
    ts.gc_requests = 3
    @test LK.GCthread(gd) == 0
    @test over(ts)
    @test ts.gc_initialized && !ts.gc_starting && ts.gc_requests == 0
    # a collector thread that exists: its id, nothing touched
    gd2, _ = _gd_ld()
    t2 = gd2.thread
    t2.gc_id = 5
    t2.gc_requests = 3
    @test LK.GCthread(gd2) == 5
    @test !t2.gc_initialized && !t2.gc_starting && t2.gc_requests == 3
    # a start that is under way: nothing is done
    gd3, _ = _gd_ld()
    t3 = gd3.thread
    t3.gc_starting = true
    t3.gc_requests = 6
    @test LK.GCthread(gd3) == 0
    @test t3.gc_starting && !t3.gc_initialized && t3.gc_requests == 6
    # an id of 0 and a negative one both ask for a start
    gd4, _ = _gd_ld()
    gd4.thread.gc_id = -1
    gd4.thread.gc_requests = 2
    @test LK.GCthread(gd4) == -1
    @test over(gd4.thread)
    @test gd4.thread.gc_initialized && !gd4.thread.gc_starting &&
        gd4.thread.gc_requests == 2
end

@testset "THR-A18 r07: \$gc_wait (pl-thread.c:7312-7336)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # the request word as it stands: stop first, then the atom collection, then the clause collection
    for (req, name) in (
        (7, "abort"), (5, "abort"), (4, "abort"), (3, "garbage_collect_atoms"),
        (1, "garbage_collect_atoms"), (2, "garbage_collect_clauses"),
        (6, "abort"), (10, "garbage_collect_clauses")
    )
        ts.gc_requests = req
        t0 = _ref_var(ld)
        @test LK.pl_gc_wait1_va(ld, t0, 1, _CTX) == LK.FTRUE
        @test _atom_text(ld, t0) == name
        @test ts.gc_requests == req && !islocked(ts.gc_mutex)       # $gc_wait does not clear
    end
    # the answer must unify with the argument
    ts.gc_requests = 1
    @test LK.pl_gc_wait1_va(ld, _ref_atom(ld, Symbol("abort")), 1, _CTX) == LK.FFALSE
    @test LK.pl_gc_wait1_va(ld, _ref_atom(ld, :garbage_collect_atoms), 1, _CTX) == LK.FTRUE
    # with no request it waits for one (pthread_cond_wait), and answers what a signal brings
    gd2, ld2 = _gd_ld()
    t0 = _ref_var(ld2)
    waiter = @async LK.pl_gc_wait1_va(ld2, t0, 1, _CTX)
    yield()
    @test !istaskdone(waiter)
    LK.signalGCThreadCond(gd2, 1, LK.SIG_CLAUSE_GC)
    @test timedwait(() -> istaskdone(waiter), 30.0) === :ok
    @test fetch(waiter) == LK.FTRUE
    @test _atom_text(ld2, t0) == "garbage_collect_clauses"
end

@testset "THR-A18 r08: \$gc_clear (pl-thread.c:7338-7360; the errors are swipl 10.1.20's)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    ts.gc_requests = 7
    @test LK.pl_gc_clear1_va(ld, _ref_atom(ld, :garbage_collect_atoms), 1, _CTX) == LK.FTRUE
    @test ts.gc_requests == 6 && !islocked(ts.gc_mutex)
    @test LK.pl_gc_clear1_va(ld, _ref_atom(ld, :garbage_collect_clauses), 1, _CTX) ==
        LK.FTRUE
    @test ts.gc_requests == 4
    # a request that is not there stays absent; the stop bit is never cleared by a clear
    @test LK.pl_gc_clear1_va(ld, _ref_atom(ld, :garbage_collect_atoms), 1, _CTX) == LK.FTRUE
    @test ts.gc_requests == 4
    # other atoms: domain_error(action, A) (swipl: `'$gc_clear'("abort")`)
    @test LK.pl_gc_clear1_va(ld, _ref_atom(ld, Symbol("abort")), 1, _CTX) == LK.FFALSE
    @test _formal(ld) == ["domain_error", "action", "abort"]
    @test LK.pl_gc_clear1_va(ld, _ref_atom(ld, :foo), 1, _CTX) == LK.FFALSE
    @test _formal(ld) == ["domain_error", "action", "foo"]
    @test ts.gc_requests == 4
    # not an atom: type_error(atom, 1) (swipl); a variable: instantiation_error (swipl). `PL_get_atom_ex` raises it through
    # `PL_error(ERR_TYPE, ATOM_atom, t)`, which answers instantiation_error for a variable `t` (pl-error.c:176-177: `PL_is_variable(actual)`)
    @test LK.pl_gc_clear1_va(ld, _ref_int(ld, 1), 1, _CTX) == LK.FFALSE
    @test _formal(ld) == ["type_error", "atom", "<other>"]
    @test LK.pl_gc_clear1_va(ld, _ref_var(ld), 1, _CTX) == LK.FFALSE
    @test _formal(ld) == ["instantiation_error"]
    @test ts.gc_requests == 4
    # both bits at once are cleared one call at a time, the other word bits are kept
    ts.gc_requests = 15
    LK.pl_gc_clear1_va(ld, _ref_atom(ld, :garbage_collect_atoms), 1, _CTX)
    @test ts.gc_requests == 14
    LK.pl_gc_clear1_va(ld, _ref_atom(ld, :garbage_collect_clauses), 1, _CTX)
    @test ts.gc_requests == 12
end

@testset "THR-A18 r09: \$gc_stop (pl-thread.c:7362-7370; swipl: fails when no collector thread runs)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test LK.pl_gc_stop0_va(ld, 0, 0, _CTX) == LK.FFALSE
    @test ts.gc_requests == 0
    # a collector thread that is registered but not running
    i2 = LK.alloc_thread(gd)
    ts.gc_id = 2
    @test LK.pl_gc_stop0_va(ld, 0, 0, _CTX) == LK.FFALSE && ts.gc_requests == 0
    # a running one is asked to stop, and the call succeeds
    i2.status = LK.PL_THREAD_RUNNING
    @test LK.pl_gc_stop0_va(ld, 0, 0, _CTX) == LK.FTRUE
    @test ts.gc_requests == LK.GCREQUEST_ABORT && !islocked(ts.gc_mutex)
    # asked again: the same
    @test LK.pl_gc_stop0_va(ld, 0, 0, _CTX) == LK.FTRUE && ts.gc_requests == 4
end

@testset "THR-A18 r10: cleanupThreads! (pl-thread.c:1065-1100)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    n0 = length(ts.queue_refs)                       # the queues of the boot files' load, destroyed
    q = LK.unlocked_message_queue_create(ld, _ref_atom(ld, :qa), 0)
    @test q isa LK.message_queue{_P} && ts.queue_table !== nothing
    @test !isempty(ts.thread_table) && length(ts.infos) == 3
    @test LK.mutex_create1(ld, _ref_atom(ld, :ma))
    nm = length(ts.mutex_refs)
    @test ts.mutex_table !== nothing && ts.mutex_refs[nm] !== nothing
    LK.free_thread_info(gd, i3)
    @test ts.free == [3]
    ts.gc_requests = 5
    ts.debug_classes[LK.sym_key(LK.mk_sym(_P, :worker))] = true
    live2 = i2.thread_data
    push!(ts.ld_free_list, live2)
    @test LK.cleanupThreads!(gd) === nothing
    # the queue table is gone and its queues are destroyed (the free_symbol hook ran)
    @test ts.queue_table === nothing
    @test !q.initialized && ts.queue_refs[n0 + 1] === nothing
    # the table of the user mutexes too (destroyHTableWP(GD->thread.mutexTable))
    @test ts.mutex_table === nothing && ts.mutex_refs[nm] === nothing
    # no slot is free in the table made next
    @test isempty(ts.free)
    # the alias table is empty, and no thread record is left; slot 1 reads "not ready"
    @test isempty(ts.thread_table)
    @test length(ts.infos) == 1 && ts.infos[1] === nothing
    # what the function does not name stays (the list of local data, the collector's words, the counters)
    @test length(ts.ld_free_list) == 1 && ts.gc_requests == 5 && ts.highest_id == 2
    # a second call is harmless
    @test LK.cleanupThreads!(gd) === nothing
    @test ts.queue_table === nothing && isempty(ts.thread_table)
    @test length(ts.infos) == 1 && ts.infos[1] === nothing
    # the table can be made again: initPrologThreads! makes the main thread (threads_ready was reset)
    LK.initPrologThreads!(gd)
    @test ts.infos[1] !== nothing && ts.infos[1].pl_tid == 1 && ts.highest_id == 1
    # the counters and the classes to debug start again (pl-thread.c:1043-1053)
    @test gd.statistics_threads_created == 1 && gd.statistics_thread_cputime == 0.0 &&
        isempty(ts.debug_classes)
    @test isempty(ts.thread_table) && ts.infos[1].symbol == 0       # the alias is PL_initialise's (pl-init.c:1607)
    @test LK.aliasThread!(ld, 1, _sym(:thread), _sym(:main))
    @test ts.thread_table[LK.sym_key(_sym(:main))] == ts.infos[1].symbol != 0
    # a database with no queue table: nothing to destroy
    gd2, _ = _gd_ld()
    @test LK.cleanupThreads!(gd2) === nothing        # the table the boot files' load made
    @test gd2.thread.queue_table === nothing
    @test LK.cleanupThreads!(gd2) === nothing
    @test gd2.thread.queue_table === nothing && gd2.thread.infos[1] === nothing
    # another database is not touched
    @test ts.infos[1] !== nothing
end

@testset "THR-A18 r11: PL_cleanup_fork (pl-thread.c:977-987)" begin
    gd, ld = _gd_ld()
    # the mask of this OS thread is empty afterwards: a signal that was blocked is not, for the program that is started (pl-thread.c:8794)
    old = Ref(LK.SigSet())
    LK.blockSignals(old)
    now = Ref(LK.SigSet())
    try
        LK.PL_cleanup_fork()
        LK._c_sigprocmask(LK.SIG_BLOCK, nothing, now)
    finally
        LK.unblockSignals(old)
    end
    @test now[] == LK.SigSet()
    # nothing of the database changes and no exception is raised
    @test gd.thread.infos[1] !== nothing && LK.PL_exception(ld, 0) == 0
    @test gd.thread.gc_requests == 0 && !gd.thread.infos[1].c_stack_low
end

@testset "THR-A18 r12: stack_avail, require_c_stack, clear_low_c_stack (pl-thread.c:8795-8829)" begin
    gd, ld = _gd_ld()
    main = gd.thread.infos[1]
    @test ld.thread_info === main
    # the task's stack is known: a real size (the kernel's own numbers: a task's stack is not a pthread's)
    @test 0 < LK.stack_avail(ld) < typemax(UInt)
    # a task of 4 MiB: what is left is below 4 MiB less the reserve; a task no larger than the reserve has nothing
    room(bytes) = fetch(schedule(Task(() -> LK.stack_avail(ld), bytes)))
    @test LK.C_STACK_RESERVE == 1 << 20
    @test 5 << 19 < room(4 << 20) <= 3 << 20
    @test room(1 << 20) === UInt(0)
    # a request that fits is met; the mark stays down and no error is raised
    for needed in (0, 1, LK.C_STACK_MIN)
        @test LK.require_c_stack(ld, needed) === true
    end
    @test !main.c_stack_low && LK.PL_exception(ld, 0) == 0
    # the low mark stays up while no more than C_STACK_MIN bytes are free
    main.c_stack_low = true
    fetch(schedule(Task(() -> LK.clear_low_c_stack(ld), 1 << 20)))
    @test main.c_stack_low
    main.c_stack_low = false
    # a request that does not fit raises the error and puts the mark up
    @test LK.require_c_stack(ld, typemax(UInt)) === false
    @test main.c_stack_low
    @test _formal(ld) == ["resource_error", "c_stack"]
    LK.PL_clear_exception(ld)
    @test !main.c_stack_low && LK.PL_exception(ld, 0) == 0
    # callProlog without C stack: false, and the pending exception is the answer in `ex` (pl-pro.c:490-496)
    fid = LK.PL_open_foreign_frame(ld)
    goal = _ref_atom(ld, Symbol("true"))
    ex = Ref(-1)
    call() = LK.callProlog(gd, ld, 0, goal, LK.PL_Q_CATCH_EXCEPTION, ex)
    @test call() === true && ex[] == 0
    @test fetch(schedule(Task(call, 1 << 20))) === false
    @test ex[] != 0 && ex[] == ld.exception_term && main.c_stack_low
    @test _formal(ld) == ["resource_error", "c_stack"]
    LK.PL_clear_exception(ld)
    LK.PL_close_foreign_frame(ld, fid)
    # a mark that is up: the request is met without a new error, the mark stays
    main.c_stack_low = true
    @test LK.require_c_stack(ld, typemax(UInt)) === true
    @test main.c_stack_low && LK.PL_exception(ld, 0) == 0
    # clear_low_c_stack puts the mark down (more than C_STACK_MIN is free)
    @test LK.clear_low_c_stack(ld) === nothing
    @test !main.c_stack_low
    # with the mark down it stays down
    @test LK.clear_low_c_stack(ld) === nothing
    @test !main.c_stack_low
    # the record of the engine's own thread is the one read and cleared
    i2 = LK.alloc_thread(gd)
    ld2 = i2.thread_data
    ld2.GD = gd
    @test ld2.thread_info === i2
    i2.c_stack_low = true
    main.c_stack_low = true
    LK.clear_low_c_stack(ld2)
    @test !i2.c_stack_low && main.c_stack_low
    @test LK.require_c_stack(ld2, 8) === true
    @test !i2.c_stack_low && main.c_stack_low
    # (the mark of the main thread is up, the one of this engine is down: the error comes)
    @test LK.require_c_stack(ld2, typemax(UInt)) === false
    @test i2.c_stack_low && main.c_stack_low &&
        _formal(ld2) == ["resource_error", "c_stack"]
    LK.clear_low_c_stack(ld)
    @test !main.c_stack_low
end
