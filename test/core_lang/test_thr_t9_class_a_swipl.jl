# ORIGINAL: LK-ONLY — thread_join/2, thread_detach/1, unify_thread_status, pthread_join_interruptible and exitPrologThreads! of THR-T9 (the second half of design row R5 (a)). Expected values are written from swipl-devel 18168e62's pl-thread.c (each testset names its lines) and boot/init.pl; swipl 10.1.20 was NOT asked (the step is edit-only), so every answer below is hand-written from the C and from the documented behaviour of thread_join/2 (status `true`, `false`, `exception(Ball)`, `exited(Term)`; a second join, a join of an unknown thread: `existence_error(thread, _)`; a join of the calling thread, of a detached thread or of a thread being joined: `permission_error(join, thread, _)`; a detach of a thread being joined: `permission_error(detach, thread, _)`): the first run on a machine with swipl should compare them. Nothing prints in a new thread (it has no standard streams yet).
# allow-new-artifact: THR-T9, the test of thread_join/2, thread_detach/1 and the end of a thread (design evidence/THREADS-SCOPE/core_design.md row R5 (a), second half)
# test/core_lang/test_thr_t9_class_a_swipl.jl — what THR-T9 added, checked on the code (pin 18168e62):
#   * `thread_join` (pl-thread.c:2913-2986): the permission and existence errors, the status, the freed record; `pthread_join_interruptible` (2888-2910);
#   * `thread_detach` (2989-3025) and the freeing of a detached thread's record (`freePrologThread!`);
#   * `unify_thread_status` (2698-2765) on every status; `thread_exit/1` (3027-3046) as the status `exited(Term)` of a join;
#   * `exitPrologThreads!` (1161-): the arm for a thread whose status is set and whose local data is not yet freed.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-incl.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database and its engine, attached to the calling task as the main thread, with an open foreign frame
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# the formal part of the pending exception as texts (a symbol as its name, any other child as "<other>"), the exception cleared (nothing: none pending)
function _formal(ld)::Union{Nothing, Vector{String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    f = LK.child(lk_answer(ld, ex), 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))                  # `instantiation_error` is an atom
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM && !LK.is_blob(c) ? LK.sym_text(c) : "<other>")   # a blob has no text
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# a predicate of src/pl-thread.jl on arguments given as term references (copied) or terms: `(true or false, first reference)`
const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_R) = LK.putSlotValue!(ld, dst + 1, x)
function _call(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    for (i, a) in enumerate(args)
        _put!(ld, t0 + i - 1, a)
    end
    rc = f(ld, t0, n, _CTX)
    @assert rc == LK.FTRUE || rc == LK.FFALSE
    return rc == LK.FTRUE, t0
end
_ans(ld, t::Int) = lk_answer(ld, t)

# the message of the context of the pending exception (the third child of `context(Pred, Msg)`), the exception kept (nothing: none pending)
function _ctxmsg(ld)
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    return LK.child(LK.child(lk_answer(ld, ex), 3), 3)
end

const _CREATE3 = LK.pl_thread_create3_va
const _JOIN = LK.pl_thread_join2_va
const _DETACH = LK.pl_thread_detach1_va
const _SEND2 = LK.pl_thread_send_message2_va

_opts(xs::_R...) = _rlist(xs...)

# create a thread running `goal`: `(ok, id reference, record)`; the record is the one in the slot handed out
# the id `alloc_thread` hands out next: the slot freed last, else the next one never used
_next_tid(gd)::Int =
    isempty(gd.thread.free) ? gd.thread.highest_allocated + 1 : last(gd.thread.free)
function _create(gd, ld, goal::_R, opts::_R)
    tid = _next_tid(gd)
    ok, t0 = _call(ld, _CREATE3, goal, _ref_var(ld), opts)
    return ok, t0 + 1, ok ? gd.thread.infos[tid] : nothing
end

# the task of a thread has ended (a bounded wait, not thread_join)
function _ended(info)::Bool
    t = info.task::Task
    timedwait(() -> istaskdone(t), 120.0) === :ok || return false
    return !istaskfailed(t)
end

# thread_join(Id, Status): `(ok, status term or nothing)`
function _join(ld, id)
    ok, t0 = _call(ld, _JOIN, id, _ref_var(ld))
    return ok, ok ? _ans(ld, t0 + 1) : nothing
end

# the record is released: its slot is empty and its status UNUSED
_freed(gd, info, tid::Int) =
    gd.thread.infos[tid] === nothing && info.status == LK.PL_THREAD_UNUSED

@testset "THR-T9 r01: thread_join/2 answers the status of the thread and frees it (pl-thread.c:2913-2986)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    cases = (
        (_rs("true"), _rs("true"), LK.PL_THREAD_SUCCEEDED),
        (_rs("fail"), _rs("false"), LK.PL_THREAD_FAILED),
        (_rf("throw", _rs("oops")), _rf("exception", _rs("oops")), LK.PL_THREAD_EXCEPTION),
        (
            _rf("thread_exit", _rf("done", _rg(1))),
            _rf("exited", _rf("done", _rg(1))),
            LK.PL_THREAD_EXITED
        )
    )
    for (i, (goal, answer, status)) in enumerate(cases)
        ok, idref, info = _create(gd, ld, goal, _opts(_rf("alias", _rs("j$i"))))
        @test ok
        tid = info.pl_tid
        tk = info.task::Task
        ok, st = _join(ld, idref)
        @test ok && lk_eq(st, answer)
        @test istaskdone(tk)                                    # the join waited for the end of the task
        @test _freed(gd, info, tid)
        # `joining_by` stays the joiner's: "keep joining_by: see discard_thread()" (pl-thread.c:3155 at 11.1.0)
        @test info.joining_by == LK.PL_thread_self(ld)
        @test info.return_value === nothing && info.goal === nothing
        @test !haskey(ts.thread_table, LK.sym_key(_rs("j$i")))  # the alias went with the record
        @test lk_lock_free(gd, LK.L_THREAD)
        # a second join: the thread is gone
        ok, _ = _join(ld, idref)
        @test !ok && _formal(ld) == ["existence_error", "thread", "j$i"]
    end
    @test gd.statistics_threads_finished == length(cases) && ts.highest_id == 1
    # an integer id (a thread without an alias)
    ok, idref, info = _create(gd, ld, _rs("true"), _rnil())
    tid = info.pl_tid
    ok, st = _join(ld, idref)
    @test ok && lk_eq(st, _rs("true")) && _freed(gd, info, tid)
    ok, _ = _join(ld, idref)
    @test !ok && _formal(ld) == ["existence_error", "thread", "<other>"]
    # the join returns after the wait of a thread that is still running: `thread_get_message(main, never, [timeout(0.3)])` fails after 0.3 s
    goal = _rf(
        "thread_get_message", _rs("main"), _rs("never"), _opts(_rf("timeout", _rg(0.3)))
    )
    t0 = time()
    ok, idref, info = _create(gd, ld, goal, _rnil())
    ok, st = _join(ld, idref)
    @test ok && lk_eq(st, _rs("false")) && time() - t0 >= 0.2
