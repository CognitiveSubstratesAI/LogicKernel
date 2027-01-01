# ORIGINAL: LK-ONLY — thread_create/3 and the start of a thread of THR-T8 (copy_local_data!'s own queue, make_thread_options, set_thread_completion, freePrologThread!, start_thread, pl_thread_create3_va, the main thread's queue). Expected values are written from swipl-devel 18168e62's pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20: `thread_create(1, _, [])` raises `type_error(callable, 1)`, `thread_create(_, _, [])` `instantiation_error`; the options `alias(1)` and `class(1)` raise `type_error(atom, 1)`, `debug(maybe)` `type_error(bool, maybe)`, `stack_limit(a)` `type_error(integer, a)`, `queue_max_size(-1)` `domain_error(not_less_than_zero, -1)`, `at_exit(1)` `type_error(callable, 1)`, `inherit_from(nosuch)` `existence_error(thread, nosuch)`, the option list `foo` `type_error(list, foo)` and an unbound one `instantiation_error`; a bound id that is not the alias raises `uninstantiation_error(foo)` (also with `alias(bar)`) and `uninstantiation_error(1)`; the alias `main` raises `permission_error(create, thread, main)` for an unbound id and for the id `main`, the alias of a message queue `permission_error(create, thread, qq)`, and an alias a thread holds `permission_error(create, thread, w1)`; `message_queue_property(main, size(X))` gives `size(0)` and `message_queue_set(main, max_size(1))` is true. The statuses a thread ends with (SUCCEEDED, FAILED, EXCEPTION, EXITED), the thread's own queue, the freed record of a detached thread and the counters are fields no Prolog goal reads without thread_join (THR-T9), so those rows are hand-written from pl-thread.c:2147-2174 and 723-868. Nothing prints in a new thread (it has no standard streams yet) and nothing here joins: the test waits on the task.
# allow-new-artifact: THR-T8, the test of thread_create/3 and the start of a thread (design evidence/THREADS-SCOPE/core_design.md row R5 (a), first half)
# test/core_lang/test_thr_t8_class_a_swipl.jl — what THR-T8 added, checked on the code (pin 18168e62):
#   * `copy_local_data` (pl-thread.c:2262-): the new thread's own queue, `init_message_queue(&ldnew->thread.messages, attr->max_queue_size)`;
#   * `make_thread_options` (pl-thread.c:2125-2136) and `pl_thread_create` (pl-thread.c:2396-2570): the checks, the options, the alias, the id, the record;
#   * `start_thread` (pl-thread.c:2176-2260) as the body of a task, `set_thread_completion` (2147-2174), `freePrologThread` (723-868), `destroy_thread_message_queue` (5180-5199);
#   * the main thread's queue (`initPrologThreads!`): message_queue_set/2 and message_queue_property/2 on `main`.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-ext.jl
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

const _CREATE3 = LK.pl_thread_create3_va
const _GET3 = LK.pl_thread_get_message3_va
const _SEND2 = LK.pl_thread_send_message2_va
const _QCREATE1 = LK.pl_message_queue_create1_va
const _QPROP = LK.pl_message_queue_property2_va
const _QSET = LK.pl_message_queue_set2_va

_timeout(n::Int) = _rlist(_rf("timeout", _rg(n)))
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

# the next message of `main` (waits up to 20 seconds): `(ok, term)`
function _message(ld)
    ok, t0 = _call(ld, _GET3, _rs("main"), _ref_var(ld), _timeout(20))
    return ok, ok ? _ans(ld, t0 + 1) : nothing
end

