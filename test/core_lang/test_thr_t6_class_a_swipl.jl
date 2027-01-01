# ORIGINAL: LK-ONLY — the message wrappers and predicates of THR-T6 (thread_send_message/2,3, thread_get_message/1,2,3, thread_peek_message/1,2, message_queue_create/1,2, message_queue_destroy/1, OPT_SIZE in PL_scan_options). Expected values are written from swipl-devel 18168e62's pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 on one thread: `message_queue_create(a)` twice raises `permission_error(create, message_queue, a)`, `message_queue_create(main)` the same with `main`, `message_queue_create(1)` `type_error(message_queue, 1)`; after `thread_send_message(a, f(1))`, `(a, g(2))`, `(a, f(3))` the goals `thread_peek_message(a, g(X))` (X = 2), `thread_peek_message(a, f(X))` (X = 1) succeed, `thread_peek_message(a, h(_))` fails, `thread_get_message(a, g(Y), [timeout(0)])` gives 2, `thread_get_message(a, h(_), [timeout(0)])` fails, `thread_get_message(a, f(Z), [timeout(0)])` gives 1 and `thread_get_message(a, f(Z))` gives 3, then `thread_get_message(a, _, [timeout(0)])`, `thread_get_message(a, _, [timeout(0.01)])` and `thread_peek_message(a, _)` fail; `thread_send_message(nosuch, x)`, `thread_get_message(nosuch, _)`, `thread_peek_message(nosuch, _)` and `message_queue_destroy(nosuch)` raise `existence_error(message_queue, nosuch)`; an unbound queue raises `instantiation_error` for send, get and destroy; `message_queue_destroy(main)` raises `permission_error(destroy, message_queue, main)`, so does `message_queue_destroy(1)` with the culprit 1; `thread_send_message(a, f(_), [timeout(-1)])` fails, `[timeout(a)]` raises `type_error(float, a)`; `message_queue_destroy(a)` succeeds and a second one, a send, a get and a peek raise `existence_error(message_queue, a)`; the name is free again afterwards; `message_queue_create(Q, [alias(b)])` gives Q = b and a second one `permission_error(create, message_queue, b)`; `message_queue_create(q, [alias(c)])` raises `type_error(variable, q)`, `message_queue_create(c, [alias(c)])` succeeds; `max_size(a)` raises `type_error(integer, a)`, `max_size(-1)` `domain_error(not_less_than_zero, -1)`, `max_size(1.5)` `type_error(integer, 1.5)`; `[bad]` and `[unknown(1)]` are ignored; `foo` raises `type_error(list, foo)`, an unbound list and `alias(_)` raise `instantiation_error`, `alias(1)` raises `type_error(atom, 1)`; a queue with `max_size(2)` takes two messages, a third send with `timeout(0)` or `timeout(0.01)` fails, `thread_peek_message(Q, X)` gives the first message, after one get the send with `timeout(0)` succeeds and the gets come in the order sent; an anonymous queue that was destroyed raises `existence_error(message_queue, Blob)` for send and destroy; a message `p(1, "s")` is returned whole; `thread_peek_message(_)` and `thread_peek_message(foo)` on the empty own queue fail. The queue table, the queue numbers, the sequence ids, the counts and the locks are fields no Prolog goal reads, so those rows are hand-written. SINCE THR-T8 (r07, r08): the main thread has its queue (`initPrologThreads!`), so `thread_send_message(main, hello)` is true, `message_queue_destroy(main)` the permission error and `thread_get_message(X)` on main answers the message, as swipl does.
# allow-new-artifact: THR-T6, the test of the message wrappers and predicates (design evidence/THREADS-SCOPE/core_design.md row R10, first half)
# test/core_lang/test_thr_t6_class_a_swipl.jl — what THR-T6 added, checked on the code (pin 18168e62):
#   * `thread_send_message` (pl-thread.c:5388-5408) and the predicates of 5412/5419: a message recorded and queued, a bad queue frees the message, the deadline options of /3;
#   * `thread_get_message` (pl-thread.c:6144-6178) and the predicates of 5431 (own queue), 6181, 6189: the first message that unifies, a timeout or a destroyed queue ends the wait;
#   * `peek_message` (pl-thread.c:5114-5143) and the predicates of 5454 (own queue) and 6200: the same search, the message stays;
#   * `message_queue_create/1,2` (pl-thread.c:5753-5793) with the `message_queue_options` table: `alias(Atom)`, `max_size(Size)`;
#   * `message_queue_destroy/1` (pl-thread.c:5796-5832): a thread's queue is refused, a named queue leaves the table, waiters are woken, the queue is destroyed once released;
#   * the `OPT_SIZE` branch of `get_optval` (pl-option.c:107-114).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/os/pl-option.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "file_deadline.jl"))
lk_file_deadline(@__FILE__)          # a row that waits for another thread ends the file when run by itself
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database and an engine with an open foreign frame
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_key(name::Symbol) = LK.sym_key(_sym(name))
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_a(name::Symbol) = _sym(name)
_i(n::Int) = lk_gnd(_P, n)
_f(x::Float64) = lk_gnd(_P, x)
_s(x::String) = lk_gnd(_P, x)
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))
_l(xs::_P...; tail::_P=LK.mk_nil(_P)) =
    foldr((h, t) -> LK.mk_expr(_P, _P[_sym(Symbol("[|]")), h, t]), collect(xs); init=tail)

