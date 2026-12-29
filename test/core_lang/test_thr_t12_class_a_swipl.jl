# ORIGINAL: LK-ONLY — the user mutexes of THR-T12 (pl-mutex.c: mutexCreate, unlocked_pl_mutex_create, get_mutex, PL_mutex_lock/trylock/unlock, mutex_destroy, try_really_destroy_mutex, mutex_unlock_all, pl_with_mutex). Expected values are hand-written from pl-mutex.c at the pin 18168e62 (swipl 10.1.20 was NOT asked: the step is edit-only), and each is what swipl answers by its documented behaviour: mutex_create/1 on a taken name raises permission_error(create, mutex, Name); a term that is neither an atom nor a variable raises type_error(mutex, T); mutex_unlock/1 of an unknown mutex raises existence_error(mutex, M), of a mutex another thread holds permission_error(unlock, mutex, M) with the message "not owner", of an unlocked one the same error with "not locked"; with_mutex/2 runs its goal as once/1 and unlocks on success, failure and exception; mutex_destroy/1 of a held mutex marks it and the last unlock destroys it. The mutex predicates have no registration yet (their PRED_DEFs are THR-T13's), so the test calls the Julia functions of the PRED_IMPLs directly, on the term references of the calling engine; with_mutex/2 is registered and runs as a goal. A thread's lock, unlock and trylock are called with that thread's engine (`LK._thread_ld`) from the test's task: they read only the engine's thread id. The first run on a machine with swipl should compare r01-r03 and r06. Nothing prints in a thread.
# allow-new-artifact: THR-T12, the test of the user mutexes (design evidence/THREADS-SCOPE/core_design.md row R4 (a))
# test/core_lang/test_thr_t12_class_a_swipl.jl — what THR-T12 checks on the code (pin 18168e62):
#   * `mutexCreate`, `unlocked_pl_mutex_create`, `get_mutex` (pl-mutex.c): a named and an anonymous mutex, mutex_create/2 with alias(_), the table, the errors;
#   * `PL_mutex_lock`, `PL_mutex_trylock`, `PL_mutex_unlock` (pl-mutex.c:346-435): the owner, the count, the wait for a held lock;
#   * `mutex_unlock/1`'s errors, `mutex_destroy/1` and `try_really_destroy_mutex` (the auto_destroy of a held mutex), `mutex_unlock_all/0`;
#   * `pl_with_mutex` (pl-mutex.c:758-777): once, the unlock on success, failure and exception.
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-mutex.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

# a booted database with the test's predicates, its engine attached to the calling task as the main thread, with an open foreign frame
#   t12_two.  t12_two.                      % two solutions: with_mutex/2 takes the first
#   t12_hit :- thread_send_message(main, t12_hit).
#   t12_in_wait :- thread_send_message(main, t12_in), thread_get_message(t12_go).
#   t12_wait :- thread_get_message(t12_go).
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    _radd!(db, _rs("t12_two"))
    _radd!(db, _rs("t12_two"))
    _radd!(db, _rs("t12_hit"), _rf("thread_send_message", _rs("main"), _rs("t12_hit")))
    _radd!(
        db,
        _rs("t12_in_wait"),
        _rconj(
            _rf("thread_send_message", _rs("main"), _rs("t12_in")),
            _rf("thread_get_message", _rs("t12_go"))
        )
    )
    _radd!(db, _rs("t12_wait"), _rf("thread_get_message", _rs("t12_go")))
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

_ref_var(ld)::Int = LK.PL_new_term_ref(ld)

# the formal part of the pending exception as texts (a symbol as its name, any other child as "<other>") and the message of its context ("" when none), the exception cleared (nothing: none pending)

# a symbol that is a blob (a mutex) has no text: `sym_text` refuses it (ArgumentError), the formal term shows it as "<other>"
_symtext_or_other(c) =
    try
        LK.sym_text(c)
    catch e
        e isa ArgumentError ? "<other>" : rethrow()
    end

