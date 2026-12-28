# ORIGINAL: LK-ONLY — thread status and the property functions of thread_property/2 (THR-A3). Expected values are written from swipl-devel 18168e62's pl-thread.c (each testset names its lines), with these answers taken from swipl 10.1.20 where it can be queried: `thread_property(main, P)` gives `id(1)`, `alias(main)`, `status(running)`, `detached(false)`, `debug(true)`, `debug_mode(false)`, `engine(false)`, and no `thread(_)`; a joined thread's status is `true` (goal succeeded), `false` (goal failed), `exited(a)` (`thread_exit(a)`) or `exception(foo)` (`throw(foo)`); `thread_property(main, detached(foo))`, `debug(foo)` and `debug_mode(foo)` raise `type_error(bool, foo)`; `thread_property(main, id(2))`, `alias(other)`, `status(true)`, `detached(true)`, `debug_mode(true)` fail; a thread created with `class(system)` reports `class(system)`. The `suspended` status of an engine, the NOMEM status, `threadName` and the freed-record rows are not reachable from a goal: hand-written from the C.
# allow-new-artifact: THR-A3, the test of the thread status and property functions (pl-thread.c:2018-2036, 2695-2765, 3186-3360, 3634-3643)
# test/core_lang/test_thr_a3_class_a_swipl.jl — what THR-A3 added, checked on the code (pin 18168e62):
#   * `is_alive` (pl-thread.c:3634-3643): only CREATED and RUNNING;
#   * `threadName` (pl-thread.c:2018-2036): the alias, else the number; id 0 is the calling thread; a negative id is no Prolog thread;
#   * `unify_thread_status` and `unify_engine_status` (pl-thread.c:2695-2765): every status, the return value record, `lock`;
#   * the property functions `thread_{id,alias,status,detached,debug,debug_mode,engine,thread,class}_property` (pl-thread.c:3197-3360) and `symbol_alias`;
#   * `free_thread_info` clears `return_value` (pl-thread.c:2818).
# THR-A4 (r09-r15), swipl 10.1.20 answers: `thread_property(main, P)` gives id(1), alias(main), status(running), detached(false), debug(true), debug_mode(false), engine(false), system_thread_id(N), size(N), class(console) in that order (this port gives size(N) as the kernel counts it, no class(console): the main thread has no class: rows r12/r14 pin them); `thread_property(T, id(X))` gives one answer per thread (`main`, then a running `w7`), `thread_property(T, alias(w7))` the thread `w7`, `thread_property(main, alias(x))`, `(main, thread(_))` fail; the errors are `domain_error(thread_property, foo(_))`, `domain_error(thread_property, foo)`, `type_error(thread_property, 1)`, `domain_error(thread_property, id(_,_))`, `existence_error(thread, nosuch)`, `type_error(thread, 1.5)` and `type_error(thread, f(x))`, and after a join `existence_error(thread, w6)`; `is_thread` is true for `main`, 1 and a running thread's alias, false for 2 (none), foo, `_`, 1.5, f(x), "main", 0, -1 and a joined thread's alias. The retry state, `advance_state`, the table order and the OS thread id's value are not answered by a goal: hand-written from the C.
#   * THR-A4: `system_thread_id` and `thread_tid_property` (pl-thread.c:2040-2064, 3305-3320), `tprop_list` (3356-3369), `get_prop_def` (8407-8430), `advance_state` (3380-3402), `thread_property/2` (3405-3512) and `is_thread/1` (3514-3519).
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
_f(x::Float64) = lk_gnd(_P, x)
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

# a predicate of src/pl-thread.jl on arguments given as terms or term references: `(true or false, first reference)`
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
        push!(out, _P[lk_answer(ld, t0 + i - 1) for i in 1:n])
        (rc & LK.FRG_REDO_MASK) == LK.REDO_INT || break                  # FTRUE: the last answer
        LK.PL_rewind_foreign_frame(ld, fid)
        ctx = LK.foreign_context{_P}(LK.FRG_REDO, UInt(rc >> LK.FRG_REDO_BITS), nothing)
    end
    LK.PL_close_foreign_frame(ld, fid)
    return out
end

const _TP = LK.pl_thread_property2_va
const _IST = LK.pl_is_thread1_va

# the thread of an answer and the name of its property, as texts
# (a thread with no alias is its handle, `<thread>(4,0x...)`: pl-thread.c unify_thread_id)
function _th(gd, r)::String
    lk_eq(r[1], _a(:main)) && return "main"
    lk_eq(r[1], _a(:w7)) && return "w7"
    LK.kind(r[1]) === LK.SYM || return "?"
    h = LK.symbol_thread_handle(gd, r[1])
    return h === nothing ? "?" : string(h.engine_id)