end

@testset "THR-T9 r02: thread_join/2 refuses what upstream refuses (pl-thread.c:2913-2945)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # (thread term, formal): the thread is named by something that is no thread
    rows = (
        (_rs("nosuch"), ["existence_error", "thread", "nosuch"]),
        (_rg(99), ["existence_error", "thread", "<other>"]),
        (_rg(0), ["existence_error", "thread", "<other>"]),
        (_rf("foo", _rg(1)), ["type_error", "thread", "<other>"]),
        (_rg(1.5), ["type_error", "thread", "<other>"]),
        (_rs("main"), ["permission_error", "join", "thread", "main"]),     # "Cannot join self"
        (_rg(1), ["permission_error", "join", "thread", "<other>"])        # the main thread by its id
    )
    for (t, formal) in rows
        ok, _ = _join(ld, t)
        @test !ok && _formal(ld) == formal
    end
    # the refusals leave nothing behind
    @test ts.infos[1].joining_by == 0 && lk_lock_free(gd, LK.L_THREAD)
    # a thread other than main joins itself (white-box: the engine is given the record of an ended thread as its own): the refusal is the test
    # `info === ld.thread_info` of pl-thread.c:2926, not the lack of a task (the main thread has none); the record of an ended thread would be joined
    ok, idref, info = _create(gd, ld, _rs("true"), _opts(_rf("alias", _rs("sj"))))
    @test ok && _ended(info)
    me = ld.thread_info
    ld.thread_info = info
    ok, _ = _join(ld, idref)
    ld.thread_info = me
    @test !ok
    msg = _ctxmsg(ld)
    @test msg !== nothing && lk_eq(msg, _rs("Cannot join self"))
    @test _formal(ld) == ["permission_error", "join", "thread", "sj"]
    @test info.joining_by == 0 && info.status == LK.PL_THREAD_SUCCEEDED
    ok, st = _join(ld, idref)                                           # joined as usual from the main thread
    @test ok && lk_eq(st, _rs("true"))
    # a thread being joined by another (white-box: the member that the join sets)
    ok, idref, info = _create(
        gd, ld, _rf("thread_get_message", _rs("go")), _opts(_rf("alias", _rs("w1")))
    )
    @test ok
    info.joining_by = 99
    ok, _ = _join(ld, idref)
    @test !ok
    msg = _ctxmsg(ld)
    @test msg !== nothing && lk_eq(msg, _rs("Already being joined"))   # pl-thread.c:2929
    @test _formal(ld) == ["permission_error", "join", "thread", "w1"]
    @test info.joining_by == 99                                         # not reset by the refused join
    ok, _ = _call(ld, _DETACH, idref)
    @test !ok && _formal(ld) == ["permission_error", "detach", "thread", "w1"]
    @test !info.detached
    info.joining_by = 0
    # a detached thread cannot be joined. The join runs only when the thread IS detached: w1 waits for `go`, so a
    # join that is not refused (T9-M10: thread_detach/1 leaves `detached` false) would wait for it forever, and the
    # `go` is sent after. With the guard the failed `@test info.detached` is the verdict and the row goes on to `go`.
    ok, _ = _call(ld, _DETACH, idref)
    @test ok && info.detached
    if info.detached
        ok, _ = _join(ld, idref)
        @test !ok && _formal(ld) == ["permission_error", "join", "thread", "w1"]
        @test info.joining_by == 0
    end
    ok, _ = _call(ld, _SEND2, _rs("w1"), _rs("go"))
    @test ok && _ended(info)