function _exc(ld)::Union{Nothing, Tuple{Vector{String}, String}}
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return nothing
    e = lk_answer(ld, ex)
    f = LK.child(e, 2)
    out = String[]
    if LK.kind(f) === LK.SYM
        push!(out, LK.sym_text(f))
    else
        for i in 1:LK.nchildren(f)
            c = LK.child(f, i)
            push!(out, LK.kind(c) === LK.SYM ? _symtext_or_other(c) : "<other>")
        end
    end
    msg = ""
    if LK.nchildren(e) >= 3
        ctx = LK.child(e, 3)
        if LK.kind(ctx) !== LK.SYM && LK.nchildren(ctx) >= 3
            m = LK.child(ctx, 3)
            LK.kind(m) === LK.SYM && (msg = LK.sym_text(m))
        end
    end
    LK.PL_clear_exception(ld)
    return out, msg
end
_formal(ld) = (r=_exc(ld); r === nothing ? nothing : r[1])

# the pending exception is the ball `b` (a plain throw/1), cleared
function _ball_is(ld, b::_R)::Bool
    ex = LK.PL_exception(ld, 0)
    ex == 0 && return false
    ok = lk_eq(lk_answer(ld, ex), b)
    LK.PL_clear_exception(ld)
    return ok
end

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_R) = LK.putSlotValue!(ld, dst + 1, x)
# a mutex function of src/pl-mutex.jl `f(ld, A1, ...)` on arguments given as term references (copied) or terms: `(its answer, first reference)`
function _mc(ld, f, args...)
    n = length(args)
    t0 = LK.PL_new_term_refs(ld, n)
    for (i, a) in enumerate(args)
        _put!(ld, t0 + i - 1, a)
    end
    return f(ld, ntuple(i -> t0 + i - 1, n)...), t0
end
# a foreign predicate of src/pl-thread.jl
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
const _PEEK2 = LK.pl_thread_peek_message2_va
const _SEND2 = LK.pl_thread_send_message2_va

_opts(xs::_R...) = _rlist(xs...)

# thread_get_message(main, Name, [timeout(20)]) and thread_peek_message(main, Name)
_got(ld, name) =
    first(_call(ld, _GET3, _rs("main"), _rs(name), _opts(_rf("timeout", _rg(20.0)))))
_peek(ld, name) = first(_call(ld, _PEEK2, _rs("main"), _rs(name)))

# run a goal in user through callProlog (the exception stays pending when it raises)
function _run(gd, ld, goal::_R)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    return LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
end

_ended(info)::Bool =
    timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok &&
    !istaskfailed(info.task::Task)

# the id `alloc_thread` hands out next: the slot freed last, else the next one never used
_next_tid(gd)::Int =
    isempty(gd.thread.free) ? gd.thread.highest_allocated + 1 : last(gd.thread.free)

# create a thread running `goal` with `alias`: its record
function _spawn(gd, ld, goal::_R, alias::String)
    tid = _next_tid(gd)
    ok, _ = _call(ld, _CREATE3, goal, _ref_var(ld), _opts(_rf("alias", _rs(alias))))
    @assert ok
    return gd.thread.infos[tid]
end

# the record of the mutex a term reference names (`nothing` after an error, which stays pending)
function _rec(ld, ref::Int)
    m = LK.get_mutex(ld, ref, false)
    m === nothing || LK.put_mutex(ld, m)                # get_mutex claims the mutex (10.1.21)
    return m
end
# the record of the named mutex `name`
function _named(ld, name::String)
    r = _ref_var(ld)
    _put!(ld, r, _rs(name))
    return _rec(ld, r)
end