# a term reference holding the term `x`, and a fresh variable
function _ref(ld, x::_P)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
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
            push!(out, LK.kind(c) === LK.SYM && !LK.is_blob(c) ? LK.sym_text(c) : "<other>")   # a blob (the destroyed queue's handle) has no text
        end
    end
    LK.PL_clear_exception(ld)
    return out
end

# a predicate of src/pl-thread.jl on arguments given as term references (copied) or terms: `(true or false, first reference)`
const _CTX = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_P) = LK.putSlotValue!(ld, dst + 1, x)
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

const _SEND2 = LK.pl_thread_send_message2_va
const _SEND3 = LK.pl_thread_send_message3_va
const _GET1 = LK.pl_thread_get_message1_va
const _GET2 = LK.pl_thread_get_message2_va
const _GET3 = LK.pl_thread_get_message3_va
const _PEEK1 = LK.pl_thread_peek_message1_va
const _PEEK2 = LK.pl_thread_peek_message2_va
const _CREATE1 = LK.pl_message_queue_create1_va
const _CREATE2 = LK.pl_message_queue_create2_va
const _DESTROY = LK.pl_message_queue_destroy1_va

# a named queue `name` made through message_queue_create/1
function _mkq(ld, name::Symbol)
    ok, _ = _call(ld, _CREATE1, _a(name))
    @assert ok
    return nothing
end