end
_pn(r) = LK.sym_text(LK.child(r[2], 1))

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
    @test lk_lock_free(gd, LK.L_THREAD)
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
    @test lk_lock_free(gd, LK.L_THREAD)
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
        @test lk_lock_free(gd, LK.L_THREAD)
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
    @test lk_lock_free(gd, LK.L_THREAD)
    # `lock` false does not take L_THREAD: the lock this task holds is still held after the call (lock true is the rows above)
    info.is_engine = true
    LK.PL_LOCK(gd, LK.L_THREAD)
    ok, ans = _status(ld, info, LK.PL_THREAD_RUNNING; lock=false)
    @test ok && lk_eq(ans, _a(:suspended)) && LK.holdsLock(gd, LK.L_THREAD)
    LK.PL_UNLOCK(gd, LK.L_THREAD)
    @test lk_lock_free(gd, LK.L_THREAD)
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
    @test lk_lock_free(gd, LK.L_THREAD)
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
    gd = LK._query_gd(ld)
    @test LK.info_alias(gd, i2) === nothing && LK.symbol_alias(gd, i2.symbol) === nothing &&
        LK.sym_key(LK.info_alias(gd, main)) ==
        LK.sym_key(LK.symbol_alias(gd, main.symbol)) == LK.sym_key(_a(:main))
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
    i2.class = LK.mk_sym(_P, :system)
    ok, t = _prop(LK.thread_class_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _a(:system))                # class(system)
    ok, _ = _prop(LK.thread_class_property, ld, i2, _a(:user))
    @test !ok
    # thread(_): only an engine's, and this port has no engine handle: no answer, as for a thread that is no engine
    ok, _ = _prop(LK.thread_thread_property, ld, main, _v())
    @test !ok && LK.PL_exception(ld, 0) == 0                        # thread_property(main, thread(_)) fails
    @test lk_lock_free(gd, LK.L_THREAD)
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
    @test lk_lock_free(gd, LK.L_THREAD)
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
    @test lk_lock_free(gd, LK.L_THREAD)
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
    @test lk_lock_free(gd, LK.L_THREAD)
end

# a database with the threads: 1 (main), 2 (alias w7, running), 3 (reserved: no thread yet), 4 (exited with `a`, no alias)
function _threads_db()
    gd, ld = _gd_ld()
    main = gd.thread.infos[1]
    i2 = LK.alloc_thread(gd)
    i2.status = LK.PL_THREAD_RUNNING
    @assert LK.aliasThread!(ld, 2, _a(:thread), _a(:w7))
    i3 = LK.alloc_thread(gd)
    i4 = LK.alloc_thread(gd)
    i4.status = LK.PL_THREAD_EXITED
    i4.return_value = LK.PL_record(ld, _ref(ld, _a(:a)))
    return gd, ld, main, i2, i3, i4
end

@testset "THR-A4 r09: system_thread_id and thread_tid_property (pl-thread.c:2040-2064, 3305-3320)" begin
    os_tid = Int(ccall((:gettid, "libc.so.6"), Cint, ()))
    gd, ld = _gd_ld()
    main = gd.thread.infos[1]
    @test main.has_tid && main.tid == os_tid && main.tid > 0        # set_system_thread_id: gettid of the thread that made it
    @test LK.system_thread_id(main) == os_tid
    @test LK.system_thread_id(ld) == os_tid                         # system_thread_id(NULL): LD->thread.info
    ok, t = _prop(LK.thread_tid_property, ld, main, _v())
    @test ok && lk_eq(lk_answer(ld, t), _i(os_tid))                 # system_thread_id(N)
    ok, _ = _prop(LK.thread_tid_property, ld, main, _i(os_tid))
    @test ok
    ok, _ = _prop(LK.thread_tid_property, ld, main, _i(os_tid + 1))
    @test !ok && LK.PL_exception(ld, 0) == 0
    # a record that has no OS thread yet: `has_tid` false, no answer; then it gets one
    i2 = LK.alloc_thread(gd)
    @test !i2.has_tid && i2.tid == 0 && LK.system_thread_id(i2) == 0
    ok, _ = _prop(LK.thread_tid_property, ld, i2, _v())
    @test !ok && LK.PL_exception(ld, 0) == 0
    LK.set_system_thread_id(i2)
    @test i2.has_tid && i2.tid == os_tid
    ok, t = _prop(LK.thread_tid_property, ld, i2, _v())
    @test ok && lk_eq(lk_answer(ld, t), _i(os_tid))
    # -1 is upstream's "no id": no answer
    i2.tid = -1
    ok, _ = _prop(LK.thread_tid_property, ld, i2, _v())
    @test !ok
    # an engine's record and the detach: has_tid false hides the id again
    i2.tid = os_tid
    i2.has_tid = false
    ok, _ = _prop(LK.thread_tid_property, ld, i2, _v())
    @test !ok
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-A4 r10: tprop_list and get_prop_def (pl-thread.c:3356-3369, 8407-8430)" begin
    gd, ld = _gd_ld()
    @test LK.tprop_list == (
        :id, :alias, :status, :detached, :debug, :debug_mode, :engine, :thread,
        :system_thread_id, :size, :class
    )
    g(t) = LK.get_prop_def(ld, _ref(ld, t), :thread_property, LK.tprop_list)
    for (i, nm) in enumerate(LK.tprop_list)
        @test g(_c(nm, _v())) == (1, i)
        @test g(_c(nm, _a(:x))) == (1, i)   # the argument is not read
    end
    @test g(_v()) == (0, 0)
    @test LK.PL_exception(ld, 0) == 0
    for (t, want) in (
        (_c(:foo, _v()), ["domain_error", "thread_property", "<other>"]),
        (_a(:foo), ["domain_error", "thread_property", "foo"]),
        (_c(:id, _v(), _v()), ["domain_error", "thread_property", "<other>"]),
        (_a(:id), ["domain_error", "thread_property", "id"]),         # an atom is no id(_)
        (_i(1), ["type_error", "thread_property", "<other>"])
    )
        @test g(t) == (-1, 0)
        @test _formal(ld) == want
    end
end

