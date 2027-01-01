# ORIGINAL: LK-ONLY — is_message_queue/1, message_queue_property/2 and message_queue_set/2 of THR-T7. Expected values are written from swipl-devel 18168e62's pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 on one thread: `is_message_queue(a)` and `is_message_queue(Blob)` succeed for a named and an anonymous queue; `is_message_queue(nosuch)`, `(_)`, `(1)`, `(main)` and `(foo(x))` fail without an exception, and both a destroyed named and a destroyed anonymous queue fail; `message_queue_property(a, P)` gives `alias(a)` and `size(0)` (no max_size, no waiting), a queue made with `max_size(2)` gives `alias(c), size(0), max_size(2)`, an anonymous queue made with `max_size(3)` gives `size(0), max_size(3)`; `alias(X)`, `size(X)` give one answer, `max_size(X)` and `waiting(X)` fail on an unbounded queue; after two sends and one get `size(X)` gives 1; `message_queue_property(Q, size(S))` gives one answer per queue; `message_queue_property(Q, alias(a))` gives `a`, `alias(nosuch)` none, `max_size(3)` the anonymous queue, `waiting(_)` none, and after a destroy the destroyed queue is no longer listed; the errors are `domain_error(message_queue_property, foo(_))`, `domain_error(message_queue_property, foo)` and `(…, size)` for a bound or an unbound queue, `type_error(message_queue_property, 1)`, `existence_error(message_queue, nosuch)` (also with an unbound property), `type_error(message_queue, 1.5)` and `type_error(message_queue, f(x))`, and after a destroy `existence_error(message_queue, a)` for the property and set goals; `message_queue_set(a, max_size(5))` then `message_queue_property(a, max_size(X))` gives 5 and `max_size(0)` removes the bound; `max_size(-1)` raises `domain_error(not_less_than_zero, -1)`, `max_size(foo)` `type_error(integer, foo)`, `max_size(1.5)` `type_error(integer, 1.5)`, `max_size(_)` `instantiation_error`, `alias(b)` and `size(2)` `domain_error(message_queue_property, …)`, `foo`, `f(1,2)` and `1` `type_error(compound, …)`, an unbound property or queue `instantiation_error`, `nosuch` `existence_error(message_queue, nosuch)`. The queue numbers, the state encoding, the locks, the writer wake-up and the table order are fields no Prolog goal reads, so those rows are hand-written. SINCE THR-T8: swipl answers `message_queue_set(main, max_size(1))`, `message_queue_set(1, max_size(1))` with true and `message_queue_property(main, size(X))` with `size(0)`; the main thread has its queue now (`initPrologThreads!`), so these answer from it (tested in test_thr_t8_class_a_swipl.jl).
# allow-new-artifact: THR-T7, the test of is_message_queue/1, message_queue_property/2 and message_queue_set/2 (design evidence/THREADS-SCOPE/core_design.md row R10, second half)
# test/core_lang/test_thr_t7_class_a_swipl.jl — what THR-T7 added, checked on the code (pin 18168e62):
#   * `is_message_queue` (pl-thread.c:5835-5853): a queue blob or a queue name, not a destroyed queue;
#   * `message_queue_property` (pl-thread.c:5964-6085) with `get_prop_def`, `qprop_list`, `advance_qstate` and the four property functions: one queue or all queues, one property or all, the retry state;
#   * `message_queue_set` (pl-thread.c:6088-6132): `max_size(Size)`, the writer wake-up when the capacity grows, the errors.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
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
            push!(out, LK.kind(c) === LK.SYM && !LK.is_blob(c) ? LK.sym_text(c) : "<other>")   # a blob has no text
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