@testset "THR-T6 r01: message_queue_create/1,2 (pl-thread.c:5753-5793)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # a named queue, a taken name, a term that is no name (swipl 10.1.20)
    ok, _ = _call(ld, _CREATE1, _a(:a))
    @test ok && LK.PL_exception(ld, 0) == 0
    @test length(ts.queue_refs) == 1 && LK.lookupHTable(ts.queue_table, _key(:a)) == 1
    @test lk_lock_free(gd, LK.L_THREAD)
    ok, _ = _call(ld, _CREATE1, _a(:a))
    @test !ok && _formal(ld) == ["permission_error", "create", "message_queue", "a"]
    ok, _ = _call(ld, _CREATE1, _a(:main))
    @test !ok && _formal(ld) == ["permission_error", "create", "message_queue", "main"]
    ok, _ = _call(ld, _CREATE1, _i(1))
    @test !ok && _formal(ld) == ["type_error", "message_queue", "<other>"]
    @test length(ts.queue_refs) == 1 && lk_lock_free(gd, LK.L_THREAD)             # nothing made on an error, the lock released
    # an anonymous queue: the variable is unified with the blob
    q = _ref_var(ld)
    ok, _ = _call(ld, _CREATE1, q)
    @test ok && length(ts.queue_refs) == 2
    qq = ts.queue_refs[2]::LK.message_queue{_P}
    @test qq.anonymous && qq.type == LK.QTYPE_QUEUE && qq.max_size == 0
    @test LK.sym_key(LK.PL_get_atom(ld, q)::_P) == LK.sym_key(qq.id::_P)
    # alias(Atom): the variable gets the atom
    q = _ref_var(ld)
    ok, _ = _call(ld, _CREATE2, q, _l(_c(:alias, _a(:b))))
    @test ok && lk_eq(_ans(ld, q), _a(:b))
    @test LK.lookupHTable(ts.queue_table, _key(:b)) == 3
    ok, _ = _call(ld, _CREATE2, _ref_var(ld), _l(_c(:alias, _a(:b))))               # the context of the error is message_queue_create/1, as upstream's
    @test !ok && _formal(ld) == ["permission_error", "create", "message_queue", "b"]
    ok, _ = _call(ld, _CREATE2, _a(:q), _l(_c(:alias, _a(:c))))                      # alias and first argument differ
    @test !ok && _formal(ld) == ["type_error", "variable", "q"]
    @test LK.lookupHTable(ts.queue_table, _key(:c)) == 0
    ok, _ = _call(ld, _CREATE2, _a(:c), _l(_c(:alias, _a(:c))))
    @test ok && LK.lookupHTable(ts.queue_table, _key(:c)) == 4
    @test lk_lock_free(gd, LK.L_THREAD)
    # max_size(Size): a bounded queue has a drain condition
    q = _ref_var(ld)
    ok, _ = _call(ld, _CREATE2, q, _l(_c(:max_size, _i(2))))
    @test ok
    qb = ts.queue_refs[end]::LK.message_queue{_P}
    @test qb.max_size == 2 && qb.drain_var isa Threads.Condition && qb.anonymous
    q = _ref_var(ld)
    ok, _ = _call(ld, _CREATE2, q, _l(_c(:max_size, _i(0))))
    @test ok && (ts.queue_refs[end]::LK.message_queue{_P}).max_size == 0 &&
        (ts.queue_refs[end]::LK.message_queue{_P}).drain_var isa Threads.Condition
    # the option errors (swipl 10.1.20)
    n = length(ts.queue_refs)
    for (opts, want) in (
        (_l(_c(:max_size, _a(:a))), ["type_error", "integer", "a"]),
        (_l(_c(:max_size, _i(-1))), ["domain_error", "not_less_than_zero", "<other>"]),
        (_l(_c(:max_size, _f(1.5))), ["type_error", "integer", "<other>"]),
        (_a(:foo), ["type_error", "list", "foo"]),
        (_l(_c(:alias, _i(1))), ["type_error", "atom", "<other>"])
    )
        ok, _ = _call(ld, _CREATE2, _ref_var(ld), opts)
        @test !ok && _formal(ld) == want
    end
    ok, _ = _call(ld, _CREATE2, _ref_var(ld), _ref_var(ld))                          # an unbound option list
    @test !ok && _formal(ld) == ["instantiation_error"]
    ok, _ = _call(ld, _CREATE2, _ref_var(ld), _l(_c(:alias, _v())))
    @test !ok && _formal(ld) == ["instantiation_error"]
    @test length(ts.queue_refs) == n && lk_lock_free(gd, LK.L_THREAD)
    # unknown options are ignored (swipl: [bad] and [unknown(1)] give a queue)
    ok, _ = _call(ld, _CREATE2, _ref_var(ld), _l(_a(:bad)))
    @test ok && length(ts.queue_refs) == n + 1
    ok, _ = _call(ld, _CREATE2, _ref_var(ld), _l(_c(:unknown, _i(1))))
    @test ok && length(ts.queue_refs) == n + 2
    @test LK.PL_exception(ld, 0) == 0
end