@testset "THR-A4 r11: advance_state and the state code (pl-thread.c:3380-3402)" begin
    for tid in (1, 2, 17), et in (0, 1), ep in (0, 1), p in 1:11
        @test LK._tpdec(LK._tpenc(tid, et, ep, p)) == (tid, et, ep, p)
    end
    @test length(
        unique(LK._tpenc(t, e, q, p) for t in 1:3, e in 0:1, q in 0:1, p in 1:11)
    ) ==
        3 * 2 * 2 * 11
    gd, ld = _gd_ld()
    ts = gd.thread
    # one thread
    @test LK.advance_state(ts, 1, 0, 0, 3) == (false, 1, 3)           # neither threads nor properties enumerated
    @test LK.advance_state(ts, 1, 0, 1, 3) == (true, 1, 4)            # the next property
    @test LK.advance_state(ts, 1, 0, 1, 10) == (true, 1, 11)
    @test LK.advance_state(ts, 1, 0, 1, 11) == (false, 1, 1)          # the properties wrap to the first
    @test LK.advance_state(ts, 1, 1, 0, 3) == (false, 2, 3)           # no thread after 1
    @test LK.advance_state(ts, 1, 1, 1, 11) == (false, 2, 1)
    @test LK.advance_state(ts, 1, 1, 1, 4) == (true, 1, 5)            # properties first
    # more threads: a reserved one is skipped, any other status is a thread
    i2 = LK.alloc_thread(gd)                                          # RESERVED
    @test LK.advance_state(ts, 1, 1, 0, 3) == (false, 3, 3)
    for st in (
        LK.PL_THREAD_RUNNING, LK.PL_THREAD_CREATED, LK.PL_THREAD_EXITED,
        LK.PL_THREAD_JOINED, LK.PL_THREAD_SUCCEEDED, LK.PL_THREAD_FAILED,
        LK.PL_THREAD_EXCEPTION, LK.PL_THREAD_NOMEM
    )
        i2.status = st
        @test LK.advance_state(ts, 1, 1, 0, 3) == (true, 2, 3)
        @test LK.advance_state(ts, 1, 1, 1, 11) == (true, 2, 1)
    end
    i2.status = LK.PL_THREAD_UNUSED
    @test LK.advance_state(ts, 1, 1, 0, 3) == (false, 3, 3)
    # a freed slot between two threads is skipped
    i2.status = LK.PL_THREAD_RUNNING
    i3 = LK.alloc_thread(gd)
    i3.status = LK.PL_THREAD_RUNNING
    @test LK.advance_state(ts, 2, 1, 0, 3) == (true, 3, 3)
    LK.free_thread_info(gd, i2)
    @test LK.advance_state(ts, 1, 1, 0, 3) == (true, 3, 3)
    @test LK.advance_state(ts, 3, 1, 0, 3) == (false, 4, 3)
end

@testset "THR-A4 r12: thread_property/2 of one thread (pl-thread.c:3405-3512)" begin
    os_tid = Int(ccall((:gettid, "libc.so.6"), Cint, ()))
    gd, ld, main, i2, i3, i4 = _threads_db()
    # all properties of main, in upstream's order (swipl also gives class(console): the main thread has no class here, see the header)
    res = _all(ld, _TP, _a(:main), _v())
    @test [_pn(r) for r in res] ==
        ["id", "alias", "status", "detached", "debug", "debug_mode", "engine",
        "system_thread_id", "size"]
    @test all(r -> lk_eq(r[1], _a(:main)), res)
    @test lk_eq(res[1][2], _c(:id, _i(1))) && lk_eq(res[2][2], _c(:alias, _a(:main)))
    @test lk_eq(res[3][2], _c(:status, _a(:running)))
    @test lk_eq(res[4][2], _c(:detached, _FALSE))
    @test lk_eq(res[5][2], _c(:debug, _TRUE)) && lk_eq(res[6][2], _c(:debug_mode, _FALSE))
    @test lk_eq(res[7][2], _c(:engine, _FALSE))
    @test lk_eq(res[8][2], _c(:system_thread_id, _i(os_tid)))
    # the thread by its number: the thread argument stays as given
    res = _all(ld, _TP, _i(1), _c(:id, _v()))
    @test length(res) == 1 && lk_eq(res[1][1], _i(1)) && lk_eq(res[1][2], _c(:id, _i(1)))
    res = _all(ld, _TP, _a(:w7), _c(:id, _v()))
    @test length(res) == 1 && lk_eq(res[1][2], _c(:id, _i(2)))
    # a named property: one answer, a bound value is checked
    res = _all(ld, _TP, _a(:main), _c(:alias, _v()))
    @test length(res) == 1 && lk_eq(res[1][2], _c(:alias, _a(:main)))
    @test length(_all(ld, _TP, _a(:main), _c(:alias, _a(:main)))) == 1
    @test isempty(_all(ld, _TP, _a(:main), _c(:alias, _a(:x))))       # swipl: fails
    @test length(_all(ld, _TP, _a(:main), _c(:id, _i(1)))) == 1
    @test isempty(_all(ld, _TP, _a(:main), _c(:id, _i(2))))
    @test isempty(_all(ld, _TP, _a(:main), _c(:thread, _v())))        # swipl: fails
    res = _all(ld, _TP, _a(:main), _c(:engine, _v()))
    @test length(res) == 1 && lk_eq(res[1][2], _c(:engine, _FALSE))
    @test isempty(_all(ld, _TP, _a(:main), _c(:class, _v())))         # swipl: class(console); the main thread has no class here
    res = _all(ld, _TP, _a(:main), _c(:size, _v()))                   # swipl: size(N); the kernel's own count of the running thread
    @test length(res) == 1 && _pn(res[1]) == "size" &&
        LK.kind(LK.child(res[1][2], 2)) === LK.GND
    @test isempty(_all(ld, _TP, _i(4), _c(:size, _v())))
    @test LK.PL_exception(ld, 0) == 0
    # the exited thread 4, by number: its status carries the exit value, it has no alias
    res = _all(ld, _TP, _i(4), _c(:status, _v()))
    @test length(res) == 1 && lk_eq(res[1][2], _c(:status, _c(:exited, _a(:a))))
    @test isempty(_all(ld, _TP, _i(4), _c(:alias, _v())))
    # thread 3 is reserved: it is no thread
    ok, _ = _call(ld, _TP, _i(3), _c(:id, _v()))
    @test !ok && _formal(ld) == ["existence_error", "thread", "<other>"]
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-A4 r12b: sizeof_thread (pl-thread.c:3156-3183): the kernel's own count of a running thread" begin
    gd, ld, main, i2, i3, i4 = _threads_db()
    # the record, the local data, the three stacks and their spares (the main thread's data is `ld`, the caller's own); the spares are
    # set apart so that each term of the sum is told from the others
    want(l) =
        sizeof(LK.PL_thread_info{_P}) + sizeof(LK.PL_local_data{_P}) +
        # sizeStackP = max - base (pl-incl.h:2605): the global stack's room holds the blobs', the spares are added apart
        8 * (LK._globalMax(l) + l.gblob) + 8 * l.lMax + 8 * LK._trailMax(l) +
        8 * l.global_spare + 8 * l.local_spare + 8 * l.trail_spare +
        (
            if LK._thread_queue(l) === nothing
                0
            else
                LK.sizeof_message_queue(LK._thread_queue(l))
            end
        ) + LK.sizeof_local_definitions(l) +
        (l.tabling.node_pool === nothing ? 0 : l.tabling.node_pool.size)
    @test LK.sizeof_local_definitions(ld) == 0                          # no thread-local predicate localised
    eld = i2.thread_data
    eld.global_spare, eld.local_spare, eld.trail_spare = 5, 7, 11
    eld.tabling.node_pool = LK.new_alloc_pool("private_table_space", 1000)     # ld->tabling.node_pool->size
    eld.tabling.node_pool.size = 23
    ld.global_spare, ld.local_spare, ld.trail_spare = 13, 17, 19
    @test LK.sizeof_thread(ld, main) == want(ld)
    @test LK.sizeof_thread(ld, i2) == want(eld)
    t = LK.PL_new_term_ref(ld)                                        # thread_size_property: the integer, as sizeof_thread counts it
    @test LK.thread_size_property(ld, i2, t) && lk_eq(lk_answer(ld, t), _i(want(eld)))
    @test !LK.thread_size_property(ld, i4, LK.PL_new_term_ref(ld))
    @test LK.sizeof_thread(eld, main) == sizeof(LK.PL_thread_info{_P}) # not the main thread's own data: only the record counts
    @test LK.sizeof_thread(ld, i4) == 0 && LK.sizeof_thread(ld, i3) == 0 # exited and reserved: no size
    ld.global_spare, ld.local_spare, ld.trail_spare = 0, 0, 0
    eld.global_spare, eld.local_spare, eld.trail_spare = 0, 0, 0
    @test LK.sizeof_thread(ld, main) == want(ld)