# every answer of a non-deterministic predicate, as the engine asks for them: the first call, then a redo with the context the predicate
# returned, the bindings undone between the answers; each answer is the vector of the argument terms
function _all(ld, f, args...)::Vector{Vector{_P}}
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    for (i, a) in enumerate(args)
        _put!(ld, t0 + i - 1, a)
    end
    fid = LK.PL_open_foreign_frame(ld)
    out = Vector{Vector{_P}}()
    ctx = _CTX
    for _ in 1:200
        rc = f(ld, t0, n, ctx)
        rc == LK.FFALSE && break
        push!(out, _P[_ans(ld, t0 + i - 1) for i in 1:n])
        (rc & LK.FRG_REDO_MASK) == LK.REDO_PTR || break                              # FTRUE: the last answer
        LK.PL_rewind_foreign_frame(ld, fid)
        ctx = LK.foreign_context{_P}(LK.FRG_REDO, UInt(rc), nothing)
    end
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

# does the answer list hold the pair (the queue with id `qid`, the property `prop`)?
_has(res, qid, prop) =
    any(r -> LK.sym_key(r[1]) == LK.sym_key(qid) && lk_eq(r[2], prop), res)

const _SEND2 = LK.pl_thread_send_message2_va
const _GET2 = LK.pl_thread_get_message2_va
const _CREATE1 = LK.pl_message_queue_create1_va
const _CREATE2 = LK.pl_message_queue_create2_va
const _DESTROY = LK.pl_message_queue_destroy1_va
const _ISQ = LK.pl_is_message_queue1_va
const _PROP = LK.pl_message_queue_property2_va
const _SET = LK.pl_message_queue_set2_va

# a named queue `name` made through message_queue_create/1
function _mkq(ld, name::Symbol)
    ok, _ = _call(ld, _CREATE1, _a(name))
    @assert ok
    return nothing
end

# an anonymous queue made with the options `opts`: its id (the blob)
function _mkanon(gd, ld, opts::_P=LK.mk_nil(_P))
    q = _ref_var(ld)
    ok, _ = _call(ld, _CREATE2, q, opts)
    @assert ok
    return (gd.thread.queue_refs[end]::LK.message_queue{_P}).id::_P
end

_qof(gd, i::Int) = gd.thread.queue_refs[i]::LK.message_queue{_P}

# no queue is locked (a named queue that was destroyed has left its slot)
_unlocked(gd) = all(r -> r === nothing || !islocked(r.mutex), gd.thread.queue_refs)

@testset "S13DIVTHR3 a named queue is let go when it is destroyed (pl-thread.c:5738-5750, 5796-5832)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :s13q)
    n = length(gd.thread.queue_refs)
    q = _qof(gd, n)
    ok, _ = _call(ld, _DESTROY, _a(:s13q))
    @test ok && q.destroyed && !q.initialized
    @test gd.thread.queue_refs[n] === nothing                       # PL_free(queue)
    ok, _ = _call(ld, _ISQ, _a(:s13q))
    @test !ok && LK.PL_exception(ld, 0) == 0
    @test isempty(_all(ld, _PROP, _ref_var(ld), _ref_var(ld)))
    # a name made again is another queue
    _mkq(ld, :s13q)
    @test _qof(gd, length(gd.thread.queue_refs)) !== q
    # a queue with a thread that waits on it stays whole until the thread leaves
    q2 = _qof(gd, length(gd.thread.queue_refs))
    q2.waiting = 1
    ok, _ = _call(ld, _DESTROY, _a(:s13q))
    @test ok && q2.destroyed && q2.initialized
    q2.waiting = 0
    lock(q2.mutex)
    LK.release_message_queue(q2)
    @test !q2.initialized
    # an anonymous queue keeps its number: its blob names it
    id = _mkanon(gd, ld)
    n = length(gd.thread.queue_refs)
    ok, _ = _call(ld, _DESTROY, id)
    @test ok && gd.thread.queue_refs[n] !== nothing && LK.queue_of_blob(gd, id).destroyed
end