end

@testset "THR-T9 r03: thread_detach/1 (pl-thread.c:2989-3025) and the record of a detached thread" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    ok, _ = _call(ld, _DETACH, _rs("nosuch"))
    @test !ok && _formal(ld) == ["existence_error", "thread", "nosuch"]
    ok, _ = _call(ld, _DETACH, _rf("foo", _rg(1)))
    @test !ok && _formal(ld) == ["type_error", "thread", "<other>"]
    # a running thread detached: its record is freed when it ends
    ok, idref, info = _create(
        gd, ld, _rf("thread_get_message", _rs("go")), _opts(_rf("alias", _rs("d1")))
    )
    tid = info.pl_tid
    ok, _ = _call(ld, _DETACH, idref)
    @test ok && info.detached && ts.infos[tid] === info
    ok, _ = _call(ld, _DETACH, idref)                                   # already detached: true again
    @test ok && info.detached
    ok, _ = _call(ld, _SEND2, _rs("d1"), _rs("go"))
    @test ok && _ended(info)
    @test _freed(gd, info, tid)
    ok, _ = _call(ld, _DETACH, idref)                                   # and now it is gone
    @test !ok && _formal(ld) == ["existence_error", "thread", "d1"]
    # the record of a thread that has ended is freed by the detach (pl-thread.c:3197, :3211 at af9e2e7e); swipl 11.1.0: existence_error(thread, d2)
    ok, idref, info = _create(gd, ld, _rs("true"), _opts(_rf("alias", _rs("d2"))))
    @test _ended(info)
    tid = info.pl_tid
    ok, _ = _call(ld, _DETACH, idref)
    @test ok && !info.detached && _freed(gd, info, tid)
    ok, _ = _join(ld, idref)
    @test !ok && _formal(ld) == ["existence_error", "thread", "d2"]
    # the option detached(true) frees at the end: a join finds nothing
    ok, idref, info = _create(
        gd, ld, _rs("true"), _opts(_rf("detached", _rs("true")), _rf("alias", _rs("d3")))
    )
    @test _ended(info) && _freed(gd, info, info.pl_tid)
    ok, _ = _join(ld, idref)
    @test !ok && _formal(ld) == ["existence_error", "thread", "d3"]
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T9 r04: unify_thread_status on every status (pl-thread.c:2698-2765)" begin
    gd, ld = _gd_ld()
    info = LK.alloc_thread(gd)
    function st(status::Int)
        r = _ref_var(ld)
        ok = LK.unify_thread_status(ld, r, info, status, true)
        return ok, _ans(ld, r)
    end
    for s in (LK.PL_THREAD_CREATED, LK.PL_THREAD_RUNNING)
        ok, a = st(s)
        @test ok && lk_eq(a, _rs("running"))
    end
    ok, a = st(LK.PL_THREAD_SUCCEEDED)
    @test ok && lk_eq(a, _rs("true"))
    ok, a = st(LK.PL_THREAD_FAILED)
    @test ok && lk_eq(a, _rs("false"))
    # an engine that is not entered is suspended (white-box: the members unify_engine_status reads)
    info.is_engine = true
    ok, a = st(LK.PL_THREAD_RUNNING)
    @test ok && lk_eq(a, _rs("suspended"))
    info.has_tid = true
    ok, a = st(LK.PL_THREAD_RUNNING)
    @test ok && lk_eq(a, _rs("running"))
    info.is_engine = false
    # exited(T) and exception(T) read the recorded return value; none recorded: a variable
    tmp = _ref_var(ld)
    LK.putSlotValue!(ld, tmp + 1, _rf("done", _rg(1)))
    info.return_value = LK.PL_record(ld, tmp)
    ok, a = st(LK.PL_THREAD_EXITED)
    @test ok && lk_eq(a, _rf("exited", _rf("done", _rg(1))))
    ok, a = st(LK.PL_THREAD_EXCEPTION)
    @test ok && lk_eq(a, _rf("exception", _rf("done", _rg(1))))
    info.return_value = nothing
    ok, a = st(LK.PL_THREAD_EXCEPTION)
    @test ok && LK.sym_text(LK.child(a, 1)) == "exception" && LK.nchildren(a) == 2
    # the status of a thread that had no memory: exception(error(resource_error(memory), _))
    ok, a = st(LK.PL_THREAD_NOMEM)
    @test ok
    e = LK.child(a, 2)
    @test LK.sym_text(LK.child(e, 1)) == "error" &&
        LK.sym_text(LK.child(LK.child(e, 2), 1)) == "resource_error" &&
        LK.sym_text(LK.child(LK.child(e, 2), 2)) == "memory"
    # any other status does not unify (it can reach current_thread/2)
    for s in (LK.PL_THREAD_UNUSED, LK.PL_THREAD_JOINED)
        ok, _ = st(s)
        @test !ok
    end
    # a status that does not match the answer
    r = _ref_var(ld)
    LK.PL_unify_atom(ld, r, LK.mk_sym(_R, :other))
    @test !LK.unify_thread_status(ld, r, info, LK.PL_THREAD_SUCCEEDED, true)
    @test lk_lock_free(gd, LK.L_THREAD)