end

@testset "THR-A4 r13: thread_property/2 of every thread (pl-thread.c:3405-3512)" begin
    gd, ld, main, i2, i3, i4 = _threads_db()
    # a named property: one answer per thread that has it, the threads in order; thread 3 (reserved) is never listed
    res = _all(ld, _TP, _v(), _c(:id, _v()))
    @test [_th(gd, r) for r in res] == ["main", "w7", "4"]
    @test lk_eq(res[1][2], _c(:id, _i(1))) && lk_eq(res[2][2], _c(:id, _i(2))) &&
        lk_eq(res[3][2], _c(:id, _i(4)))
    res = _all(ld, _TP, _v(), _c(:alias, _v()))                       # swipl: main, w7
    @test [_th(gd, r) for r in res] == ["main", "w7"]
    @test lk_eq(res[1][2], _c(:alias, _a(:main))) && lk_eq(res[2][2], _c(:alias, _a(:w7)))
    res = _all(ld, _TP, _v(), _c(:status, _v()))
    @test [_th(gd, r) for r in res] == ["main", "w7", "4"]
    @test lk_eq(res[1][2], _c(:status, _a(:running)))
    @test lk_eq(res[2][2], _c(:status, _a(:running)))
    @test lk_eq(res[3][2], _c(:status, _c(:exited, _a(:a))))
    res = _all(ld, _TP, _v(), _c(:alias, _a(:w7)))                    # swipl: the thread w7
    @test [_th(gd, r) for r in res] == ["w7"]
    @test isempty(_all(ld, _TP, _v(), _c(:alias, _a(:nosuch))))
    @test isempty(_all(ld, _TP, _v(), _c(:class, _v())))
    i4.class = LK.mk_sym(_P, :system)                                                # a thread with a class
    res = _all(ld, _TP, _v(), _c(:class, _v()))
    @test [_th(gd, r) for r in res] == ["4"] && lk_eq(res[1][2], _c(:class, _a(:system)))
    # both unbound: the properties of a thread, then the next thread
    res = _all(ld, _TP, _v(), _v())
    @test ["$(_th(gd, r)):$(_pn(r))" for r in res] == [
        "main:id", "main:alias", "main:status", "main:detached", "main:debug",
        "main:debug_mode", "main:engine", "main:system_thread_id", "main:size",
        "w7:id", "w7:alias", "w7:status", "w7:detached", "w7:debug", "w7:debug_mode",
        "w7:engine", "w7:size",
        "4:id", "4:status", "4:detached", "4:debug", "4:debug_mode", "4:engine",
        "4:class"
    ]
    # a thread that ended and was freed is no longer listed
    LK.free_thread_info(gd, i4)
    res = _all(ld, _TP, _v(), _c(:id, _v()))
    @test [_th(gd, r) for r in res] == ["main", "w7"]
    # a named thread with no property given: every property it has (w7: 8 answers, size(N) but no system_thread_id), the thread stays as given
    res = _all(ld, _TP, _a(:w7), _v())
    @test length(res) == 8 && all(r -> lk_eq(r[1], _a(:w7)), res)
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-A4 r14: thread_property/2 errors, the retry state and a cut (pl-thread.c:3405-3512)" begin
    gd, ld, main, i2, i3, i4 = _threads_db()
    for (th, prop, want) in (
        (_a(:nosuch), _c(:id, _v()), ["existence_error", "thread", "nosuch"]),
        (_f(1.5), _c(:id, _v()), ["type_error", "thread", "<other>"]),
        (_c(:f, _a(:x)), _c(:id, _v()), ["type_error", "thread", "<other>"]),
        (_a(:main), _c(:foo, _v()), ["domain_error", "thread_property", "<other>"]),
        (_a(:main), _a(:foo), ["domain_error", "thread_property", "foo"]),
        (_a(:main), _i(1), ["type_error", "thread_property", "<other>"]),
        (_a(:main), _c(:id, _v(), _v()), ["domain_error", "thread_property", "<other>"]),
        (_v(), _c(:foo, _v()), ["domain_error", "thread_property", "<other>"]),
        (_v(), _a(:foo), ["domain_error", "thread_property", "foo"])
    )
        ok, _ = _call(ld, _TP, th, prop)
        @test !ok && _formal(ld) == want
    end
    # a thread that was joined (freed): its alias is gone
    i5 = LK.alloc_thread(gd)
    i5.status = LK.PL_THREAD_RUNNING
    @test LK.aliasThread!(ld, 5, _a(:thread), _a(:w6))
    ok, _ = _call(ld, _TP, _a(:w6), _c(:id, _v()))
    @test ok
    LK.free_thread_info(gd, i5)
    ok, _ = _call(ld, _TP, _a(:w6), _c(:id, _v()))
    @test !ok && _formal(ld) == ["existence_error", "thread", "w6"]
    # the retry state: one answer left is no retry, more are the state (thread, enum_threads, enum_properties, next property)
    t0 = LK.PL_new_term_refs(ld, 2)
    _put!(ld, t0, _a(:main))
    _put!(ld, t0 + 1, _c(:id, _v()))
    @test _TP(ld, t0, 2, _CTX) == LK.FTRUE                            # one thread, one property: the last answer
    t0 = LK.PL_new_term_refs(ld, 2)
    _put!(ld, t0, _a(:main))
    _put!(ld, t0 + 1, _v())
    rc = _TP(ld, t0, 2, _CTX)
    @test (rc & LK.FRG_REDO_MASK) == LK.REDO_INT
    @test UInt(rc >> LK.FRG_REDO_BITS) == UInt(LK._tpenc(1, 0, 1, 2))
    t0 = LK.PL_new_term_refs(ld, 2)
    _put!(ld, t0, _v())
    _put!(ld, t0 + 1, _c(:id, _v()))
    rc = _TP(ld, t0, 2, _CTX)
    @test UInt(rc >> LK.FRG_REDO_BITS) == UInt(LK._tpenc(2, 1, 0, 1))  # the next thread is 2
    # a cut (FRG_CUTTED): true, and the lock is not held
    cut = LK.foreign_context{_P}(LK.FRG_CUTTED, UInt(0), nothing)
    @test _TP(ld, t0, 2, cut) == LK.FTRUE
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-A4 r15: is_thread/1 (pl-thread.c:3514-3519)" begin
    gd, ld, main, i2, i3, i4 = _threads_db()
    for t in (_a(:main), _i(1), _a(:w7), _i(2), _i(4))                # swipl: main, 1 and a running thread's alias
        ok, _ = _call(ld, _IST, t)
        @test ok && LK.PL_exception(ld, 0) == 0
    end
    for t in (
        _i(3), _a(:foo), _v(), _f(1.5), _c(:f, _a(:x)), lk_gnd(_P, "main"), _i(0), _i(-1),
        _i(99)
    )                                                                 # swipl: false and no error, the reserved thread 3 included
        ok, _ = _call(ld, _IST, t)
        @test !ok && LK.PL_exception(ld, 0) == 0
    end
    LK.free_thread_info(gd, i2)                                       # a joined thread's alias: false
    for t in (_a(:w7), _i(2))
        ok, _ = _call(ld, _IST, t)
        @test !ok && LK.PL_exception(ld, 0) == 0
    end
    @test lk_lock_free(gd, LK.L_THREAD)