@testset "THR-T6 r02: send, peek and get on a queue (pl-thread.c:5388-5408, 5114-5143, 6144-6178)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :a)
    q = (gd.thread.queue_refs[1])::LK.message_queue{_P}
    f1, g2, f3 = _c(:f, _i(1)), _c(:g, _i(2)), _c(:f, _i(3))
    for m in (f1, g2, f3)
        ok, _ = _call(ld, _SEND2, _a(:a), m)
        @test ok
    end
    @test q.size == 3 && !islocked(q.mutex)                                          # the queue is released
    @test q.sequence_next == 3
    seqs = UInt64[]
    m = q.head
    while m !== nothing
        push!(seqs, m.sequence_id)
        m = m.next
    end
    @test seqs == UInt64[1, 2, 3] && q.tail.sequence_id == 3
    # peek: the first message that unifies, the message stays (swipl)
    x = _ref_var(ld)
    ok, _ = _call(ld, _PEEK2, _a(:a), _c(:g, _v()))
    @test ok
    ok, t0 = _call(ld, _PEEK2, _a(:a), x)                                            # an unbound term: the first message
    @test ok && lk_eq(_ans(ld, t0 + 1), f1)
    t = _ref(ld, _c(:f, _v()))
    ok, t0 = _call(ld, _PEEK2, _a(:a), t)
    @test ok && lk_eq(_ans(ld, t0 + 1), f1)
    t = _ref(ld, _c(:g, _v()))
    ok, t0 = _call(ld, _PEEK2, _a(:a), t)
    @test ok && lk_eq(_ans(ld, t0 + 1), g2)
    ok, _ = _call(ld, _PEEK2, _a(:a), _c(:h, _v()))                                  # no message unifies: fail, no exception
    @test !ok && LK.PL_exception(ld, 0) == 0
    @test q.size == 3 && !islocked(q.mutex)
    # get with timeout(0): g(Y) is taken out of the middle, h(_) fails (swipl)
    t = _ref(ld, _c(:g, _v()))
    ok, t0 = _call(ld, _GET3, _a(:a), t, _l(_c(:timeout, _i(0))))
    @test ok && lk_eq(_ans(ld, t0 + 1), g2) && q.size == 2
    @test q.head.next === q.tail && q.tail.sequence_id == 3                          # the node is unlinked
    ok, _ = _call(ld, _GET3, _a(:a), _c(:h, _v()), _l(_c(:timeout, _i(0))))
    @test !ok && LK.PL_exception(ld, 0) == 0 && q.size == 2 && q.waiting == 0
    t = _ref(ld, _c(:f, _v()))
    ok, t0 = _call(ld, _GET3, _a(:a), t, _l(_c(:timeout, _i(0))))
    @test ok && lk_eq(_ans(ld, t0 + 1), f1) && q.size == 1                           # first in, first out
    t = _ref(ld, _c(:f, _v()))
    ok, t0 = _call(ld, _GET2, _a(:a), t)                                             # without options
    @test ok && lk_eq(_ans(ld, t0 + 1), f3) && q.size == 0
    @test q.head === nothing && q.tail === nothing                                   # an empty queue again
    # an empty queue: timeout(0) and timeout(0.01) fail without an exception, nothing is left waiting
    ok, _ = _call(ld, _GET3, _a(:a), _ref_var(ld), _l(_c(:timeout, _i(0))))
    @test !ok && LK.PL_exception(ld, 0) == 0 && q.waiting == 0 && q.waiting_var == 0
    ok, _ = _call(ld, _GET3, _a(:a), _ref_var(ld), _l(_c(:timeout, _f(0.01))))
    @test !ok && LK.PL_exception(ld, 0) == 0 && q.waiting == 0 && q.waiting_var == 0 &&
        !islocked(q.mutex)
    ok, _ = _call(ld, _PEEK2, _a(:a), _ref_var(ld))
    @test !ok && LK.PL_exception(ld, 0) == 0
    # a compound with a string comes back whole (swipl: p(1, "s"))
    ok, _ = _call(ld, _SEND3, _a(:a), _c(:p, _i(1), _s("s")), _l(_c(:timeout, _i(0))))
    @test ok
    t = _ref(ld, _c(:p, _v(), _v()))
    ok, t0 = _call(ld, _GET3, _a(:a), t, _l(_c(:timeout, _i(0))))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:p, _i(1), _s("s")))
    # a message with a variable, a pattern with a variable (a fresh variable each time)
    ok, _ = _call(ld, _SEND2, _a(:a), _c(:h, _v()))
    @test ok
    ok, _ = _call(ld, _GET3, _a(:a), _c(:h, _v()), _l(_c(:timeout, _i(0))))
    @test ok && q.size == 0
end