end

# pthread_timedjoin_np wakes when the thread ends. A task that ends 3 ms into the wait: a wait that looks each 10 ms (`Base.timedwait`)
# is late by some 7 ms in every round, so the best of 20 rounds tells the two apart on a loaded machine too.
@testset "S13THRLOC: a join wakes at the end of the task, not at a next look" begin
    _, ld = _gd_ld()
    late = typemax(Int)
    for _ in 1:20
        t = Threads.@spawn (sleep(0.003); Int(time_ns()))
        @test LK.pthread_join_interruptible(ld, t) == 0 && istaskdone(t)
        late = min(late, Int(time_ns()) - fetch(t)::Int)
    end
    @test late < 4_000_000
    # the slice ends without the task: false, and true once it has ended
    ch = Channel{Bool}(1)
    held = Threads.@spawn take!(ch)
    @test !LK._task_timedjoin(held, 0.05)
    put!(ch, true)
    @test LK._task_timedjoin(held, 10.0)
end

@testset "THR-T9 r05: pthread_join_interruptible waits for a task (pl-thread.c:2888-2910)" begin
    gd, ld = _gd_ld()
    done = Threads.@spawn nothing
    wait(done)
    @test LK.pthread_join_interruptible(ld, done) == 0
    ch = Channel{Bool}(1)
    slow = Threads.@spawn take!(ch)
    t0 = time()
    waker = Threads.@spawn (sleep(0.3); put!(ch, true))
    @test LK.pthread_join_interruptible(ld, slow) == 0 && istaskdone(slow) &&
        time() - t0 >= 0.25
    wait(waker)
    # a task that ended with a Julia error counts as ended
    bad = Threads.@spawn error("x")
    @test (
        try
            wait(bad)
            false
        catch
            true
        end
    )
    @test LK.pthread_join_interruptible(ld, bad) == 0
    # a signal handler that raises ends the wait with EINTR at the first slice (pl-thread.c:2896-2900): the task outlives it by 0.6 s, so a wait that
    # goes on after the failed handler answers 0 and takes the whole 0.9 s
    ok, _ = _call(ld, LK.pl_thread_signal2_va, _rs("main"), _rf("throw", _rs("oops")))
    @test ok
    slow2 = Threads.@spawn sleep(0.9)
    t0 = time()
    @test LK.pthread_join_interruptible(ld, slow2) == Int(Libc.EINTR)
    @test time() - t0 < 0.8 && !istaskdone(slow2)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0 && lk_eq(_ans(ld, ex), _rs("oops"))
    LK.PL_clear_exception(ld)
    wait(slow2)