@testset "THR-T8 r01: thread_create/3 refuses its arguments before a thread exists (pl-thread.c:2396-2490)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    T = _rs("true")
    ok, _ = _call(ld, _QCREATE1, _rs("qq"))
    @test ok
    # (goal, id, options, formal): `nothing` as goal, id or options is a fresh variable
    rows = (
        (_rg(1), nothing, _rnil(), ["type_error", "callable", "<other>"]),
        (nothing, nothing, _rnil(), ["instantiation_error"]),
        (T, nothing, _opts(_rf("alias", _rg(1))), ["type_error", "atom", "<other>"]),
        (T, nothing, _opts(_rf("debug", _rs("maybe"))), ["type_error", "bool", "maybe"]),
        (T, nothing, _opts(_rf("stack_limit", _rs("a"))), ["type_error", "integer", "a"]),
        (
            T,
            nothing,
            _opts(_rf("queue_max_size", _rg(-1))),
            ["domain_error", "not_less_than_zero", "<other>"]
        ),
        (T, nothing, _opts(_rf("at_exit", _rg(1))), ["type_error", "callable", "<other>"]),
        (T, nothing, _opts(_rf("class", _rg(1))), ["type_error", "atom", "<other>"]),
        (
            T,
            nothing,
            _opts(_rf("inherit_from", _rs("nosuch"))),
            ["existence_error", "thread", "nosuch"]
        ),
        (T, nothing, _rs("foo"), ["type_error", "list", "foo"]),
        (T, nothing, nothing, ["instantiation_error"]),
        (T, _rs("foo"), _rnil(), ["uninstantiation_error", "foo"]),
        (T, _rs("foo"), _opts(_rf("alias", _rs("bar"))), ["uninstantiation_error", "foo"]),
        (T, _rg(1), _opts(_rf("alias", _rs("bar"))), ["uninstantiation_error", "<other>"]),
        (
            T,
            nothing,
            _opts(_rf("alias", _rs("main"))),
            ["permission_error", "create", "thread", "main"]
        ),
        (
            T,
            _rs("main"),
            _opts(_rf("alias", _rs("main"))),
            ["permission_error", "create", "thread", "main"]
        ),
        (
            T,
            nothing,
            _opts(_rf("alias", _rs("qq"))),
            ["permission_error", "create", "thread", "qq"]
        )
    )
    for (g, id, o, formal) in rows
        ok, _ = _call(
            ld, _CREATE3, g === nothing ? _ref_var(ld) : g,
            id === nothing ? _ref_var(ld) : id,
            o === nothing ? _ref_var(ld) : o
        )
        @test !ok && _formal(ld) == formal
    end
    # every record made for a refused call is freed again: no thread was started
    @test ts.highest_id == 1 && all(i -> i === nothing, ts.infos[2:end])
    @test gd.statistics_threads_created == 1 + (length(rows) - 2)    # the two checks before alloc_thread allocate none
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T8 r02: a thread runs its goal, thread_self names it, the goal reaches main's queue (pl-thread.c:2176-2260, 2396-2570)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    X = _rv(1)
    goal = _rf(
        ",", _rf("thread_self", X), _rf("thread_send_message", _rs("main"), _rf("self", X))
    )
    ok, idref, info = _create(gd, ld, goal, _opts(_rf("alias", _rs("worker"))))
    @test ok && LK.PL_exception(ld, 0) == 0
    @test lk_eq(_ans(ld, idref), _rs("worker"))
    @test info.pl_tid == 2 &&
        LK.sym_key(LK.info_alias(gd, info)::_R) == LK.sym_key(_rs("worker")) &&
        LK.sym_text(info.class) == "user" && info.open_count == 1
    @test info.goal !== nothing && info.task isa Task
    ok, msg = _message(ld)
    @test ok && lk_eq(msg, _rf("self", _rs("worker")))
    @test _ended(info)
    @test info.status == LK.PL_THREAD_SUCCEEDED && info.thread_data === nothing &&
        !info.has_tid
    @test info.return_value === nothing && !info.in_exit_hooks
    @test gd.statistics_threads_finished == 1 &&
        gd.thread.thread_table[LK.sym_key(_rs("worker"))] == info.symbol != 0
    @test LK.GET_LD(gd) === ld                                  # the calling task's slot is its own
    @test lk_lock_free(gd, LK.L_THREAD)
    # no alias: the id is the blob of the thread's handle (swipl 10.1.20: `<thread>(3,0x...)`)
    ok, idref, info = _create(
        gd, ld, _rf("thread_send_message", _rs("main"), _rs("hi")), _rnil()
    )
    idb = LK.PL_get_atom(ld, idref)
    @test ok && idb !== nothing && LK.symbol_thread_handle(gd, idb).info === info
    @test LK.symbol_thread_handle(gd, idb).engine_id == info.pl_tid == 3 &&
        LK.info_alias(gd, info) === nothing
    ok, msg = _message(ld)
    @test ok && lk_eq(msg, _rs("hi"))
    @test _ended(info) && info.status == LK.PL_THREAD_SUCCEEDED
    @test gd.statistics_threads_finished == 2
    # the id given as the alias is accepted
    ok, idref, info = _create(gd, ld, _rs("true"), _opts(_rf("alias", _rs("w3"))))
    tid4 = _next_tid(gd)
    ok2, _ = _call(ld, _CREATE3, _rs("true"), _rs("w4"), _opts(_rf("alias", _rs("w4"))))
    @test ok && ok2
    @test _ended(info) && _ended(gd.thread.infos[tid4])
    # an alias a thread holds (also after its end, as long as the record lives) is taken
    ok, _ = _call(ld, _CREATE3, _rs("true"), _ref_var(ld), _opts(_rf("alias", _rs("w3"))))
    @test !ok && _formal(ld) == ["permission_error", "create", "thread", "w3"]