@testset "THR-T12 r01: mutex_create/1 and /2, named and anonymous, the table and the errors (pl-mutex.c unlocked_pl_mutex_create, mutexCreate; swipl: permission_error(create, mutex, M), type_error(mutex, 1))" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    @test ts.mutex_table !== nothing
    # a named mutex
    ok, _ = _mc(ld, LK.mutex_create1, _rs("t12a"))
    @test ok && lk_lock_free(gd, LK.L_UMUTEX)
    m = _named(ld, "t12a")
    @test m !== nothing && !m.anonymous && m.owner == 0 && m.count == 0 && !m.destroyed &&
        !m.auto_destroy && m.initialized
    @test lk_eq(m.id, _rs("t12a"))                                 # the record's id is the name
    @test ts.mutex_refs[m.serial] === m
    @test LK.lookupHTable(ts.mutex_table, LK.sym_key(_rs("t12a"))) == UInt64(m.serial)
    # the taken name
    ok, _ = _mc(ld, LK.mutex_create1, _rs("t12a"))
    @test !ok && _formal(ld) == ["permission_error", "create", "mutex", "t12a"]
    @test lk_lock_free(gd, LK.L_UMUTEX)
    # neither an atom nor a variable
    ok, _ = _mc(ld, LK.mutex_create1, _rg(1))
    @test !ok && _formal(ld) == ["type_error", "mutex", "<other>"]
    @test lk_lock_free(gd, LK.L_UMUTEX)
    # an anonymous mutex: a blob, unified with the variable; two of them differ
    v1 = _ref_var(ld)
    ok, _ = _mc(ld, LK.mutex_create1, v1)
    @test ok
    ma = _rec(ld, v1)
    @test ma !== nothing && ma.anonymous && LK.is_blob(ma.id) && ma.serial != m.serial
    v2 = _ref_var(ld)
    ok, _ = _mc(ld, LK.mutex_create1, v2)
    mb = _rec(ld, v2)
    @test ok && mb !== nothing && mb !== ma && mb.serial != ma.serial &&
        !lk_eq(_ans(ld, v1), _ans(ld, v2))
    @test lk_eq(_ans(ld, v1), _ans(ld, v1)) && _rec(ld, v1) === ma  # the blob finds its mutex again
    # mutex_create/2 with alias(Name): the id is unified with the alias, the mutex is entered under it
    v3 = _ref_var(ld)
    ok, _ = _mc(ld, LK.mutex_create2, v3, _opts(_rf("alias", _rs("t12b"))))
    @test ok && lk_eq(_ans(ld, v3), _rs("t12b"))
    mc = _named(ld, "t12b")
    @test mc !== nothing && !mc.anonymous && mc !== m
    # mutex_create/2 without options: anonymous
    v4 = _ref_var(ld)
    ok, _ = _mc(ld, LK.mutex_create2, v4, _rnil())
    md = _rec(ld, v4)
    @test ok && md !== nothing && md.anonymous
    # alias(Name) against a bound id that is another atom, and against a taken alias
    ok, _ = _mc(ld, LK.mutex_create2, _rs("foo"), _opts(_rf("alias", _rs("bar"))))
    @test !ok && _formal(ld) == ["uninstantiation_error", "foo"]
    ok, _ = _mc(ld, LK.mutex_create2, _ref_var(ld), _opts(_rf("alias", _rs("t12a"))))
    @test !ok && _formal(ld) == ["permission_error", "create", "mutex", "t12a"]
    @test lk_lock_free(gd, LK.L_UMUTEX)
end