@testset "THR-T6 r03: the errors of send, get, peek and destroy (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :a)
    q = gd.thread.queue_refs[1]::LK.message_queue{_P}
    # a queue that does not exist: existence_error(message_queue, nosuch), for every predicate
    for (f, args) in (
        (_SEND2, (_a(:nosuch), _a(:x))),
        (_SEND3, (_a(:nosuch), _a(:x), _l(_c(:timeout, _i(0))))),
        (_GET2, (_a(:nosuch), _ref_var(ld))),
        (_GET3, (_a(:nosuch), _ref_var(ld), _l(_c(:timeout, _i(0))))),
        (_PEEK2, (_a(:nosuch), _ref_var(ld))), (_DESTROY, (_a(:nosuch),))
    )
        ok, _ = _call(ld, f, args...)
        @test !ok && _formal(ld) == ["existence_error", "message_queue", "nosuch"]
        @test lk_lock_free(gd, LK.L_THREAD)
    end
    # an unbound queue: instantiation_error
    for (f, args) in (
        (_SEND2, (_ref_var(ld), _a(:x))), (_GET2, (_ref_var(ld), _ref_var(ld))),
        (_PEEK2, (_ref_var(ld), _ref_var(ld))), (_DESTROY, (_ref_var(ld),))
    )
        ok, _ = _call(ld, f, args...)
        @test !ok && _formal(ld) == ["instantiation_error"]
    end
    # a number that names no thread
    ok, _ = _call(ld, _SEND2, _i(99), _a(:x))
    @test !ok && _formal(ld) == ["type_error", "thread", "<other>"]
    @test q.size == 0 && !islocked(q.mutex)
    # the deadline options of /3 (swipl: [timeout(-1)] fails, [timeout(a)] raises type_error(float, a))
    ok, _ = _call(ld, _SEND3, _a(:a), _c(:f, _v()), _l(_c(:timeout, _i(-1))))
    @test !ok && LK.PL_exception(ld, 0) == 0 && q.size == 0                          # not queued
    ok, _ = _call(ld, _SEND3, _a(:a), _c(:f, _v()), _l(_c(:timeout, _a(:a))))
    @test !ok && _formal(ld) == ["type_error", "float", "a"] && q.size == 0
    ok, _ = _call(ld, _GET3, _a(:a), _ref_var(ld), _l(_c(:timeout, _a(:a))))
    @test !ok && _formal(ld) == ["type_error", "float", "a"]
    ok, _ = _call(
        ld, _GET3, _a(:a), _ref_var(ld), _l(_c(:timeout, _i(0)), _c(:signals, _a(:x)))
    )
    @test !ok && _formal(ld) == ["domain_error", "signal_option", "x"]
    ok, _ = _call(ld, _GET3, _a(:a), _ref_var(ld), _l(_c(:deadline, _i(0))))          # a deadline in the past fails
    @test !ok && LK.PL_exception(ld, 0) == 0
    # a send with timeout(0) and a message the pattern does not match is queued (swipl)
    ok, _ = _call(ld, _SEND3, _a(:a), _c(:h, _v()), _l(_c(:timeout, _i(0))))
    @test ok && q.size == 1
    ok, _ = _call(ld, _GET3, _a(:a), _c(:h, _v()), _l(_c(:timeout, _i(0))))
    @test ok && q.size == 0
end