@testset "THR-T7 r01: is_message_queue/1 (pl-thread.c:5835-5853)" begin
    gd, ld = _gd_ld()
    ok, _ = _call(ld, _ISQ, _a(:a))                                                  # no queue table yet (swipl: false)
    @test !ok && LK.PL_exception(ld, 0) == 0
    _mkq(ld, :a)
    anon = _mkanon(gd, ld)
    ok, _ = _call(ld, _ISQ, _a(:a))
    @test ok
    ok, _ = _call(ld, _ISQ, anon)                                                    # the blob
    @test ok
    for t in (_a(:nosuch), _v(), _i(1), _a(:main), _c(:foo, _a(:x)), _f(1.5))
        ok, _ = _call(ld, _ISQ, t)
        @test !ok && LK.PL_exception(ld, 0) == 0
    end
    # a destroyed queue is no queue, named or anonymous
    ok, _ = _call(ld, _DESTROY, _a(:a))
    @test ok
    ok, _ = _call(ld, _ISQ, _a(:a))
    @test !ok
    ok, _ = _call(ld, _DESTROY, anon)
    @test ok
    ok, _ = _call(ld, _ISQ, anon)                                                    # the blob names a destroyed queue
    @test !ok && LK.PL_exception(ld, 0) == 0
    _mkq(ld, :a)                                                                     # the name made again is a queue again
    ok, _ = _call(ld, _ISQ, _a(:a))
    @test ok
    @test lk_lock_free(gd, LK.L_THREAD) &&
        _unlocked(gd)
end

@testset "THR-T7 r02: message_queue_property/2 of one queue, one property (pl-thread.c:5863-5927, 5964-6085)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :a)
    ok, _ = _call(ld, _CREATE2, _a(:c), _l(_c(:alias, _a(:c)), _c(:max_size, _i(2))))
    @test ok
    anon = _mkanon(gd, ld, _l(_c(:max_size, _i(3))))
    # alias: a named queue only
    ok, t0 = _call(ld, _PROP, _a(:a), _c(:alias, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:alias, _a(:a)))
    ok, _ = _call(ld, _PROP, _a(:a), _c(:alias, _a(:a)))
    @test ok
    ok, _ = _call(ld, _PROP, _a(:a), _c(:alias, _a(:b)))
    @test !ok && LK.PL_exception(ld, 0) == 0
    ok, _ = _call(ld, _PROP, anon, _c(:alias, _v()))                                 # an anonymous queue has no alias
    @test !ok && LK.PL_exception(ld, 0) == 0
    # size
    ok, t0 = _call(ld, _PROP, _a(:a), _c(:size, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:size, _i(0)))
    ok, _ = _call(ld, _PROP, _a(:a), _c(:size, _i(1)))
    @test !ok && LK.PL_exception(ld, 0) == 0
    # max_size: a bounded queue only
    ok, _ = _call(ld, _PROP, _a(:a), _c(:max_size, _v()))
    @test !ok && LK.PL_exception(ld, 0) == 0
    ok, t0 = _call(ld, _PROP, _a(:c), _c(:max_size, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:max_size, _i(2)))
    ok, t0 = _call(ld, _PROP, anon, _c(:max_size, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:max_size, _i(3)))
    # waiting: only while a thread waits (hand-written: the count is a field)
    ok, _ = _call(ld, _PROP, _a(:a), _c(:waiting, _v()))
    @test !ok && LK.PL_exception(ld, 0) == 0
    qa = _qof(gd, 1)
    qa.waiting = 2
    ok, t0 = _call(ld, _PROP, _a(:a), _c(:waiting, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:waiting, _i(2)))
    qa.waiting = 0
    # the size follows the messages (swipl: 2 sent, 1 taken: size(1))
    for m in (_c(:f, _i(1)), _c(:g, _i(2)))
        ok, _ = _call(ld, _SEND2, _a(:a), m)
        @test ok
    end
    ok, t0 = _call(ld, _PROP, _a(:a), _c(:size, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:size, _i(2)))
    ok, _ = _call(ld, _GET2, _a(:a), _c(:f, _v()))
    @test ok
    ok, t0 = _call(ld, _PROP, _a(:a), _c(:size, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:size, _i(1)))
    @test all(i -> !islocked(_qof(gd, i).mutex), 1:3)                                # the queue is released after the answer
