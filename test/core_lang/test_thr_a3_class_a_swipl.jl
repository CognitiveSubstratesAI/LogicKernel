# ORIGINAL: LK-ONLY — thread status and the property functions of thread_property/2 (THR-A3). Expected values are written from swipl-devel 18168e62's pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 where it can be queried: `thread_property(main, P)` gives `id(1)`, `alias(main)`, `status(running)`, `detached(false)`, `debug(true)`, `debug_mode(false)`, `engine(false)`, and no `thread(_)`; a joined thread's status is `true` (goal succeeded), `false` (goal failed), `exited(a)` (`thread_exit(a)`) or `exception(foo)` (`throw(foo)`); `thread_property(main, detached(foo))`, `debug(foo)` and `debug_mode(foo)` raise `type_error(bool, foo)`; `thread_property(main, id(2))`, `alias(other)`, `status(true)`, `detached(true)`, `debug_mode(true)` fail; a thread created with `class(system)` reports `class(system)`. The `suspended` status of an engine, the NOMEM status, `threadName` and the freed-record rows are not reachable from a goal: hand-written from the C.
# allow-new-artifact: THR-A3, the test of the thread status and property functions (pl-thread.c:2018-2036, 2695-2765, 3186-3360, 3634-3643)
# test/core_lang/test_thr_a3_class_a_swipl.jl — what THR-A3 added, checked on the code (pin 18168e62):
#   * `is_alive` (pl-thread.c:3634-3643): only CREATED and RUNNING;
#   * `threadName` (pl-thread.c:2018-2036): the alias, else the number; id 0 is the calling thread; a negative id is no Prolog thread;
#   * `unify_thread_status` and `unify_engine_status` (pl-thread.c:2695-2765): every status, the return value record, `lock`;
#   * the property functions `thread_{id,alias,status,detached,debug,debug_mode,engine,thread,class}_property` (pl-thread.c:3197-3360) and `symbol_alias`;
#   * `free_thread_info` clears `return_value` (pl-thread.c:2818).
# The kill rows are `@test`s INSIDE testsets (a top-level failing `@test` gives no verdict in CI mode).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-incl.jl, src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# a database with an engine whose `GD` is set, and an open foreign frame
function _gd_ld()
    gd = LK.PL_global_data{_P}()
    ld = LK.PL_local_data{_P}(gd)
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

_sym(name::Symbol) = LK.mk_sym(_P, name)
_c(name::Symbol, args::_P...) = LK.mk_expr(_P, _P[_sym(name), args...])
_a(name::Symbol) = _sym(name)
const _TRUE = _sym(Symbol("true"))            # `:true` is the Bool literal in Julia, never a name
const _FALSE = _sym(Symbol("false"))
_i(n::Int) = lk_gnd(_P, n)
_v() = LK.mk_var(_P, LK.fresh_var_keys!(1))

# a term reference holding the term `x`
function _ref(ld, x::_P)::Int
    t = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, t + 1, x)
    return t
end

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

# a property function on the record `info` and the argument `x`: `(true or false, the reference)`
function _prop(f, ld, info, x::_P)
    t = _ref(ld, x)
    return f(ld, info, t), t
end

# the status answer for the status `stat` of `info`, unified with a fresh variable: `(true or false, the answer)`
function _status(ld, info, stat::Int; lock::Bool=true)
    t = LK.PL_new_term_ref(ld)
    ok = LK.unify_thread_status(ld, t, info, stat, lock)
    return ok, lk_answer(ld, t)
end

@testset "THR-A3 r01: is_alive (pl-thread.c:3634-3643)" begin
    @test [LK.is_alive(s) for s in 0:9] ==
        [false, false, false, true, false, false, false, false, false, true]
    @test LK.is_alive(LK.PL_THREAD_RUNNING) && LK.is_alive(LK.PL_THREAD_CREATED)
    @test !LK.is_alive(LK.PL_THREAD_EXITED) && !LK.is_alive(LK.PL_THREAD_RESERVED)
end