end

@testset "THR-T8 r03: how a thread ends: succeeded, failed, exception, thread_exit (pl-thread.c:2147-2174)" begin
    gd, ld = _gd_ld()
    cases = (
        (_rs("true"), LK.PL_THREAD_SUCCEEDED, nothing),
        (_rs("fail"), LK.PL_THREAD_FAILED, nothing),
        (_rf("throw", _rs("oops")), LK.PL_THREAD_EXCEPTION, _rs("oops")),
        (_rf("thread_exit", _rf("done", _rg(1))), LK.PL_THREAD_EXITED, _rf("done", _rg(1)))
    )
    for (goal, status, ball) in cases
        ok, _, info = _create(gd, ld, goal, _rnil())
        @test ok
        @test _ended(info)
        @test info.status == status
        if ball === nothing
            @test info.return_value === nothing
        else
            rv = info.return_value
            @test rv !== nothing
            r = _ref_var(ld)
            @test LK.PL_recorded(ld, rv::LK.record{_R}, r)
            @test lk_eq(_ans(ld, r), ball)                      # EXITED: the thread_exit term, without unwind(thread_exit(_))
        end
        @test info.thread_data === nothing && !info.has_tid
    end
    @test gd.statistics_threads_finished == length(cases)
    # the same statuses through set_thread_completion directly
    info = LK.alloc_thread(gd)
    LK.set_thread_completion(gd, ld, info, false, 0)
    @test info.status == LK.PL_THREAD_FAILED
    LK.set_thread_completion(gd, ld, info, true, 0)
    @test info.status == LK.PL_THREAD_SUCCEEDED
    @test lk_lock_free(gd, LK.L_THREAD)
end

# SYNC: 11.1.3 c6ac05cc7. A DETACHED record keeps its ball and its status as any other: at_exit goals read them (until that commit
# `if ( info->detached ) info->return_value = 0;` stood first, and the row expected no ball and EXCEPTION for both). The call is direct.
@testset "THR-T8 r09: a detached record keeps its ball and its status (pl-thread.c set_thread_completion)" begin
    gd, ld = _gd_ld()
    for (ball, status, kept) in (
        (_rs("oops"), LK.PL_THREAD_EXCEPTION, _rs("oops")),
        (
            _rf("unwind", _rf("thread_exit", _rf("done", _rg(1)))), LK.PL_THREAD_EXITED,
            _rf("done", _rg(1))
        )
    )
        info = LK.alloc_thread(gd)
        info.detached = true
        ex = LK.PL_new_term_refs(ld, 1)
        _put!(ld, ex, ball)
        LK.set_thread_completion(gd, ld, info, false, ex)
        @test info.status == status
        rv = info.return_value
        @test rv !== nothing
        r = _ref_var(ld)
        @test LK.PL_recorded(ld, rv::LK.record{_R}, r) && lk_eq(_ans(ld, r), kept)
        @test lk_lock_free(gd, LK.L_THREAD)
    end
    # the same two balls on a non-detached record keep their records (the other branch of the same `if`)
    info = LK.alloc_thread(gd)
    ex = LK.PL_new_term_refs(ld, 1)
    _put!(ld, ex, _rs("oops"))
    LK.set_thread_completion(gd, ld, info, false, ex)
    @test info.status == LK.PL_THREAD_EXCEPTION
    @test info.return_value !== nothing
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T8 r04: detached, class, debug and the queue size options (pl-thread.c:2396-2570, copy_local_data)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # detached: the record is freed when the thread has ended
    ok, _, info = _create(gd, ld, _rs("true"), _opts(_rf("detached", _rs("true"))))
    @test ok && info.detached
    tid = info.pl_tid
    @test _ended(info)
    @test ts.infos[tid] === nothing && info.status == LK.PL_THREAD_UNUSED
    @test gd.statistics_threads_finished == 1
    # class, debug, a stack limit
    ok, _, info = _create(
        gd, ld, _rs("true"),
        _opts(
            _rf("class", _rs("system")),
            _rf("debug", _rs("false")),
            _rf("stack_limit", _rg(1000000))
        )
    )
    @test ok && LK.sym_text(info.class) == "system" && info.debug === false &&
        info.stack_limit == 1000000 && !info.detached
    @test _ended(info)
    ok, _, info = _create(gd, ld, _rs("true"), _rnil())               # debug: the calling thread's
    @test ok && info.debug == ld.thread_info.debug
    @test info.stack_limit == 8 * ld.stacks_limit                     # info->stack_limit = ldold->stacks.limit, in bytes
    @test _ended(info)
    # inherit_from(main): the same thread's local data
    ok, _, info = _create(gd, ld, _rs("true"), _opts(_rf("inherit_from", _rs("main"))))
    @test ok && _ended(info)
    # the thread's own queue: made by copy_local_data!, with queue_max_size
    ldnew = LK.alloc_thread(gd).thread_data::LK.PL_local_data{_R}
    ldnew.GD = gd
    LK.copy_local_data!(ldnew, ld, LK.PL_thread_attr(max_queue_size=3))
    q = ldnew.thread_messages::LK.message_queue{_R}
    @test q.initialized && q.max_size == 3 && q.type == LK.QTYPE_THREAD && q.size == 0 &&
        q.drain_var !== nothing
    ldnew2 = LK.alloc_thread(gd).thread_data::LK.PL_local_data{_R}
    ldnew2.GD = gd
    LK.copy_local_data!(ldnew2, ld, LK.PL_thread_attr())
    q2 = ldnew2.thread_messages::LK.message_queue{_R}
    @test q2.initialized && q2.max_size == 0 && q2 !== q
    @test LK.GET_LD(gd) === ld                                         # copy_local_data! keeps the slot of a task that has one