@testset "THR-T6 r04: a bounded queue (pl-thread.c:4600-4688 through thread_send_message/3)" begin
    gd, ld = _gd_ld()
    qv = _ref_var(ld)
    ok, _ = _call(ld, _CREATE2, qv, _l(_c(:max_size, _i(2))))
    @test ok
    q = gd.thread.queue_refs[1]::LK.message_queue{_P}
    for m in (_a(:a), _a(:b))
        ok, _ = _call(ld, _SEND2, qv, m)
        @test ok
    end
    @test q.size == 2
    # a third send with timeout(0) or timeout(0.01) fails, without an exception, and waits for nobody (swipl)
    ok, _ = _call(ld, _SEND3, qv, _a(:c), _l(_c(:timeout, _i(0))))
    @test !ok && LK.PL_exception(ld, 0) == 0 && q.size == 2 && q.wait_for_drain == 0 &&
        !islocked(q.mutex)
    ok, _ = _call(ld, _SEND3, qv, _a(:c), _l(_c(:timeout, _f(0.01))))
    @test !ok && LK.PL_exception(ld, 0) == 0 && q.size == 2 && q.wait_for_drain == 0 &&
        !islocked(q.mutex)
    ok, t0 = _call(ld, _PEEK2, qv, _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0 + 1), _a(:a))                                      # the first message, not removed
    ok, _ = _call(ld, _GET2, qv, _a(:a))
    @test ok && q.size == 1
    ok, _ = _call(ld, _SEND3, qv, _a(:c), _l(_c(:timeout, _i(0))))                   # room again
    @test ok && q.size == 2
    ok, t0 = _call(ld, _GET2, qv, _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0 + 1), _a(:b))
    ok, t0 = _call(ld, _GET2, qv, _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0 + 1), _a(:c)) && q.size == 0
    @test q.sequence_next == 3
end

@testset "THR-T6 r05: message_queue_destroy/1 (pl-thread.c:5796-5832)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    _mkq(ld, :a)
    q = ts.queue_refs[1]::LK.message_queue{_P}
    ok, _ = _call(ld, _SEND2, _a(:a), _a(:m))
    @test ok && q.size == 1
    ok, _ = _call(ld, _DESTROY, _a(:a))
    @test ok && LK.PL_exception(ld, 0) == 0
    @test q.destroyed && !q.initialized && !islocked(q.mutex)                        # released: destroyed at once, nobody waits
    @test LK.lookupHTable(ts.queue_table, _key(:a)) == 0                              # deleted from the table
    @test q.head !== nothing && q.head.message === nothing                           # the messages are freed
    # every use of the name now: existence_error (swipl)
    for (f, args) in (
        (_DESTROY, (_a(:a),)), (_SEND2, (_a(:a), _a(:x))),
        (_GET3, (_a(:a), _ref_var(ld), _l(_c(:timeout, _i(0))))),
        (_PEEK2, (_a(:a), _ref_var(ld)))
    )
        ok, _ = _call(ld, f, args...)
        @test !ok && _formal(ld) == ["existence_error", "message_queue", "a"]
    end
    # the name is free again (swipl)
    ok, _ = _call(ld, _CREATE1, _a(:a))
    @test ok && ts.queue_refs[end] !== q &&
        LK.lookupHTable(ts.queue_table, _key(:a)) == length(ts.queue_refs)
    ok, _ = _call(ld, _DESTROY, _a(:a))
    @test ok
    # an anonymous queue: the blob stays, the queue is refused (swipl: existence_error(message_queue, Blob))
    qv = _ref_var(ld)
    ok, _ = _call(ld, _CREATE1, qv)
    @test ok
    qa = ts.queue_refs[end]::LK.message_queue{_P}
    ok, _ = _call(ld, _DESTROY, qv)
    @test ok && qa.destroyed && !qa.initialized
    @test LK.lookupHTable(ts.queue_table, LK.sym_key(qa.id::_P)) == 0
    ok, _ = _call(ld, _SEND2, qv, _a(:x))
    f = _formal(ld)
    @test !ok && f !== nothing && f[1:2] == ["existence_error", "message_queue"]
    ok, _ = _call(ld, _DESTROY, qv)
    f = _formal(ld)
    @test !ok && f !== nothing && f[1:2] == ["existence_error", "message_queue"]
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T6 r06: a waiting thread is woken, a destroyed queue found by the waiter (pl-thread.c:5819-5826, 6150-6170)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :a)
    q = gd.thread.queue_refs[1]::LK.message_queue{_P}
    # a queue with a waiting reader: destroy sets `destroyed`, wakes it, and release does NOT free the queue (hand-written: the waiter is simulated by the counter)
    q.waiting = 1
    ok, _ = _call(ld, _DESTROY, _a(:a))
    @test ok && q.destroyed && q.initialized && !islocked(q.mutex)
    # get_message! on a destroyed queue answers MSG_WAIT_DESTROYED; thread_get_message turns it into existence_error(message_queue, Queue)
    lock(q.mutex)
    rc = LK.get_message!(ld, q, _ref_var(ld), nothing, nothing)
    @test rc == LK.MSG_WAIT_DESTROYED
    q.waiting = 0
    LK.release_message_queue(q)                                                      # the last user: the mutex is still held here, as upstream's caller holds it