@testset "THR-T12 r02: lock and unlock count, the owner, the errors of mutex_unlock/1 (pl-mutex.c PL_mutex_lock, PL_mutex_unlock, mutex_unlock; swipl: 'not owner', 'not locked', existence_error(mutex, M))" begin
    gd, ld = _gd_ld()
    me = ld.thread_info.pl_tid
    @test me == 1
    # lock creates the mutex when it is not yet made (get_mutex(create = true))
    ok, _ = _mc(ld, LK.mutex_lock, _rs("t12l"))
    m = _named(ld, "t12l")
    @test ok && m !== nothing && m.owner == me && m.count == 1 && m.mutex.locked
    # a second lock of the owner counts up, the system lock is taken once
    ok, _ = _mc(ld, LK.mutex_lock, _rs("t12l"))
    @test ok && m.owner == me && m.count == 2
    # a trylock of the owner counts up as well
    ok, _ = _mc(ld, LK.mutex_trylock, _rs("t12l"))
    @test ok && m.count == 3
    for want in (2, 1)
        ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12l"))
        @test ok && m.count == want && m.owner == me && m.mutex.locked
    end
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12l"))
    @test ok && m.count == 0 && m.owner == 0 && !m.mutex.locked
    # an unlocked mutex: "not locked"
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12l"))
    @test !ok && _exc(ld) == (["permission_error", "unlock", "mutex", "t12l"], "not locked")
    @test m.count == 0 && m.owner == 0
    # an unknown mutex (get_mutex(create = false))
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12nosuch"))
    @test !ok && _formal(ld) == ["existence_error", "mutex", "t12nosuch"]
    @test _named(ld, "t12nosuch") === nothing &&
        _formal(ld) == ["existence_error", "mutex", "t12nosuch"]
    # an anonymous mutex locks and unlocks through its blob
    v = _ref_var(ld)
    ok, _ = _mc(ld, LK.mutex_create1, v)
    ma = _rec(ld, v)
    @test ok && ma !== nothing
    ok, _ = _mc(ld, LK.mutex_lock, v)
    @test ok && ma.owner == me && ma.count == 1
    ok, _ = _mc(ld, LK.mutex_unlock, v)
    @test ok && ma.owner == 0 && ma.count == 0
    # a thread holds the mutex: its unlock by main is "not owner" and changes nothing
    info = _spawn(gd, ld, _rs("t12_wait"), "t12w1")
    tld = LK._thread_ld(ld, info)
    @test tld !== nothing && tld.thread_info.pl_tid == info.pl_tid && info.pl_tid != me
    @test LK.PL_mutex_lock(tld, m)
    @test m.owner == info.pl_tid && m.count == 1 && m.mutex.locked
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12l"))
    @test !ok && _exc(ld) == (["permission_error", "unlock", "mutex", "t12l"], "not owner")
    @test m.owner == info.pl_tid && m.count == 1
    @test !LK.PL_mutex_unlock(ld, m) && m.owner == info.pl_tid     # PL_mutex_unlock of a non-owner answers false
    @test LK.PL_mutex_unlock(tld, m) && m.owner == 0 && !m.mutex.locked
    ok, _ = _call(ld, _SEND2, _rs("t12w1"), _rs("t12_go"))
    @test ok && _ended(info)
end

@testset "THR-T12 r03: trylock while another thread holds the mutex fails, and succeeds after the unlock (pl-mutex.c PL_mutex_trylock)" begin
    gd, ld = _gd_ld()
    me = ld.thread_info.pl_tid
    ok, _ = _mc(ld, LK.mutex_create1, _rs("t12t"))
    m = _named(ld, "t12t")
    @test ok && m !== nothing
    ok, _ = _mc(ld, LK.mutex_lock, _rs("t12t"))
    @test ok && m.owner == me
    info = _spawn(gd, ld, _rs("t12_wait"), "t12w2")
    tld = LK._thread_ld(ld, info)
    @test tld !== nothing
    # the second thread's trylock: false, the owner and the count are main's
    @test !LK.PL_mutex_trylock(tld, m)
    @test m.owner == me && m.count == 1 && m.mutex.locked
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12t"))
    @test ok && m.owner == 0
    # now the second thread gets it, and main's trylock (the predicate) answers false
    @test LK.PL_mutex_trylock(tld, m) && m.owner == info.pl_tid && m.count == 1
    ok, _ = _mc(ld, LK.mutex_trylock, _rs("t12t"))
    @test !ok && LK.PL_exception(ld, 0) == 0 && m.owner == info.pl_tid
    @test LK.PL_mutex_unlock(tld, m)
    ok, _ = _mc(ld, LK.mutex_trylock, _rs("t12t"))
    @test ok && m.owner == me && m.count == 1
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12t"))
    @test ok
    ok, _ = _call(ld, _SEND2, _rs("t12w2"), _rs("t12_go"))
    @test ok && _ended(info)