end

@testset "THR-T7 r03: message_queue_property/2 of one queue, every property (pl-thread.c:5964-6085)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :a)
    ok, _ = _call(ld, _CREATE2, _a(:c), _l(_c(:alias, _a(:c)), _c(:max_size, _i(2))))
    @test ok
    anon = _mkanon(gd, ld, _l(_c(:max_size, _i(3))))
    # swipl: a: alias(a), size(0); c: alias(c), size(0), max_size(2); the anonymous queue: size(0), max_size(3)
    res = _all(ld, _PROP, _a(:a), _v())
    @test length(res) == 2 && lk_eq(res[1][2], _c(:alias, _a(:a))) &&
        lk_eq(res[2][2], _c(:size, _i(0)))
    res = _all(ld, _PROP, _a(:c), _v())
    @test length(res) == 3 && lk_eq(res[1][2], _c(:alias, _a(:c))) &&
        lk_eq(res[2][2], _c(:size, _i(0))) &&
        lk_eq(res[3][2], _c(:max_size, _i(2)))
    res = _all(ld, _PROP, anon, _v())
    @test length(res) == 2 && lk_eq(res[1][2], _c(:size, _i(0))) &&
        lk_eq(res[2][2], _c(:max_size, _i(3)))
    # a message and a waiter show in the list (waiting is the last property)
    ok, _ = _call(ld, _SEND2, _a(:a), _c(:f, _i(1)))
    @test ok
    _qof(gd, 1).waiting = 1
    res = _all(ld, _PROP, _a(:a), _v())
    @test length(res) == 3 && lk_eq(res[2][2], _c(:size, _i(1))) &&
        lk_eq(res[3][2], _c(:waiting, _i(1)))
    _qof(gd, 1).waiting = 0
    # the answers are produced by redo: the first call of the two-answer queue returns a retry, the second the last answer
    ctx = LK.foreign_context{_P}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    t0 = LK.PL_new_term_refs(ld, 2)
    LK.putSlotValue!(ld, t0 + 1, _a(:a))
    fid = LK.PL_open_foreign_frame(ld)
    rc = _PROP(ld, t0, 2, ctx)
    @test (rc & LK.FRG_REDO_MASK) == LK.REDO_PTR
    LK.PL_rewind_foreign_frame(ld, fid)
    rc = _PROP(
        ld,
        t0,
        2,
        LK.foreign_context{_P}(LK.FRG_REDO, UInt(rc), nothing)
    )
    @test (rc & LK.FRG_REDO_MASK) == LK.REDO_PTR                                     # size(0) answered; the later properties are tried on a redo
    LK.PL_close_foreign_frame(ld, fid)
    # until the cut the queue is pinned (the C of 10.1.21: pin_message_queue, done_qstate)
    @test _qof(gd, 1).pins == 1 && LK.live_states(ld) == 1
    @test _PROP(
        ld, t0, 2,
        LK.foreign_context{_P}(LK.FRG_CUTTED, UInt(rc), nothing)
    ) == LK.FTRUE
    @test _qof(gd, 1).pins == 0 && LK.live_states(ld) == 0
end