end

@testset "THR-T6 r07: a thread's own queue is refused by destroy, the others reach it (pl-thread.c:5806-5812)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    i2 = LK.alloc_thread(gd)
    i2.status = LK.PL_THREAD_RUNNING
    @test LK.aliasThread!(ld, 2, _sym(:thread), _sym(:worker))
    tq = LK.message_queue{_P}()
    LK.init_message_queue!(tq, 0)                                                    # QTYPE_THREAD
    (i2.thread_data::LK.PL_local_data{_P}).thread_messages = tq
    # message_queue_destroy(worker): permission_error(destroy, message_queue, worker) (swipl, for main; the context message is 'is a thread-queue')
    ok, _ = _call(ld, _DESTROY, _a(:worker))
    @test !ok && _formal(ld) == ["permission_error", "destroy", "message_queue", "worker"]
    ok, _ = _call(ld, _DESTROY, _i(2))
    @test !ok && _formal(ld) == ["permission_error", "destroy", "message_queue", "<other>"]    # swipl: message_queue_destroy(1) names the culprit 1
    @test !tq.destroyed && tq.initialized && !islocked(tq.mutex) &&
        lk_lock_free(gd, LK.L_THREAD)
    # send by alias, peek by id, get by alias
    ok, _ = _call(ld, _SEND2, _a(:worker), _c(:job, _i(1)))
    @test ok && tq.size == 1
    ok, t0 = _call(ld, _PEEK2, _i(2), _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:job, _i(1)))
    ok, t0 = _call(ld, _GET3, _a(:worker), _ref_var(ld), _l(_c(:timeout, _i(0))))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:job, _i(1))) && tq.size == 0
    # since THR-T8 the main thread has its queue (made by initPrologThreads!, kept in gd.thread.main_messages): swipl 10.1.20 answers send true and destroy the permission error
    mq = gd.thread.main_messages::LK.message_queue{_P}
    ok, _ = _call(ld, _SEND2, _a(:main), _a(:hello))
    @test ok && mq.size == 1
    ok, _ = _call(ld, _DESTROY, _a(:main))
    @test !ok && _formal(ld) == ["permission_error", "destroy", "message_queue", "main"]
    @test !mq.destroyed && mq.initialized && mq.size == 1
end

@testset "THR-T6 r08: thread_get_message/1 and thread_peek_message/1 on the calling thread's own queue (pl-thread.c:5431-5464)" begin
    gd, ld = _gd_ld()
    # the main thread's own queue (THR-T8): made by initPrologThreads!, kept in gd.thread.main_messages, ld.thread_messages stays nothing; empty: peek fails
    # (swipl: thread_peek_message(_) and (foo) fail), a message sent to main is the one get answers (swipl: thread_get_message(X) gives hello)
    @test ld.thread_messages === nothing
    mq = gd.thread.main_messages::LK.message_queue{_P}
    ok, _ = _call(ld, _PEEK1, _ref_var(ld))
    @test !ok && LK.PL_exception(ld, 0) == 0
    ok, _ = _call(ld, _SEND2, _a(:main), _a(:hello))
    @test ok && mq.size == 1
    ok, t0 = _call(ld, _GET1, _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0), _a(:hello)) && mq.size == 0
    # with an own queue: the same queue as the thread's id names
    i2 = LK.alloc_thread(gd)
    i2.status = LK.PL_THREAD_RUNNING
    @test LK.aliasThread!(ld, 2, _sym(:thread), _sym(:worker))
    tq = LK.message_queue{_P}()
    LK.init_message_queue!(tq, 0)
    (i2.thread_data::LK.PL_local_data{_P}).thread_messages = tq
    ld.thread_messages = tq
    ok, _ = _call(ld, _PEEK1, _ref_var(ld))                                          # empty: fails (swipl)
    @test !ok && LK.PL_exception(ld, 0) == 0
    ok, _ = _call(ld, _PEEK1, _a(:foo))
    @test !ok
    ok, _ = _call(ld, _SEND2, _a(:worker), _a(:hello))
    @test ok && tq.size == 1
    ok, _ = _call(ld, _PEEK1, _a(:hello))
    @test ok && tq.size == 1 && !islocked(tq.mutex)
    ok, _ = _call(ld, _PEEK1, _a(:other))
    @test !ok && LK.PL_exception(ld, 0) == 0
    ok, t0 = _call(ld, _PEEK1, _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0), _a(:hello))
    ok, t0 = _call(ld, _GET1, _ref_var(ld))
    @test ok && lk_eq(_ans(ld, t0), _a(:hello)) && tq.size == 0 && !islocked(tq.mutex)
    ok, _ = _call(ld, _PEEK1, _ref_var(ld))
    @test !ok