end

@testset "THR-T9 r06: exitPrologThreads! joins a thread whose status is set and whose local data is not freed (pl-thread.c:1161-)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    me = LK.PL_thread_self(ld)
    # white-box records: alloc_thread gives a local data; the status is set by hand. Their tasks end when `gate` opens, 0.3 s into the call
    gate = Base.Event()
    mk(status, joining) = begin
        info = LK.alloc_thread(gd)
        info.status = status
        info.joining_by = joining
        info.has_tid = true                 # `start_thread` sets it: only a thread with one is joined (pl-thread.c:1215)
        info.task = Threads.@spawn wait(gate)
        info
    end
    a = mk(LK.PL_THREAD_EXITED, 0)          # nobody joins: joining_by becomes the caller, the task is waited for
    b = mk(LK.PL_THREAD_FAILED, 99)         # someone joins: not joined here, joining_by stays
    c = mk(LK.PL_THREAD_EXCEPTION, 0)
    d = mk(LK.PL_THREAD_SUCCEEDED, 0)       # joined as well since 11.1.0 (pl-thread.c:1207)
    e = mk(LK.PL_THREAD_RUNNING, 0)         # would need an exit request (R6): left alone
    f = mk(LK.PL_THREAD_EXITED, 0)
    f.thread_data = nothing                 # freed already: not visited
    Timer(_ -> notify(gate), 0.3)
    @test LK.exitPrologThreads!(gd, ld)
    @test a.joining_by == me && b.joining_by == 99 && c.joining_by == me
    @test d.joining_by == me && istaskdone(d.task::Task)
    @test e.joining_by == 0 && f.joining_by == 0
    @test istaskdone(a.task::Task) && istaskdone(c.task::Task)
    @test lk_lock_free(gd, LK.L_THREAD)
    # the calling thread itself is not visited
    ts.infos[1].status = LK.PL_THREAD_EXITED
    ts.infos[1].joining_by = 0
    @test LK.exitPrologThreads!(gd, ld) && ts.infos[1].joining_by == 0
    ts.infos[1].status = LK.PL_THREAD_RUNNING
    @test length(LK.PL_predicates_from_thread) >= 17
    ext(n, k) = only(
        filter(
            x -> x.predicate_name == n && x.arity == k,
            collect(LK.PL_predicates_from_thread)
        )
    )
    @test (ext("thread_join", 2).flags & LK.PL_FA_VARARGS) != 0
    @test (ext("thread_detach", 1).flags & (LK.PL_FA_VARARGS | LK.PL_FA_ISO)) ==
        (LK.PL_FA_VARARGS | LK.PL_FA_ISO)
end