@testset "THR-T7 r04: message_queue_property/2 over every queue (pl-thread.c:5964-6085)" begin
    gd, ld = _gd_ld()
    ok, _ = _call(ld, _PROP, _v(), _c(:size, _v()))                                  # no queue table yet: fail (upstream: `if ( !queueTable ) return false`)
    @test !ok && LK.PL_exception(ld, 0) == 0
    ok, _ = _call(ld, _PROP, _v(), _a(:foo))                                         # ... before the property is read
    @test !ok && LK.PL_exception(ld, 0) == 0
    _mkq(ld, :a)
    ok, _ = _call(ld, _CREATE2, _a(:c), _l(_c(:alias, _a(:c)), _c(:max_size, _i(2))))
    @test ok
    anon = _mkanon(gd, ld, _l(_c(:max_size, _i(3))))
    anon2 = _mkanon(gd, ld)
    # size(S) over the queues: one answer per queue (swipl: four answers, the order is the table's)
    res = _all(ld, _PROP, _v(), _c(:size, _v()))
    @test length(res) == 4
    for q in (_a(:a), _a(:c), anon, anon2)
        @test _has(res, q, _c(:size, _i(0)))
    end
    # alias(a), alias(nosuch), max_size(3), waiting(_)
    res = _all(ld, _PROP, _v(), _c(:alias, _a(:a)))
    @test length(res) == 1 && LK.sym_key(res[1][1]) == _key(:a)
    res = _all(ld, _PROP, _v(), _c(:alias, _a(:nosuch)))
    @test isempty(res) && LK.PL_exception(ld, 0) == 0
    res = _all(ld, _PROP, _v(), _c(:max_size, _i(3)))
    @test length(res) == 1 && LK.sym_key(res[1][1]) == LK.sym_key(anon)
    res = _all(ld, _PROP, _v(), _c(:waiting, _v()))
    @test isempty(res)
    _qof(gd, 2).waiting = 3                                                          # the queue c
    res = _all(ld, _PROP, _v(), _c(:waiting, _v()))
    @test length(res) == 1 && LK.sym_key(res[1][1]) == _key(:c) &&
        lk_eq(res[1][2], _c(:waiting, _i(3)))
    _qof(gd, 2).waiting = 0
    # a bound alias: the answers name the queue by the alias atom
    res = _all(ld, _PROP, _v(), _c(:alias, _v()))
    @test length(res) == 2 && _has(res, _a(:a), _c(:alias, _a(:a))) &&
        _has(res, _a(:c), _c(:alias, _a(:c)))
    # queue and property both unbound: every property of every queue (swipl after the destroys below)
    ok, _ = _call(ld, _DESTROY, _a(:a))
    @test ok
    ok, _ = _call(ld, _DESTROY, anon2)
    @test ok
    ok, _ = _call(ld, _SEND2, anon, _c(:f, _i(1)))
    @test ok
    res = _all(ld, _PROP, _v(), _v())
    @test length(res) == 5                                                           # c: alias, size, max_size; anon: size, max_size
    @test _has(res, _a(:c), _c(:alias, _a(:c))) && _has(res, _a(:c), _c(:size, _i(0))) &&
        _has(res, _a(:c), _c(:max_size, _i(2)))
    @test _has(res, anon, _c(:size, _i(1))) && _has(res, anon, _c(:max_size, _i(3)))
    @test !any(
        r -> LK.sym_key(r[1]) == _key(:a) || LK.sym_key(r[1]) == LK.sym_key(anon2), res
    )    # destroyed queues are not listed
    res = _all(ld, _PROP, _v(), _c(:size, _v()))
    @test length(res) == 2
    # a name made again after its destroy is listed once, by the number it was given
    _mkq(ld, :a)
    res = _all(ld, _PROP, _v(), _c(:alias, _a(:a)))
    @test length(res) == 1
    @test lk_lock_free(gd, LK.L_THREAD) &&
        _unlocked(gd)
end