end

@testset "THR-T12 r04: a thread that waits for a held mutex is woken by the unlock; a thread holding a mutex excludes main (pl-mutex.c PL_mutex_lock's timed wait, pl_with_mutex)" begin
    gd, ld = _gd_ld()
    me = ld.thread_info.pl_tid
    ok, _ = _mc(ld, LK.mutex_lock, _rs("t12c"))
    m = _named(ld, "t12c")
    @test ok && m !== nothing && m.owner == me
    # the thread blocks in with_mutex/2 until main unlocks: its goal's message cannot arrive while main holds the mutex
    info = _spawn(gd, ld, _rf("with_mutex", _rs("t12c"), _rs("t12_hit")), "t12w3")
    @test !_peek(ld, "t12_hit")
    @test m.owner == me && m.count == 1
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12c"))
    @test ok
    @test _got(ld, "t12_hit")                                     # the waiter took the lock, ran the goal, unlocked
    @test _ended(info)
    @test m.owner == 0 && m.count == 0 && !m.mutex.locked
    # a thread inside with_mutex/2 holds the mutex: main's trylock fails until the thread leaves
    info = _spawn(gd, ld, _rf("with_mutex", _rs("t12c"), _rs("t12_in_wait")), "t12w4")
    @test _got(ld, "t12_in")
    @test m.owner == info.pl_tid && m.count == 1
    ok, _ = _mc(ld, LK.mutex_trylock, _rs("t12c"))
    @test !ok && m.owner == info.pl_tid
    ok, _ = _call(ld, _SEND2, _rs("t12w4"), _rs("t12_go"))
    @test ok && _ended(info)
    @test m.owner == 0 && m.count == 0
    ok, _ = _mc(ld, LK.mutex_trylock, _rs("t12c"))
    @test ok && m.owner == me
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12c"))
    @test ok
end

@testset "THR-T12 r05: with_mutex/2 runs the goal once and unlocks after success, failure and exception (pl-mutex.c pl_with_mutex)" begin
    gd, ld = _gd_ld()
    me = ld.thread_info.pl_tid
    # success: once, the mutex is made, locked during the goal, unlocked after it
    @test _run(
        gd, ld, _rf("with_mutex", _rs("t12m"), _rf(",", _rs("t12_two"), _rs("t12_hit")))
    )
    m = _named(ld, "t12m")
    @test m !== nothing && m.owner == 0 && m.count == 0 && !m.mutex.locked
    @test _got(ld, "t12_hit") && !_peek(ld, "t12_hit")
    # the goal sees the mutex held by main: a nested with_mutex/2 on the same mutex counts 2 then 1 then 0
    @test _run(
        gd,
        ld,
        _rf("with_mutex", _rs("t12m"), _rf("with_mutex", _rs("t12m"), _rs("t12_hit")))
    )
    @test m.owner == 0 && m.count == 0 && _got(ld, "t12_hit")
    # failure: false, unlocked
    @test !_run(gd, ld, _rf("with_mutex", _rs("t12m"), _rs("fail")))
    @test LK.PL_exception(ld, 0) == 0 && m.owner == 0 && m.count == 0 && !m.mutex.locked
    # exception: the ball is passed on, unlocked
    @test !_run(gd, ld, _rf("with_mutex", _rs("t12m"), _rf("throw", _rs("t12_oops"))))
    @test _ball_is(ld, _rs("t12_oops")) && m.owner == 0 && m.count == 0 && !m.mutex.locked
    # an anonymous mutex id (a variable would make a fresh one on each call, so the blob is made first)
    v = _ref_var(ld)
    ok, _ = _mc(ld, LK.mutex_create1, v)
    ma = _rec(ld, v)
    @test ok && ma !== nothing
    @test _run(gd, ld, _rf("with_mutex", _ans(ld, v), _rs("t12_hit")))
    @test ma.owner == 0 && ma.count == 0 && _got(ld, "t12_hit")
    # a type error before any lock
    @test !_run(gd, ld, _rf("with_mutex", _rg(1), _rs("true")))
    @test _formal(ld) == ["type_error", "mutex", "<other>"]
    @test m.owner == 0 && me == 1