end

@testset "THR-T8 r05: a thread that waits is sent to through its own queue (pl-thread.c:2176-2260, 5180-5199)" begin
    gd, ld = _gd_ld()
    goal = _rf("thread_get_message", _rs("go"))
    ok, idref, info = _create(gd, ld, goal, _opts(_rf("alias", _rs("w1"))))
    @test ok && lk_eq(_ans(ld, idref), _rs("w1"))
    # the thread's queue exists from the creation: the message waits there
    ok, _ = _call(ld, _SEND2, _rs("w1"), _rs("go"))
    @test ok
    @test _ended(info) && info.status == LK.PL_THREAD_SUCCEEDED
    @test info.thread_data === nothing                                   # the local data and its queue are gone
    # destroy_thread_message_queue!: the queue ends destroyed and uninitialised
    q = LK.message_queue{_R}()
    LK.init_message_queue!(q, 2)
    LK.destroy_thread_message_queue!(q)
    @test q.destroyed && !q.initialized
    LK.destroy_thread_message_queue!(q)                                # an uninitialised queue: nothing to do
    @test q.destroyed && !q.initialized
end

@testset "THR-T8 r06: the main thread has its queue (initPrologThreads!; swipl 10.1.20: size(0), max_size(1) is true)" begin
    gd, ld = _gd_ld()
    ok, t0 = _call(ld, _QPROP, _rs("main"), _rf("size", _rv(1)))
    @test ok && lk_eq(_ans(ld, t0 + 1), _rf("size", _rg(0)))
    ok, _ = _call(ld, _QSET, _rs("main"), _rf("max_size", _rg(1)))
    @test ok && gd.thread.main_messages.max_size == 1
    ok, _ = _call(ld, _QSET, _rs("main"), _rf("max_size", _rg(0)))
    @test ok && gd.thread.main_messages.max_size == 0
    @test length(LK.PL_predicates_from_thread) >= 15
end