@testset "THR-T7 r05: message_queue_property/2 errors (pl-thread.c:5964-6085, 8375-8399)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :a)
    for (prop, want) in (
        (_c(:foo, _v()), ["domain_error", "message_queue_property", "<other>"]),
        (_a(:foo), ["domain_error", "message_queue_property", "foo"]),
        (_a(:size), ["domain_error", "message_queue_property", "size"]),                 # an atom is the functor size/0
        (_c(:size, _i(1), _i(2)), ["domain_error", "message_queue_property", "<other>"]),
        (_i(1), ["type_error", "message_queue_property", "<other>"])
    )
        ok, _ = _call(ld, _PROP, _a(:a), prop)                                       # a bound queue
        @test !ok && _formal(ld) == want
        ok, _ = _call(ld, _PROP, _v(), prop)                                         # an unbound queue (the table exists now)
        @test !ok && _formal(ld) == want
    end
    # the queue is checked first
    ok, _ = _call(ld, _PROP, _a(:nosuch), _c(:size, _v()))
    @test !ok && _formal(ld) == ["existence_error", "message_queue", "nosuch"]
    ok, _ = _call(ld, _PROP, _a(:nosuch), _v())
    @test !ok && _formal(ld) == ["existence_error", "message_queue", "nosuch"]
    ok, _ = _call(ld, _PROP, _a(:nosuch), _a(:foo))
    @test !ok && _formal(ld) == ["existence_error", "message_queue", "nosuch"]
    ok, _ = _call(ld, _PROP, _f(1.5), _c(:size, _v()))
    @test !ok && _formal(ld) == ["type_error", "message_queue", "<other>"]
    ok, _ = _call(ld, _PROP, _c(:f, _a(:x)), _c(:size, _v()))
    @test !ok && _formal(ld) == ["type_error", "message_queue", "<other>"]
    # a destroyed queue
    ok, _ = _call(ld, _DESTROY, _a(:a))
    @test ok
    ok, _ = _call(ld, _PROP, _a(:a), _c(:size, _v()))
    @test !ok && _formal(ld) == ["existence_error", "message_queue", "a"]
    anon = _mkanon(gd, ld)
    ok, _ = _call(ld, _DESTROY, anon)
    @test ok
    ok, _ = _call(ld, _PROP, anon, _c(:size, _v()))
    @test !ok && _formal(ld) == ["existence_error", "message_queue", "<other>"]
    @test LK.PL_exception(ld, 0) == 0 && lk_lock_free(gd, LK.L_THREAD)
    @test _unlocked(gd)
end