end

@testset "THR-T12 r06: mutex_destroy/1: a free mutex goes at once, a held one at its last unlock (pl-mutex.c try_really_destroy_mutex, mutex_unlock; swipl: existence_error afterwards)" begin
    gd, ld = _gd_ld()
    ts = gd.thread
    # a free named mutex
    ok, _ = _mc(ld, LK.mutex_create1, _rs("t12d1"))
    m1 = _named(ld, "t12d1")
    @test ok && m1 !== nothing
    ok, _ = _mc(ld, LK.mutex_destroy, _rs("t12d1"))
    @test ok && m1.destroyed && !m1.initialized && !m1.auto_destroy && !m1.mutex.locked &&
        m1.owner == 0
    @test LK.lookupHTable(ts.mutex_table, LK.sym_key(_rs("t12d1"))) == LK.NULL_VALUE
    @test _named(ld, "t12d1") === nothing &&
        _formal(ld) == ["existence_error", "mutex", "t12d1"]
    ok, _ = _mc(ld, LK.mutex_destroy, _rs("t12d1"))
    @test !ok && _formal(ld) == ["existence_error", "mutex", "t12d1"]
    @test lk_lock_free(gd, LK.L_UMUTEX)
    # a held mutex: marked, destroyed by the last unlock only
    ok, _ = _mc(ld, LK.mutex_lock, _rs("t12d2"))
    m2 = _named(ld, "t12d2")
    ok2, _ = _mc(ld, LK.mutex_lock, _rs("t12d2"))
    @test ok && ok2 && m2 !== nothing && m2.count == 2
    ok, _ = _mc(ld, LK.mutex_destroy, _rs("t12d2"))
    @test ok && m2.auto_destroy && !m2.destroyed && m2.count == 2 && m2.owner == 1    # the trial lock inside is undone
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12d2"))
    @test ok && m2.count == 1 && !m2.destroyed
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12d2"))
    @test ok && m2.destroyed && m2.count == 0 && m2.owner == 0 && !m2.mutex.locked
    @test _named(ld, "t12d2") === nothing &&
        _formal(ld) == ["existence_error", "mutex", "t12d2"]
    # a name is free again: a lock makes a new mutex
    ok, _ = _mc(ld, LK.mutex_lock, _rs("t12d2"))
    m2b = _named(ld, "t12d2")
    @test ok && m2b !== nothing && m2b !== m2 && !m2b.destroyed && m2b.owner == 1
    ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12d2"))
    @test ok
    # an anonymous mutex: destroyed, its blob raises existence_error
    v = _ref_var(ld)
    ok, _ = _mc(ld, LK.mutex_create1, v)
    ma = _rec(ld, v)
    @test ok && ma !== nothing
    ok, _ = _mc(ld, LK.mutex_destroy, v)
    @test ok && ma.destroyed
    @test _rec(ld, v) === nothing && _formal(ld)[1:2] == ["existence_error", "mutex"]
    # a mutex a thread holds: marked, the thread's unlock destroys it (no trial lock can take it)
    info = _spawn(gd, ld, _rs("t12_wait"), "t12w5")
    tld = LK._thread_ld(ld, info)
    ok, _ = _mc(ld, LK.mutex_create1, _rs("t12d3"))
    m3 = _named(ld, "t12d3")
    @test ok && m3 !== nothing && tld !== nothing
    @test LK.PL_mutex_lock(tld, m3)
    ok, _ = _mc(ld, LK.mutex_destroy, _rs("t12d3"))
    @test ok && m3.auto_destroy && !m3.destroyed && m3.owner == info.pl_tid
    @test LK.PL_mutex_unlock(tld, m3)                              # (the predicate's unlock would run try_really_destroy_mutex on this owner)
    LK.PL_LOCK(gd, LK.L_UMUTEX)                                     # the caller holds L_UMUTEX
    gone = LK.try_really_destroy_mutex(ld, m3)
    LK.PL_UNLOCK(gd, LK.L_UMUTEX)
    @test gone && m3.destroyed
    ok, _ = _call(ld, _SEND2, _rs("t12w5"), _rs("t12_go"))
    @test ok && _ended(info)