@testset "THR-A3 r02: threadName (pl-thread.c:2018-2036)" begin
    gd, ld = _gd_ld()
    @test LK.threadName(ld, 1) == "main"                            # the alias of thread 1
    @test LK.threadName(ld, 0) == "main"                            # id 0: the calling thread
    @test LK.threadName(ld, -1) == "[Not a prolog thread]"
    i2 = LK.alloc_thread(gd)
    @test LK.threadName(ld, 2) == "2"                               # no alias: the number
    @test LK.aliasThread!(ld, 2, _a(:thread), _a(:w5))
    @test LK.threadName(ld, 2) == "w5"
    @test LK.threadName(i2.thread_data, 0) == "w5"                  # the calling thread is the engine's own
    @test LK.threadName(ld, 17) == "17"                             # a number no record has
    LK.free_thread_info(gd, i2)
    @test LK.threadName(ld, 2) == "2"                               # a freed record: its alias went
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "THR-A3 r03: unify_thread_status, the plain statuses (pl-thread.c:2695-2765)" begin
    gd, ld = _gd_ld()
    info = gd.thread.infos[1]
    for stat in (LK.PL_THREAD_RUNNING, LK.PL_THREAD_CREATED)
        ok, ans = _status(ld, info, stat)
        @test ok && lk_eq(ans, _a(:running))                        # thread_property(main, status(running))
    end
    ok, ans = _status(ld, info, LK.PL_THREAD_SUCCEEDED)
    @test ok && lk_eq(ans, _TRUE)                               # thread_join -> true
    ok, ans = _status(ld, info, LK.PL_THREAD_FAILED)
    @test ok && lk_eq(ans, _FALSE)                              # thread_join -> false
    for stat in (LK.PL_THREAD_UNUSED, LK.PL_THREAD_RESERVED, LK.PL_THREAD_JOINED)
        ok, _ = _status(ld, info, stat)
        @test !ok && LK.PL_exception(ld, 0) == 0                    # default arm: false
    end
    # a bound argument is checked, not overwritten
    t = _ref(ld, _a(:running))
    @test LK.unify_thread_status(ld, t, info, LK.PL_THREAD_RUNNING, true)
    t = _ref(ld, _TRUE)
    @test !LK.unify_thread_status(ld, t, info, LK.PL_THREAD_RUNNING, true)   # thread_property(main, status(true)) fails
    t = _ref(ld, _FALSE)
    @test LK.unify_thread_status(ld, t, info, LK.PL_THREAD_FAILED, false)
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "THR-A3 r04: unify_thread_status, the engine status and the lock (pl-thread.c:2705-2718)" begin
    gd, ld = _gd_ld()
    info = LK.alloc_thread(gd)
    info.status = LK.PL_THREAD_RUNNING
    info.is_engine = true
    info.has_tid = false                                            # an engine that runs on no thread
    for lock in (true, false)
        ok, ans = _status(ld, info, LK.PL_THREAD_RUNNING; lock)
        @test ok && lk_eq(ans, _a(:suspended))                      # unify_engine_status
        @test !LK.holdsLock(gd, LK.L_THREAD)
    end
    t = LK.PL_new_term_ref(ld)
    @test LK.unify_engine_status(ld, t, info) && lk_eq(lk_answer(ld, t), _a(:suspended))
    info.has_tid = true                                             # an engine on a thread: running
    ok, ans = _status(ld, info, LK.PL_THREAD_RUNNING)
    @test ok && lk_eq(ans, _a(:running))
    info.is_engine = false                                          # no engine: running
    info.has_tid = false
    ok, ans = _status(ld, info, LK.PL_THREAD_CREATED)
    @test ok && lk_eq(ans, _a(:running))
    @test !LK.holdsLock(gd, LK.L_THREAD)
    # `lock` false does not take L_THREAD: the lock this task holds is still held after the call (lock true is the rows above)
    info.is_engine = true
    LK.PL_LOCK(gd, LK.L_THREAD)
    ok, ans = _status(ld, info, LK.PL_THREAD_RUNNING; lock=false)
    @test ok && lk_eq(ans, _a(:suspended)) && LK.holdsLock(gd, LK.L_THREAD)
    LK.PL_UNLOCK(gd, LK.L_THREAD)
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "THR-A3 r05: unify_thread_status, exited, exception, nomem (pl-thread.c:2719-2760)" begin
    gd, ld = _gd_ld()
    info = LK.alloc_thread(gd)
    # exited(Term): the recorded term
    info.return_value = LK.PL_record(ld, _ref(ld, _a(:a)))
    ok, ans = _status(ld, info, LK.PL_THREAD_EXITED)
    @test ok && lk_eq(ans, _c(:exited, _a(:a)))                     # thread_exit(a), joined: exited(a)
    info.return_value = LK.PL_record(ld, _ref(ld, _c(:f, _i(1), _a(:b))))
    ok, ans = _status(ld, info, LK.PL_THREAD_EXITED; lock=false)
    @test ok && lk_eq(ans, _c(:exited, _c(:f, _i(1), _a(:b))))
    # no record: exited(_)
    info.return_value = nothing
    ok, ans = _status(ld, info, LK.PL_THREAD_EXITED)
    @test ok && LK.kind(ans) === LK.EXPR && LK.kind(LK.child(ans, 2)) === LK.VAR
    @test LK.sym_text(LK.child(ans, 1)) == "exited"
    # exception(Ball)
    info.return_value = LK.PL_record(ld, _ref(ld, _a(:foo)))
    ok, ans = _status(ld, info, LK.PL_THREAD_EXCEPTION)
    @test ok && lk_eq(ans, _c(:exception, _a(:foo)))                # throw(foo), joined: exception(foo)
    info.return_value = nothing
    ok, ans = _status(ld, info, LK.PL_THREAD_EXCEPTION)
    @test ok && LK.sym_text(LK.child(ans, 1)) == "exception" &&
        LK.kind(LK.child(ans, 2)) === LK.VAR
    # an argument that does not agree
    info.return_value = LK.PL_record(ld, _ref(ld, _a(:foo)))
    t = _ref(ld, _c(:exception, _a(:bar)))
    @test !LK.unify_thread_status(ld, t, info, LK.PL_THREAD_EXCEPTION, true)
    # NOMEM: exception(error(resource_error(memory), _))
    ok, ans = _status(ld, info, LK.PL_THREAD_NOMEM)
    @test ok && LK.sym_text(LK.child(ans, 1)) == "exception"
    err = LK.child(ans, 2)
    @test LK.sym_text(LK.child(err, 1)) == "error" && LK.nchildren(err) == 3
    @test lk_eq(LK.child(err, 2), _c(:resource_error, _a(:memory)))
    @test LK.kind(LK.child(err, 3)) === LK.VAR
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "THR-A3 r06: id, alias, detached, debug, engine and class properties (pl-thread.c:3197-3360)" begin
    gd, ld = _gd_ld()
    main = gd.thread.infos[1]
    i2 = LK.alloc_thread(gd)
    # id
    ok, t = _prop(LK.thread_id_property, ld, main, _v())
    @test ok && lk_eq(lk_answer(ld, t), _i(1))                      # id(1)
    ok, _ = _prop(LK.thread_id_property, ld, main, _i(2))
    @test !ok && LK.PL_exception(ld, 0) == 0                        # thread_property(main, id(2)) fails
    ok, t = _prop(LK.thread_id_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _i(2))
    # alias: thread 1 has `main`, a thread without alias fails
    ok, t = _prop(LK.thread_alias_property, ld, main, _v())
    @test ok && lk_eq(lk_answer(ld, t), _a(:main))                  # alias(main)
    ok, _ = _prop(LK.thread_alias_property, ld, main, _a(:other))
    @test !ok                                                       # thread_property(main, alias(other)) fails
    ok, _ = _prop(LK.thread_alias_property, ld, i2, _v())
    @test !ok
    @test LK.symbol_alias(i2) === nothing &&
        LK.sym_key(LK.symbol_alias(main)) == LK.sym_key(_a(:main))
    @test LK.aliasThread!(ld, 2, _a(:thread), _a(:w5))
    ok, t = _prop(LK.thread_alias_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _a(:w5))
    # detached and debug: a Boolean, bool errors as PL_unify_bool_ex
    for (f, fld) in (
        (LK.thread_detached_property, :detached),
        (LK.thread_debug_property, :debug),
        (LK.thread_engine_property, :is_engine)
    )
        for val in (false, true)
            setfield!(i2, fld, val)
            ok, t = _prop(f, ld, i2, _v())
            @test ok && lk_eq(lk_answer(ld, t), (val ? _TRUE : _FALSE))
            ok, _ = _prop(f, ld, i2, (val ? _TRUE : _FALSE))
            @test ok
            ok, _ = _prop(f, ld, i2, (val ? _FALSE : _TRUE))
            @test !ok && LK.PL_exception(ld, 0) == 0
        end
        ok, _ = _prop(f, ld, i2, _a(:foo))
        @test !ok && _formal(ld) == ["type_error", "bool", "foo"]                 # type_error(bool, foo)
    end
    @test main.debug && !main.detached && !main.is_engine           # debug(true), detached(false), engine(false)
    # class: only a thread that has one
    ok, _ = _prop(LK.thread_class_property, ld, i2, _v())
    @test !ok && LK.PL_exception(ld, 0) == 0
    i2.class = :system
    ok, t = _prop(LK.thread_class_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _a(:system))                # class(system)
    ok, _ = _prop(LK.thread_class_property, ld, i2, _a(:user))
    @test !ok
    # thread(_): only an engine's, and this port has no engine handle: no answer, as for a thread that is no engine
    ok, _ = _prop(LK.thread_thread_property, ld, main, _v())
    @test !ok && LK.PL_exception(ld, 0) == 0                        # thread_property(main, thread(_)) fails
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "THR-A3 r07: status and debug_mode properties (pl-thread.c:3223-3275)" begin
    gd, ld = _gd_ld()
    main = gd.thread.infos[1]
    i2 = LK.alloc_thread(gd)
    ok, t = _prop(LK.thread_status_property, ld, main, _v())
    @test ok && lk_eq(lk_answer(ld, t), _a(:running))               # status(running)
    ok, _ = _prop(LK.thread_status_property, ld, main, _TRUE)
    @test !ok                                                       # status(true) fails
    # a joined thread: the status of the record
    i2.status = LK.PL_THREAD_EXCEPTION
    i2.return_value = LK.PL_record(ld, _ref(ld, _a(:foo)))
    ok, t = _prop(LK.thread_status_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _c(:exception, _a(:foo)))
    i2.status = LK.PL_THREAD_UNUSED
    ok, _ = _prop(LK.thread_status_property, ld, i2, _v())
    @test !ok
    @test !LK.holdsLock(gd, LK.L_THREAD)
    # debug_mode: the `debugstatus.debugging` of the thread's local data; thread 1 has none in its record, its own engine is used
    ok, t = _prop(LK.thread_debug_mode_property, ld, main, _v())
    @test ok && lk_eq(lk_answer(ld, t), _FALSE)                 # debug_mode(false)
    ok, _ = _prop(LK.thread_debug_mode_property, ld, main, _TRUE)
    @test !ok && LK.PL_exception(ld, 0) == 0                        # debug_mode(true) fails
    ok, _ = _prop(LK.thread_debug_mode_property, ld, main, _a(:foo))
    @test !ok && _formal(ld) == ["type_error", "bool", "foo"]
    ld.debugstatus_debugging = true
    ok, t = _prop(LK.thread_debug_mode_property, ld, main, _v())
    @test ok && lk_eq(lk_answer(ld, t), _TRUE)
    i2.thread_data.debugstatus_debugging = false                    # another thread: its own local data
    i2.status = LK.PL_THREAD_RUNNING
    ok, t = _prop(LK.thread_debug_mode_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _FALSE)
    i2.thread_data.debugstatus_debugging = true
    ok, t = _prop(LK.thread_debug_mode_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _TRUE)
    # a record with no local data and not the caller's: no answer
    ld2 = LK.PL_local_data{_P}(gd)
    ld2.GD = gd
    LK.PL_open_foreign_frame(ld2)
    ld2.thread_info = i2
    ok, _ = _prop(LK.thread_debug_mode_property, ld2, main, _v())
    @test !ok && LK.PL_exception(ld2, 0) == 0
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "THR-A3 r08: free_thread_info clears return_value (pl-thread.c:2818)" begin
    gd, ld = _gd_ld()
    i2 = LK.alloc_thread(gd)
    i2.status = LK.PL_THREAD_EXITED
    i2.return_value = LK.PL_record(ld, _ref(ld, _a(:a)))
    @test i2.return_value !== nothing
    LK.free_thread_info(gd, i2)
    @test i2.return_value === nothing && i2.status == LK.PL_THREAD_UNUSED
    # a new record has none
    @test LK.alloc_thread(gd).return_value === nothing
    @test gd.thread.infos[1].return_value === nothing
    @test !LK.holdsLock(gd, LK.L_THREAD)
end