@testset "THR-T7 r06: message_queue_set/2 (pl-thread.c:6088-6132)" begin
    gd, ld = _gd_ld()
    _mkq(ld, :a)
    qa = _qof(gd, 1)
    anon = _mkanon(gd, ld)
    ok, _ = _call(ld, _SET, _a(:a), _c(:max_size, _i(5)))
    @test ok && qa.max_size == 5 && !islocked(qa.mutex)
    ok, t0 = _call(ld, _PROP, _a(:a), _c(:max_size, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:max_size, _i(5)))
    ok, _ = _call(ld, _SET, _a(:a), _c(:max_size, _i(0)))                            # 0: no bound (swipl: max_size(X) fails)
    @test ok && qa.max_size == 0
    ok, _ = _call(ld, _PROP, _a(:a), _c(:max_size, _v()))
    @test !ok && LK.PL_exception(ld, 0) == 0
    ok, _ = _call(ld, _SET, anon, _c(:max_size, _i(7)))                              # the blob (swipl: max_size(7))
    @test ok && _qof(gd, 2).max_size == 7
    ok, t0 = _call(ld, _PROP, anon, _c(:max_size, _v()))
    @test ok && lk_eq(_ans(ld, t0 + 1), _c(:max_size, _i(7)))
    # the errors (swipl 10.1.20)
    for (prop, want) in (
        (_c(:max_size, _i(-1)), ["domain_error", "not_less_than_zero", "<other>"]),
        (_c(:max_size, _a(:foo)), ["type_error", "integer", "foo"]),
        (_c(:max_size, _f(1.5)), ["type_error", "integer", "<other>"]),
        (_c(:max_size, _v()), ["instantiation_error"]),
        (_c(:alias, _a(:b)), ["domain_error", "message_queue_property", "<other>"]),
        (_c(:size, _i(2)), ["domain_error", "message_queue_property", "<other>"]),
        (_a(:foo), ["type_error", "compound", "foo"]),
        (_c(:f, _i(1), _i(2)), ["type_error", "compound", "<other>"]),
        (_v(), ["instantiation_error"]),
        (_i(1), ["type_error", "compound", "<other>"])
    )
        ok, _ = _call(ld, _SET, _a(:a), prop)
        @test !ok && _formal(ld) == want
        @test !islocked(qa.mutex)                                                    # the queue is released on every error
    end
    @test qa.max_size == 0                                                           # no error changed the bound
    ok, _ = _call(ld, _SET, _a(:nosuch), _c(:max_size, _i(1)))
    @test !ok && _formal(ld) == ["existence_error", "message_queue", "nosuch"]
    ok, _ = _call(ld, _SET, _v(), _c(:max_size, _i(1)))
    @test !ok && _formal(ld) == ["instantiation_error"]
    ok, _ = _call(ld, _DESTROY, _a(:a))
    @test ok
    ok, _ = _call(ld, _SET, _a(:a), _c(:max_size, _i(1)))
    @test !ok && _formal(ld) == ["existence_error", "message_queue", "a"]
    @test LK.PL_exception(ld, 0) == 0 && lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-T7 r07: a larger max_size wakes the writers waiting for room (pl-thread.c:6108-6113)" begin
    gd, ld = _gd_ld()
    ok, _ = _call(ld, _CREATE2, _a(:w), _l(_c(:max_size, _i(2))))
    @test ok
    q = _qof(gd, 1)
    @test q.drain_var isa Threads.Condition
    q.wait_for_drain = 1                                                             # a writer waits for room
    ready = Channel{Nothing}(1)
    waiter = @async begin
        lock(q.mutex)
        try
            put!(ready, nothing)
            wait(q.drain_var::Threads.Condition)
        finally
            unlock(q.mutex)
        end
        :woken
    end
    take!(ready)
    # the same size and a smaller one do not signal
    ok, _ = _call(ld, _SET, _a(:w), _c(:max_size, _i(2)))
    @test ok && q.max_size == 2
    ok, _ = _call(ld, _SET, _a(:w), _c(:max_size, _i(1)))
    @test ok && q.max_size == 1
    @test timedwait(() -> istaskdone(waiter), 0.3) === :timed_out
    # a larger one does
    ok, _ = _call(ld, _SET, _a(:w), _c(:max_size, _i(4)))
    @test ok && q.max_size == 4
    @test timedwait(() -> istaskdone(waiter), 20.0) === :ok
    @test fetch(waiter) === :woken
    q.wait_for_drain = 0
    # no writer waiting: a larger size signals nothing
    _mkq(ld, :u)
    ok, _ = _call(ld, _SET, _a(:u), _c(:max_size, _i(9)))
    @test ok && _qof(gd, 2).max_size == 9
    @test _qof(gd, 2).drain_var isa Threads.Condition                                # every queue has the writers' condition (10.1.21)
    ok, _ = _call(ld, _SET, _a(:u), _c(:max_size, _i(0)))
    @test ok && _qof(gd, 2).max_size == 0
end