end

@testset "THR-T12 r07: a thread that ends holding a mutex releases it (SYNC: 10.1.21; pl-thread.c freePrologThread); mutex_unlock_all releases the calling thread's mutexes (pl-mutex.c mutex_unlock_all)" begin
    gd, ld = _gd_ld()
    me = ld.thread_info.pl_tid
    for n in ("t12u1", "t12u2")
        ok, _ = _mc(ld, LK.mutex_create1, _rs(n))
        @test ok
    end
    m1 = _named(ld, "t12u1")
    m2 = _named(ld, "t12u2")
    @test m1 !== nothing && m2 !== nothing
    # a thread ends while it holds m1 (count 2): its exit releases it whatever the count (the C of 10.1.21; 10.1.20 left it locked)
    info = _spawn(gd, ld, _rs("t12_wait"), "t12w6")
    tld = LK._thread_ld(ld, info)
    @test tld !== nothing
    @test LK.PL_mutex_lock(tld, m1) && LK.PL_mutex_lock(tld, m1)
    tid = info.pl_tid
    @test m1.owner == tid && m1.count == 2
    ok, _ = _call(ld, _SEND2, _rs("t12w6"), _rs("t12_go"))
    @test ok && _ended(info)
    released = m1.owner == 0 && m1.count == 0 && !m1.mutex.locked
    @test released
    # the rest only after that: it locks m1 from another thread, which waits for ever on a mutex the ended thread still holds
    if released
        # a mutex another live thread holds
        info1 = _spawn(gd, ld, _rs("t12_wait"), "t12w8")
        tld1 = LK._thread_ld(ld, info1)
        tid = info1.pl_tid
        @test LK.PL_mutex_lock(tld1, m1) && LK.PL_mutex_lock(tld1, m1)
        @test !LK.PL_mutex_trylock(ld, m1) && m1.owner == tid
        ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12u1"))
        @test !ok && _exc(ld)[2] == "not owner"
        # mutex_unlock_all of main: its own mutexes, whatever the count; those of other threads stay
        ok, _ = _mc(ld, LK.mutex_lock, _rs("t12u2"))
        ok2, _ = _mc(ld, LK.mutex_lock, _rs("t12u2"))
        @test ok && ok2 && m2.count == 2 && m2.owner == me
        @test LK.mutex_unlock_all(ld)
        @test m2.owner == 0 && m2.count == 0 && !m2.mutex.locked
        @test m1.owner == tid && m1.count == 2 && m1.mutex.locked
        # mutex_unlock_all run with a thread's engine releases that thread's mutexes (mutex_unlock_all of a live thread)
        info2 = _spawn(gd, ld, _rs("t12_wait"), "t12w7")
        tld2 = LK._thread_ld(ld, info2)
        @test tld2 !== nothing
        @test LK.PL_mutex_lock(tld2, m2) && LK.PL_mutex_lock(tld2, m2)
        @test m2.owner == info2.pl_tid && m2.count == 2
        @test LK.mutex_unlock_all(tld2)
        @test m2.owner == 0 && m2.count == 0 && !m2.mutex.locked
        ok, _ = _mc(ld, LK.mutex_trylock, _rs("t12u2"))
        @test ok && m2.owner == me
        ok, _ = _mc(ld, LK.mutex_unlock, _rs("t12u2"))
        @test ok
        @test m1.owner == tid                                            # another thread's unlock_all leaves it alone
        ok, _ = _call(ld, _SEND2, _rs("t12w7"), _rs("t12_go"))
        @test ok && _ended(info2)
        ok, _ = _call(ld, _SEND2, _rs("t12w8"), _rs("t12_go"))
        @test ok && _ended(info1)
    end
end