end

# THR-A5 (r16-r19): the answers below are swipl 10.1.20's, queried by `swipl -g ... -t
#   halt`: thread_setconcurrency(X,0) gives X=0 (the level of the process); after (_,3),
#   (Y,3) gives Y=3; (5,3) SUCCEEDS (5 is not the level: nothing is set); (W,W) gives W=3;
#   (_,a) and (_,_) return true with `type_error(integer,a)` and `instantiation_error`
#   PENDING ("did not clear exception"); (_,-1) raises `system_error`, message 'Invalid
#   argument'. set_thread(main, debug(false)) yes and thread_property(main, debug(false));
#   debug(1), debug(on), debug_mode(0) yes; errors: `debug(foo)` and `debug_mode(foo)`
#   type_error(bool,foo); `debug(_)`, `debug_mode(_)`, `alias(_)`, `class(_)`,
#   `set_thread(main,_)`, `set_thread(_,class(a))` instantiation_error;
#   `set_thread(nosuch,debug(true))` existence_error(thread,nosuch); `foo(1)`
#   domain_error(thread_property,foo(1)); `foo` and `1` and `debug(false,true)`
#   type_error(property,T); `alias(x)` on main permission_error('re-alias',thread,main);
#   `alias(1)`, `class(1)` type_error(atom,1); `set_thread(1.5,class(a))`
#   type_error(thread,1.5); `set_thread(self,class(user))` yes and
#   thread_property(main,class(user)). '$debug_thread_class'(foo,true,A,B) with no thread
#   of class foo: A=0,B=0 (the class entry is set); a second call with the same value is
#   true and leaves A and B UNBOUND; (nosuch,true,A,B) 0,0; (foo,1,A,B) is true (1 is a
#   Boolean); errors: (1,true,_,_) type_error(atom,1); (_,true,_,_) and (foo,_,_,_)
#   instantiation_error; (foo,bar,_,_) type_error(bool,bar). With the main thread of class
#   foo and debug mode false, (foo,true,A,B) gives A=1,B=1 (matching and changed) and
#   (foo,false,A,B) gives 1,1 again. debug_reset_from_class is true.
const _SETT = LK.pl_set_thread2_va
const _DTC = LK.pl_debug_thread_class4_va
const _DRC = LK.pl_debug_reset_from_class0_va
const _STC = LK.pl_thread_setconcurrency2_va
_unb(ld, t) = LK.PL_is_variable(ld, t)  # the reference is still unbound