# KILL1 (survivors of the THR-T8 battery on gate/s04e): T8-M9 (freePrologThread! does not destroy the thread's own queue), T8-M12
# (thread_create/3 does not refuse when threads are off) and T8-M15 (a bound id that is not the alias is accepted). Rows r07-r08.
@testset "THR-T8 r07: the thread's own queue is destroyed at its end (freePrologThread!, pl-thread.c:5180-5199, 723-868)" begin
    gd, ld = _gd_ld()
    ok, _, info = _create(
        gd, ld, _rf("thread_get_message", _rs("go")), _opts(_rf("alias", _rs("w7")))
    )
    @test ok
    # the queue is taken while the thread waits on it: after its end the local data is gone, the queue object is what is left to read
    tld = LK._thread_ld(ld, info)
    @test tld !== nothing
    q = (tld::LK.PL_local_data{_R}).thread_messages::LK.message_queue{_R}
    @test q.initialized && !q.destroyed
    ok, _ = _call(ld, _SEND2, _rs("w7"), _rs("go"))
    @test ok && _ended(info)
    # T8-M9 (`q === nothing || destroy_thread_message_queue!(q)` replaced by `nothing`) leaves it initialised and not destroyed
    @test q.destroyed && !q.initialized
    @test info.thread_data === nothing && lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T8 r08: threads off, and a bound id that is not the alias (pl-thread.c:2412-2418, 2510-2523)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # swipl 10.1.20 (`swipl --no-threads`): `thread_create(true, _, [])` raises
    # `permission_error(create, thread, true)` (context 'threading disabled'). T8-M12 drops `!gd.thread_enabled ||` from the test
    gd.thread_enabled = false
    ok, _ = _call(ld, _CREATE3, _rs("true"), _ref_var(ld), _rnil())
    gd.thread_enabled = true
    @test !ok && _formal(ld) == ["permission_error", "create", "thread", "true"]
    @test ts.highest_id == 1 && ts.highest_allocated == 1 &&
        gd.statistics_threads_created == 1
    # swipl 10.1.20: `thread_create(true, 2, [])` raises `uninstantiation_error(2)` although 2 would be the id of the new thread
    # (upstream tests `PL_get_atom(A2) && alias == id` only). T8-M15 (`if false`) lets unify_thread_id/3 accept the integer id 2:
    # a thread is created and the call is true
    next_tid = _next_tid(gd)
    ok, _ = _call(ld, _CREATE3, _rs("true"), _rg(next_tid), _rnil())
    @test !ok && _formal(ld) == ["uninstantiation_error", "<other>"]
    @test ts.highest_id == 1 && ts.infos[next_tid] === nothing
    # the whole error term, with its context (swipl 11.1.0, `thread_create(true, foo, [])`, with `alias(bar)`, and with the id 2): the
    # refusal of unify_thread_id/3 further down has the same formal term and another context (T8-M15)
    for (id, o) in (
        (_rs("foo"), _rnil()),
        (_rs("foo"), _opts(_rf("alias", _rs("bar")))),
        (_rg(2), _rnil())
    )
        ok, _ = _call(ld, _CREATE3, _rs("true"), id, o)
        want = _rf(
            "error", _rf("uninstantiation_error", id),
            _rf("context", _rf("/", _rs("thread_create"), _rg(3)), _rs("2-nd argument"))
        )
        ex = LK.PL_exception(ld, 0)
        @test !ok && ex != 0 && lk_eq(lk_answer(ld, ex), want)
        LK.PL_clear_exception(ld)
    end
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "S13DIVTHR stack_limit(Bytes) of thread_create/3 limits the new thread's stacks (pl-thread.c:2469, :650)" begin
    gd, ld = _gd_ld()
    # swipl 10.1.20: the flag stack_limit reads 2000000 in a thread made with stack_limit(2000000); without the option it is the creator's
    ok, t1, i1 = _create(
        gd,
        ld,
        _rf("thread_get_message", _rs("go")),
        _opts(_rf("stack_limit", _rg(2_000_000)))
    )
    ok2, t2, i2 = _create(gd, ld, _rf("thread_get_message", _rs("go")), _rnil())
    @test ok && ok2
    @test i1.stack_limit == 2_000_000 && i1.thread_data.stacks_limit == 250_000
    @test i2.thread_data.stacks_limit == ld.stacks_limit != 250_000
    for (t, i) in ((t1, i1), (t2, i2))
        ok, _ = _call(ld, LK.pl_thread_send_message2_va, LK.PL_get_atom(ld, t), _rs("go"))
        @test ok && _ended(i)
    end
    # the creator's own limit, not the default. swipl 11.1.0: after set_prolog_flag(stack_limit, 512000000) a thread made
    # without the option reads 512000000 (the field is positions, words)
    ld.stacks_limit = 64_000_000
    ok, t3, i3 = _create(gd, ld, _rf("thread_get_message", _rs("go")), _rnil())
    @test ok && i3.stack_limit == 512_000_000 && i3.thread_data.stacks_limit == 64_000_000
    ok, _ = _call(ld, LK.pl_thread_send_message2_va, LK.PL_get_atom(ld, t3), _rs("go"))
    @test ok && _ended(i3)
end