@testset "THR-T7 r08: the property state, `get_prop_def` and the queue order (pl-thread.c:5913-5961, 8375-8399)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test LK.qprop_list == (:alias, :size, :max_size, :waiting)
    # get_prop_def: (1, index) for a property, (0, 0) for a variable, (-1, 0) with the error
    r(t) = (LK._queue_get_prop_def(ld, _ref(ld, t)), _formal(ld))
    @test r(_c(:alias, _v())) == ((1, 1), nothing) &&
        r(_c(:size, _v())) == ((1, 2), nothing)
    @test r(_c(:max_size, _v())) == ((1, 3), nothing) &&
        r(_c(:waiting, _i(1))) == ((1, 4), nothing)
    @test r(_v()) == ((0, 0), nothing)
    @test r(_a(:foo)) == ((-1, 0), ["domain_error", "message_queue_property", "foo"])
    @test r(_i(3)) == ((-1, 0), ["type_error", "message_queue_property", "<other>"])
    # the queues come in the order of their creation, the destroyed and the replaced ones are skipped (the C of 10.1.21: next_enum_queue)
    order() = (st=LK.qprop_enum(true, 0, nothing, UInt64(0), 1, false);
        out=Int[];
        while LK.next_enum_queue(ld, st)
            push!(out, st.x)
        end;
        out)
    @test order() == Int[]                                                           # no table
    _mkq(ld, :a)                                                                     # 1
    _mkq(ld, :b)                                                                     # 2
    anon = _mkanon(gd, ld)                                                           # 3
    @test order() == [1, 2, 3]
    ok, _ = _call(ld, _DESTROY, _a(:b))
    @test ok
    @test order() == [1, 3]
    _mkq(ld, :b)                                                                     # 4: the new b
    @test order() == [1, 3, 4]
    # advance_qstate: properties first, then the queue
    adv(x, e, ep, p) = (st=LK.qprop_enum(e, x, nothing, UInt64(0), p, ep);
        more=LK.advance_qstate(ld, st);
        res=(more, st.x, st.p);
        LK.release_enum_queue(ld, st);
        res)
    @test adv(1, true, true, 1) == (true, 1, 2)
    @test adv(1, true, true, 4) == (true, 3, 1)                                      # properties done: the next queue, first property
    @test adv(4, true, true, 4) == (false, 4, 1)                                     # the last queue, the last property
    @test adv(1, true, false, 3) == (true, 3, 3)                                     # one property over the queues: the same property
    @test adv(1, false, true, 2) == (true, 1, 3)                                     # one queue, every property
    @test adv(1, false, true, 4) == (false, 1, 1)
    @test adv(1, false, false, 2) == (false, 1, 2)                                   # one queue, one property: no redo
end

@testset "THR-T7 r09: the registration table (pl-thread.c:8873-8885)" begin
    names = [(e.predicate_name, e.arity) for e in LK.PL_predicates_from_thread]
    for want in (
        ("thread_exit", 1), ("message_queue_create", 1), ("message_queue_create", 2),
        ("thread_send_message", 2), ("thread_send_message", 3), ("thread_get_message", 1),
        ("thread_get_message", 2), ("thread_get_message", 3), ("thread_peek_message", 1),
        ("thread_peek_message", 2), ("message_queue_destroy", 1),
        ("message_queue_property", 2),
        ("message_queue_set", 2), ("is_message_queue", 1)
    )
        @test count(==(want), names) == 1
    end
    @test length(names) >= 14
    @test all(e -> (e.flags & LK.PL_FA_VARARGS) != 0, LK.PL_predicates_from_thread)
    ext(n, a) = only(
        filter(
            e -> e.predicate_name == n && e.arity == a,
            collect(LK.PL_predicates_from_thread)
        )
    )
    @test (ext("message_queue_property", 2).flags & LK.PL_FA_NONDETERMINISTIC) != 0
    @test (ext("message_queue_property", 2).flags & LK.PL_FA_ISO) != 0                # NDET|PL_FA_ISO
    @test (
        ext("message_queue_set", 2).flags & (LK.PL_FA_NONDETERMINISTIC | LK.PL_FA_ISO)
    ) == 0
    @test (ext("is_message_queue", 1).flags & (LK.PL_FA_NONDETERMINISTIC | LK.PL_FA_ISO)) ==
        0
    @test all(
        e -> (e.flags & LK.PL_FA_NONDETERMINISTIC) == 0,
        filter(
            e -> !(e.predicate_name in ("message_queue_property", "thread_property")),
            collect(LK.PL_predicates_from_thread)
        )
    )
end