@testset "THR-A5 r16: thread_setconcurrency/2 (pl-thread.c:3523-3544)" begin
    gd, ld = _gd_ld()
    getc() = Int(ccall((:pthread_getconcurrency, "libc.so.6"), Cint, ()))
    setc(n::Int) =
        Int(ccall((:pthread_setconcurrency, "libc.so.6"), Cint, (Cint,), Cint(n)))
    saved = getc()
    try
        @test setc(0) == 0 && getc() == 0
        ok, t = _call(ld, _STC, _v(), _i(0))  # swipl: X = 0, nothing set
        @test ok && lk_eq(lk_answer(ld, t), _i(0)) && getc() == 0
        ok, t = _call(ld, _STC, _v(), _i(3))                      # swipl: Y = the old level
        @test ok && lk_eq(lk_answer(ld, t), _i(0)) && getc() == 3
        ok, t = _call(ld, _STC, _v(), _i(3))  # swipl: Z = 3, nothing set
        @test ok && lk_eq(lk_answer(ld, t), _i(3)) && getc() == 3
        ok, _ = _call(ld, _STC, _i(5), _i(3))  # swipl: yes, 5 is not the level
        @test ok && getc() == 3 && LK.PL_exception(ld, 0) == 0
        w = _ref(ld, _v())
        ok, _ = _call(ld, _STC, w, w)                             # swipl: W = 3
        @test ok && lk_eq(lk_answer(ld, w), _i(3)) && getc() == 3
        # swipl: true with the exception pending (the C does not clear it, nor return false)
        ok, _ = _call(ld, _STC, _v(), _a(:a))
        @test ok && _formal(ld) == ["type_error", "integer", "a"]
        ok, _ = _call(ld, _STC, _v(), _v())
        @test ok && _formal(ld) == ["instantiation_error"]
        ok, _ = _call(ld, _STC, _v(), _i(-1))  # swipl: system_error, EINVAL
        @test !ok && _formal(ld) == ["system_error"] && getc() == 3
        ok, t = _call(ld, _STC, _v(), _i(0))                      # 3 -> 0: set
        @test ok && lk_eq(lk_answer(ld, t), _i(3)) && getc() == 0
    finally
        setc(saved)
    end
end