end

@testset "THR-T6 r09: OPT_SIZE in get_optval and message_queue_options (pl-option.c:107-114, pl-thread.c:5764-5768)" begin
    gd, ld = _gd_ld()
    @test [s.name for s in LK.message_queue_options] == [:alias, :max_size]
    @test [s.type for s in LK.message_queue_options] == [LK.OPT_ATOM, LK.OPT_SIZE]
    specs = (LK.PL_option_t(:s, LK.OPT_SIZE), LK.PL_option_t(:u, LK.OPT_SIZE | LK.OPT_INF))
    scan(opts) = LK.PL_scan_options(ld, _ref(ld, opts), 0, "x_option", specs)
    vals = scan(_l(_c(:s, _i(5))))
    @test vals !== nothing && vals[1] === 5 && vals[2] === nothing
    vals = scan(_l(_c(:(=), _a(:s), _i(0))))
    @test vals !== nothing && vals[1] === 0
    vals = scan(_l(_c(:u, _a(:inf))))                                                # OPT_INF with inf: (size_t)-1
    @test vals !== nothing && vals[2] === -1
    vals = scan(_l(_c(:u, _i(7))))
    @test vals !== nothing && vals[2] === 7
    @test scan(_l(_c(:s, _a(:inf)))) === nothing                                     # no OPT_INF flag: inf is no integer
    @test _formal(ld) == ["type_error", "integer", "inf"]
    @test scan(_l(_c(:s, _i(-1)))) === nothing
    @test _formal(ld) == ["domain_error", "not_less_than_zero", "<other>"]
    @test scan(_l(_c(:s, _f(1.5)))) === nothing
    @test _formal(ld) == ["type_error", "integer", "<other>"]
    @test scan(_l(_c(:s, _v()))) === nothing
    @test _formal(ld) == ["instantiation_error"]
    @test LK.PL_exception(ld, 0) == 0
end

@testset "THR-T6 r10: the registration table (pl-thread.c:8873-8885)" begin
    names = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_thread]
    for want in (
        ("thread_exit", 1), ("message_queue_create", 1), ("message_queue_create", 2),
        ("thread_send_message", 2), ("thread_send_message", 3), ("thread_get_message", 1),
        ("thread_get_message", 2), ("thread_get_message", 3), ("thread_peek_message", 1),
        ("thread_peek_message", 2), ("message_queue_destroy", 1)
    )
        @test count(==(want), names) == 1
    end
    @test length(names) >= 11
    # every entry takes the variable-argument convention; the ISO flag is that of the PRED_DEF lines
    @test all(e -> (e.flags & LK.PL_FA_VARARGS) != 0, LK.PL_predicates_from_thread)
    iso = Set(
        (e.predicate_name, e.arity) for
        e in LK.PL_predicates_from_thread if (e.flags & LK.PL_FA_ISO) != 0
    )
    @test ("message_queue_create", 1) ∉ iso && ("message_queue_create", 2) ∈ iso
    @test ("thread_send_message", 2) ∈ iso && ("thread_send_message", 3) ∉ iso
    @test all(a -> ("thread_get_message", a) ∈ iso, 1:3) &&
        all(a -> ("thread_peek_message", a) ∈ iso, 1:2)
    @test ("message_queue_destroy", 1) ∈ iso
end