@testset "THR-A5 r17: set_thread/2, the safe properties (pl-thread.c:3050-3097)" begin
    gd, ld, main, i2, i3, i4 = _threads_db()
    @atomic i2.thread_data.magic = LK.LD_MAGIC                    # a live engine: acquire_ldata() accepts it
    sd(th, p) = _call(ld, _SETT, th, p)
    dbg() = [
        lk_eq(r[2], _c(:debug, _TRUE)) for r in _all(ld, _TP, _a(:main), _c(:debug, _v()))
    ]
    ok, _ = sd(_a(:main), _c(:debug, _FALSE))                     # swipl: yes
    @test ok && main.debug == false && dbg() == [false]
    ok, _ = sd(_a(:main), _c(:debug, _a(:on)))                    # swipl: debug(on) yes
    @test ok && main.debug == true && dbg() == [true]
    ok, _ = sd(_i(1), _c(:debug, _FALSE))  # swipl: set_thread(1, debug(false)) yes
    @test ok && main.debug == false
    ok, _ = sd(_a(:self), _c(:debug, _i(1)))                      # swipl: debug(1) yes
    @test ok && main.debug == true
    ok, _ = sd(_a(:w7), _c(:debug, _FALSE))                       # another thread, by alias
    @test ok && i2.debug == false && main.debug == true
    ok, _ = sd(_i(4), _c(:debug, _FALSE))  # an exited thread, by number
    @test ok && i4.debug == false
    # the classes
    @test main.class === nothing
    ok, _ = sd(_a(:self), _c(:class, _a(:user)))                  # swipl: yes
    @test ok && LK.sym_text(main.class) == "user"
    res = _all(ld, _TP, _a(:main), _c(:class, _v()))              # swipl: class(user)
    @test length(res) == 1 && lk_eq(res[1][2], _c(:class, _a(:user)))
    ok, _ = sd(_a(:main), _c(:class, _a(:foo)))
    @test ok && LK.sym_text(main.class) == "foo"
    ok, _ = sd(_a(:main), _c(:class, _a(:foo)))  # the same class again: nothing changes
    @test ok && LK.sym_text(main.class) == "foo"
    ok, _ = sd(_a(:w7), _c(:class, _a(:bar)))  # a thread with local data of its own
    @test ok && LK.sym_text(i2.class) == "bar" && LK.sym_text(main.class) == "foo"
    old4 = i4.class
    ok, _ = sd(_i(4), _c(:class, _a(:bar)))                       # an exited thread: existence_error (the C of 10.1.21)
    @test !ok && i4.class === old4 && LK.PL_exception(ld, 0) != 0
    LK.PL_clear_exception(ld)
    # the debug mode, to false (a true mode prints a message: r19)
    for val in (_FALSE, _i(0))
        ok, _ = sd(_a(:main), _c(:debug_mode, val))  # swipl: debug_mode(false), (0) yes
        @test ok && !ld.debugstatus_debugging
    end
    res = _all(ld, _TP, _a(:main), _c(:debug_mode, _v()))
    @test length(res) == 1 && lk_eq(res[1][2], _c(:debug_mode, _FALSE))
    ok, _ = sd(_a(:w7), _c(:debug_mode, _FALSE))
    @test ok && !i2.thread_data.debugstatus_debugging
    @test LK.PL_exception(ld, 0) == 0
    i2.thread_data = nothing                                      # a record with no local data
    # existence_error(thread, w7) for both, nothing set (the C of 10.1.21)
    old7 = i2.class
    for prop in (_c(:debug_mode, _FALSE), _c(:class, _a(:baz)))
        ok, _ = sd(_a(:w7), prop)
        @test !ok && LK.PL_exception(ld, 0) != 0
        LK.PL_clear_exception(ld)
    end
    @test i2.class === old7
    # the errors
    for (th, prop, want) in (
        (_a(:self), _c(:debug, _a(:foo)), ["type_error", "bool", "foo"]),
        (_a(:self), _c(:debug, _v()), ["instantiation_error"]),
        (_a(:nosuch), _c(:debug, _TRUE), ["existence_error", "thread", "nosuch"]),
        (_a(:main), _c(:foo, _i(1)), ["domain_error", "thread_property", "<other>"]),
        (_a(:main), _a(:foo), ["type_error", "property", "foo"]),
        (_a(:main), _i(1), ["type_error", "property", "<other>"]),
        (_a(:main), _c(:debug, _FALSE, _TRUE), ["type_error", "property", "<other>"]),
        (_a(:main), _v(), ["instantiation_error"]),  # swipl: instantiation_error
        (_a(:main), _c(:alias, _a(:x)),
            ["permission_error", "re-alias", "thread", "main"]),
        (_a(:main), _c(:alias, _v()), ["instantiation_error"]),
        (_a(:main), _c(:alias, _i(1)), ["type_error", "atom", "<other>"]),
        (_a(:self), _c(:class, _i(1)), ["type_error", "atom", "<other>"]),
        (_a(:self), _c(:class, _v()), ["instantiation_error"]),
        (_v(), _c(:class, _a(:a)), ["instantiation_error"]),
        (_f(1.5), _c(:class, _a(:a)), ["type_error", "thread", "<other>"]),
        (_a(:self), _c(:debug_mode, _a(:foo)), ["type_error", "bool", "foo"]),
        (_a(:self), _c(:debug_mode, _v()), ["instantiation_error"])
    )
        ok, _ = sd(th, prop)
        @test !ok && _formal(ld) == want
    end
    @test LK.sym_text(main.class) == "foo" && main.debug == true  # the errors changed nothing
    @test lk_lock_free(gd, LK.L_THREAD)
end

@testset "THR-A5 r18: \$debug_thread_class/4, debug_reset_from_class/0, debug false" begin
    gd, ld, main, i2, i3, i4 = _threads_db()
    ts = gd.thread
    dtc(c, b) = _call(ld, _DTC, c, b, _v(), _v())
    @test !LK.debug_thread_class(ld, LK.mk_sym(_P, :nosuch))                     # no entry: false
    ok, t = dtc(_a(:nosuch), _FALSE)  # the entry is already false: true, A and B unbound
    @test ok && _unb(ld, t + 2) && _unb(ld, t + 3)
    ok, t = dtc(_a(:nosuch), _TRUE)  # swipl: 0, 0 (no thread of the class)
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(0)) && lk_eq(lk_answer(ld, t + 3), _i(0))
    @test LK.debug_thread_class(ld, LK.mk_sym(_P, :nosuch)) &&
        ts.debug_classes[LK.sym_key(LK.mk_sym(_P, :nosuch))]
    ok, t = dtc(_a(:nosuch), _TRUE)  # swipl: true, A and B stay unbound
    @test ok && _unb(ld, t + 2) && _unb(ld, t + 3)
    ok, t = dtc(_a(:nosuch), _FALSE)
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(0)) && lk_eq(lk_answer(ld, t + 3), _i(0))
    @test !LK.debug_thread_class(ld, LK.mk_sym(_P, :nosuch))
    ok, t = dtc(_a(:foo), _i(1))  # swipl: true (1 is a Boolean), 0, 0
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(0)) && lk_eq(lk_answer(ld, t + 3), _i(0))
    @test LK.debug_thread_class(ld, LK.mk_sym(_P, :foo))
    ok, t = dtc(_a(:foo), _i(0))
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(0)) &&
        !LK.debug_thread_class(ld, LK.mk_sym(_P, :foo))
    for (c, b, want) in (
        (_i(1), _TRUE, ["type_error", "atom", "<other>"]),
        (_v(), _TRUE, ["instantiation_error"]),
        (_a(:foo), _v(), ["instantiation_error"]),
        (_a(:foo), _a(:bar), ["type_error", "bool", "bar"])
    )
        ok, _ = dtc(c, b)
        @test !ok && _formal(ld) == want
    end
    @test !LK.debug_thread_class(ld, LK.mk_sym(_P, :foo))                        # the errors set nothing
    # a running thread of the class whose mode already agrees (false): nothing changes
    main.class = LK.mk_sym(_P, :cls)
    ok, t = dtc(_a(:cls), _FALSE)  # the entry is false already: no change at all
    @test ok && _unb(ld, t + 2)
    # `update_debug_mode_from_class`: no class gives false; a false entry sets false
    main.class = nothing
    @test !LK.update_debug_mode_from_class(ld, nothing)           # no class: false
    main.class = LK.mk_sym(_P, :cls)
    old = Ref(true)
    LK.update_debug_mode_from_class(ld, old)  # swipl: debug_reset_from_class yes
    @test old[] == false && !ld.debugstatus_debugging
    rc = _DRC(ld, LK.PL_new_term_ref(ld), 0, _CTX)                # swipl: yes
    @test rc == LK.FTRUE && !ld.debugstatus_debugging
    @test lk_lock_free(gd, LK.L_THREAD)
end

# These rows turn a debug mode ON or OFF through `debugmode`, which sends `printMessage`:
# in the bare `_gd_ld()` database that may fail or raise, so they have their own testset
# and assert the STATE (`debugstatus_debugging`, the counts), not the result of the call.
@testset "THR-A5 r19: debug mode true, the printMessage path (pl-thread.c:2852-2887)" begin
    gd, ld, main, i2, i3, i4 = _threads_db()
    # `alloc_thread` makes a bare local data: no standard streams, where a thread of swipl has them from `copy_local_data`
    # (`copyStandardStreams`, pl-file.c:371-392, without PL_THREAD_CUR_STREAMS: streams 0..SNO_USER_ERROR shared with the
    # creator, then Scurin = Suser_input and Scurout = Suser_output). `printMessagev` reads `Suser_error` of the engine it
    # runs in (pl-error.c printMessagev), which `$debug_thread_class` does for each running thread of the class. The row
    # does what `copy_local_data!` (src/pl-thread.jl) does.
    i2.thread_data.S__iob = ld.S__iob                    # the process's streams (`Serror`)
    for s in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        i2.thread_data.IO_streams[s + 1] = ld.IO_streams[s + 1]
    end
    i2.thread_data.IO_streams[LK.SNO_CURRENT_INPUT + 1] = LK.Suser_input(ld)
    i2.thread_data.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = LK.Suser_output(ld)
    @atomic i2.thread_data.magic = LK.LD_MAGIC           # started: `initialise_thread` (acquire_ldata answers no other)
    dtc(c, b) = _call(ld, _DTC, c, b, _v(), _v())
    main.class = LK.mk_sym(_P, :k)                                      # as class(k), k false
    ok, t = dtc(_a(:k), _TRUE)                                    # swipl: matching 1, set 1
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(1)) && lk_eq(lk_answer(ld, t + 3), _i(1))
    @test ld.debugstatus_debugging && LK.debug_thread_class(ld, LK.mk_sym(_P, :k))
    ok, t = dtc(_a(:k), _TRUE)                                    # swipl: true, unbound
    @test ok && _unb(ld, t + 2) && _unb(ld, t + 3)
    ok, t = dtc(_a(:k), _FALSE)                                   # swipl: matching 1, set 1
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(1)) && lk_eq(lk_answer(ld, t + 3), _i(1))
    @test !ld.debugstatus_debugging && !LK.debug_thread_class(ld, LK.mk_sym(_P, :k))
    # the thread w7 has class k and its mode is true already: it matches, but is not set
    i2.class = LK.mk_sym(_P, :k)
    i2.thread_data.debugstatus_debugging = true
    ok, t = dtc(_a(:k), _TRUE)                                    # main is set, w7 is not
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(2)) && lk_eq(lk_answer(ld, t + 3), _i(1))
    @test ld.debugstatus_debugging && i2.thread_data.debugstatus_debugging
    ok, t = dtc(_a(:k), _FALSE)
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(2)) && lk_eq(lk_answer(ld, t + 3), _i(2))
    @test !ld.debugstatus_debugging && !i2.thread_data.debugstatus_debugging
    # a thread that is not running does not count
    i2.status = LK.PL_THREAD_EXITED
    ok, t = dtc(_a(:k), _TRUE)
    @test ok && lk_eq(lk_answer(ld, t + 2), _i(1)) && lk_eq(lk_answer(ld, t + 3), _i(1))
    i2.status = LK.PL_THREAD_RUNNING
    # set_thread(main, class(C)) when C is a debugging class: the mode follows
    main.class = nothing
    ld.debugstatus_debugging = false
    _call(ld, _SETT, _a(:main), _c(:class, _a(:k)))
    @test LK.sym_text(main.class) == "k" && ld.debugstatus_debugging
    # debug_mode(true) and (false) through set_thread, read back with thread_property
    _call(ld, _SETT, _a(:main), _c(:debug_mode, _FALSE))
    res = _all(ld, _TP, _a(:main), _c(:debug_mode, _v()))
    @test length(res) == 1 && lk_eq(res[1][2], _c(:debug_mode, _FALSE))
    @test !ld.debugstatus_debugging
    _call(ld, _SETT, _a(:main), _c(:debug_mode, _TRUE))
    res = _all(ld, _TP, _a(:main), _c(:debug_mode, _v()))
    @test length(res) == 1 && lk_eq(res[1][2], _c(:debug_mode, _TRUE))
    @test ld.debugstatus_debugging
    # debug_reset_from_class: the mode of the thread is the class's (k is true now)
    _call(ld, _SETT, _a(:main), _c(:debug_mode, _FALSE))
    @test _DRC(ld, LK.PL_new_term_ref(ld), 0, _CTX) == LK.FTRUE
    @test ld.debugstatus_debugging
    main.class = nothing                                          # no class: the mode stays
    ld.debugstatus_debugging = false
    @test _DRC(ld, LK.PL_new_term_ref(ld), 0, _CTX) == LK.FTRUE
    @test !ld.debugstatus_debugging
end
