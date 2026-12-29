# ORIGINAL: LK-ONLY — the ten remaining thread predicates of THR-REST1 (pl-thread.c is_thread, set_thread, thread_statistics, thread_sigwait / thread_wait_signal, thread_affinity / get_cpuset, thread_setconcurrency, debug_thread_class, debug_reset_from_class, update_debug_mode_from_class, thread_local_clause_count, thread_local_predicate_size). Expected values: swipl 10.1.20 (the pin build, on PATH) answered every goal and error formal below (queried 2026-12-08, `swipl -q q.pl` with `catch/3` around each goal). Hand-written, with the reason at the row: the machine's CPU list, the numbers `thread_statistics/3` returns (only the type is pinned), the byte size of a thread-local predicate (the kernel's own count), the state of the records (`info.debug`, `info.class`, `debugstatus_debugging`: swipl answers these through thread_property/2 and the flag `debug`, which the kernel does not have yet), `$thread_sigwait/1` with a Prolog signal (swipl cannot raise one from Prolog), the refusal that is a DIVERGES (a mask different from the current one cannot be set). Nothing prints in a thread.
using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_thr_rest1_class_a_swipl.jl — r01 registration; r02 is_thread/1; r03 thread_statistics/3; r04 set_thread/2;
# r05 $debug_thread_class/4 + debug_reset_from_class/0; r06 $thread_local_clause_count/3 + $thread_local_predicate_size/3;
# r07 thread_setconcurrency/2; r09 $thread_sigwait/1 (the lane's r08, thread_affinity/3, is not taken: its pin is the lane's refusal of a different mask, where the branch's function sets the mask). Kill rows are `@test`s INSIDE testsets.

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl, src/pl-prims.jl, src/pl-incl.jl, src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end
_vv() = LK.mk_var(_R, LK.fresh_var_keys!(1))

const _CTX = LK.foreign_context{_R}(LK.FRG_FIRST_CALL, UInt(0), nothing)
_put!(ld, dst::Int, x::Int) = LK.PL_put_term(ld, dst, x)
_put!(ld, dst::Int, x::_R) = LK.putSlotValue!(ld, dst + 1, x)

# one DIRECT call of the foreign function `f`: (true or false, the first argument reference)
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

function _run(gd, ld, goal::_R)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    return LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
end
# the conjunction of `gs` is true; an exception left behind is cleared
function _ok(gd, ld, gs::_R...)::Bool
    r = _run(gd, ld, _rconj(gs...))
    LK.PL_exception(ld, 0) != 0 && LK.PL_clear_exception(ld)
    return r
end
# `goal` raises error(Formal, _) with Formal == `formal` (the context is not compared: it holds the kernel's message text)
function _err(gd, ld, goal::_R, formal::_R)::Bool
    E = _vv()
    return _ok(
        gd,
        ld,
        _rf("catch", goal, _rf("error", E, _vv()), _rs("true")),
        _rf("==", E, formal)
    )
end
# the goal fails without raising
function _fails(gd, ld, goal::_R)::Bool
    r = !_run(gd, ld, _rf("catch", goal, _vv(), _rs("fail")))
    LK.PL_exception(ld, 0) != 0 && LK.PL_clear_exception(ld)
    return r
end
_ended(info)::Bool =
    timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok &&
    !istaskfailed(info.task::Task)

# the id `alloc_thread` hands out next: the slot freed last, else the next one never used
_next_tid(gd)::Int =
    isempty(gd.thread.free) ? gd.thread.highest_allocated + 1 : last(gd.thread.free)
function _spawn(gd, ld, goal::_R, alias::String, opts::_R...)
    tid = _next_tid(gd)
    ok, _ = _call(ld, LK.pl_thread_create3_va, goal, LK.PL_new_term_ref(ld),
        _rlist(_rf("alias", _rs(alias)), opts...))
    @assert ok
    return gd.thread.infos[tid]
end
_send(gd, ld, to::String, msg::String) =
    _ok(gd, ld, _rf("thread_send_message", _rs(to), _rs(msg)))
_getmsg(gd, ld, msg::String) = _ok(gd, ld,
    _rf("thread_get_message", _rs("main"), _rs(msg), _rlist(_rf("timeout", _rg(60)))))
_join(gd, ld, alias::String) = _ok(gd, ld, _rf("thread_join", _rs(alias), _vv()))
# a worker: runs `before`, tells `main` `<tag>_ready`, waits for `<tag>_go` in its own queue
_worker(tag::String, before::_R...) = _rconj(before...,
    _rf("thread_send_message", _rs("main"), _rs(tag * "_ready")),
    _rf("thread_get_message", _rs(tag * "_go")))
_main(gd) = gd.thread.infos[1]
# A worker's local data (`alloc_thread`) has no standard streams: a thread of swipl has them from `copy_local_data`
# (`copyStandardStreams`, pl-file.c:371-392, without PL_THREAD_CUR_STREAMS: streams 0..SNO_USER_ERROR shared with the creator, then
# Scurin = Suser_input and Scurout = Suser_output). `printMessagev` reads `Suser_error` of the engine it runs in (pl-error.c), which
# set_thread(debug_mode) and `$debug_thread_class` do for a running thread. A worker
# made with `alloc_thread` alone has none: the helper does what `copy_local_data!` does, for the worker `wld` of the creator `ld`.
function _copy_standard_streams!(wld, ld)
    wld.S__iob = ld.S__iob                              # the process's streams (`Serror`)
    for s in (LK.SNO_USER_INPUT, LK.SNO_USER_OUTPUT, LK.SNO_USER_ERROR)
        wld.IO_streams[s + 1] = ld.IO_streams[s + 1]
    end
    wld.IO_streams[LK.SNO_CURRENT_INPUT + 1] = LK.Suser_input(ld)
    wld.IO_streams[LK.SNO_CURRENT_OUTPUT + 1] = LK.Suser_output(ld)
    return wld
end

@testset "THR-REST1 r01: registration (pl-thread.c BeginPredDefs)" begin
    for (name, arity) in (("is_thread", 1), ("set_thread", 2), ("thread_statistics", 3),
        ("\$thread_sigwait", 1), ("thread_affinity", 3), ("thread_setconcurrency", 2),
        ("\$debug_thread_class", 4), ("debug_reset_from_class", 0),
        ("\$thread_local_clause_count", 3), ("\$thread_local_predicate_size", 3))
        es = [
            e for e in LK.PL_predicates_from_thread if
            e.predicate_name == name && e.arity == arity
        ]
        @test length(es) == 1
        @test length(es) == 1 && (es[1].flags & LK.PL_FA_VARARGS) != 0
    end
end

@testset "THR-REST1 r02: is_thread/1 (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    # swipl: main and 1 true; nonexist, foo(x), a variable, 3.5, 0, 99999 and `self` false, none raises
    @test _ok(gd, ld, _rf("is_thread", _rs("main")))
    @test _ok(gd, ld, _rf("is_thread", _rg(1)))
    @test _fails(gd, ld, _rf("is_thread", _rs("nonexist")))
    @test _fails(gd, ld, _rf("is_thread", _rf("foo", _rs("x"))))
    @test _fails(gd, ld, _rf("is_thread", _vv()))
    @test _fails(gd, ld, _rf("is_thread", _rg(3.5)))
    @test _fails(gd, ld, _rf("is_thread", _rg(0)))
    @test _fails(gd, ld, _rf("is_thread", _rg(99999)))
    @test _fails(gd, ld, _rf("is_thread", _rs("self")))
    # inside a thread (swipl): is_thread(main) true, is_thread(self) false, is_thread(own alias) true
    info = _spawn(gd, ld,
        _worker("r02", _rf("is_thread", _rs("main")),
            _rf("\\+", _rf("is_thread", _rs("self"))), _rf("is_thread", _rs("r02w"))), "r02w")
    @test _getmsg(gd, ld, "r02_ready")
    @test _ok(gd, ld, _rf("is_thread", _rs("r02w")))
    @test _ok(gd, ld, _rf("is_thread", _rg(info.pl_tid)))
    @test _send(gd, ld, "r02w", "r02_go")
    @test _ended(info)
    # swipl: an ended thread that is not joined is still a thread; joined, neither alias nor number is
    @test _ok(gd, ld, _rf("is_thread", _rs("r02w")))
    @test _join(gd, ld, "r02w")
    @test _fails(gd, ld, _rf("is_thread", _rs("r02w")))
    @test _fails(gd, ld, _rf("is_thread", _rg(info.pl_tid)))
end

@testset "THR-REST1 r03: thread_statistics/3 (swipl 10.1.20 errors; values: only the type, the kernel's counts differ)" begin
    gd, ld = _gd_ld()
    ts(t, k, v) = _rf("thread_statistics", t, k, v)
    inst = _rs("instantiation_error")
    # swipl: nonexist existence_error(thread,nonexist); var instantiation_error; foo(x) type_error(thread,foo(x));
    # key foo domain_error(statistics_key,foo) (context statistics/2); var key instantiation_error; key 3 type_error(atom,3)
    @test _err(
        gd,
        ld,
        ts(_rs("nonexist"), _rs("errors"), _vv()),
        _rf("existence_error", _rs("thread"), _rs("nonexist"))
    )
    @test _err(gd, ld, ts(_vv(), _rs("errors"), _vv()), inst)
    @test _err(
        gd,
        ld,
        ts(_rf("foo", _rs("x")), _rs("errors"), _vv()),
        _rf("type_error", _rs("thread"), _rf("foo", _rs("x")))
    )
    @test _err(
        gd,
        ld,
        ts(_rs("main"), _rs("foo"), _vv()),
        _rf("domain_error", _rs("statistics_key"), _rs("foo"))
    )
    @test _err(gd, ld, ts(_rs("main"), _vv(), _vv()), inst)
    @test _err(
        gd, ld, ts(_rs("main"), _rg(3), _vv()), _rf("type_error", _rs("atom"), _rg(3))
    )
    # swipl: errors, warnings, inferences, heapused integers, cputime a float (main and another thread); the numbers are swipl's own
    for (key, ty) in
        (("errors", "integer"), ("warnings", "integer"), ("inferences", "integer"),
        ("heapused", "integer"), ("cputime", "float"))
        V = _vv()
        @test _ok(gd, ld, ts(_rs("main"), _rs(key), V), _rf(ty, V))
    end
    # the worker asks for its own statistics (swipl: integer and float) and is asked by main
    I = _vv()
    C = _vv()
    info = _spawn(gd, ld,
        _rconj(ts(_rs("r03w"), _rs("inferences"), I), _rf("integer", I),
            ts(_rs("r03w"), _rs("cputime"), C), _rf("float", C),
            _rf("thread_send_message", _rs("main"), _rs("r03_ready")),
            _rf("thread_get_message", _rs("r03_go"))), "r03w")
    @test _getmsg(gd, ld, "r03_ready")
    for (key, ty) in (
        ("errors", "integer"),
        ("inferences", "integer"),
        ("heapused", "integer"),
        ("cputime", "float")
    )
        V = _vv()
        @test _ok(gd, ld, ts(_rs("r03w"), _rs(key), V), _rf(ty, V))
        V = _vv()
        @test _ok(gd, ld, ts(_rg(info.pl_tid), _rs(key), V), _rf(ty, V))
    end
    @test _err(
        gd,
        ld,
        ts(_rs("r03w"), _rs("foo"), _vv()),
        _rf("domain_error", _rs("statistics_key"), _rs("foo"))
    )
    @test _err(gd, ld, ts(_rs("r03w"), _vv(), _vv()), inst)
    # swipl: the system time of a thread is [0,0] (NO_THREAD_SYSTEM_TIME), also another thread's
    for t in ("main", "r03w")
        @test _ok(gd, ld, ts(_rs(t), _rs("system_time"), _rlist(_rg(0), _rg(0))))
    end
    # swipl: an error printed by the thread counts for it, not for main (pl-thread.c:7444-7449); not the count of statistics/2
    info.thread_data.statistics.errors = 3
    info.thread_data.statistics.warnings = 5
    @test _ok(gd, ld, ts(_rs("r03w"), _rs("errors"), _rg(3)))
    @test _ok(gd, ld, ts(_rs("r03w"), _rs("warnings"), _rg(5)))
    @test _ok(gd, ld, ts(_rs("main"), _rs("errors"), _rg(ld.statistics.errors)))
    # swipl: a blob is an atom and no key: domain_error(statistics_key,<stream>(..)); no lock stays held
    blob = LK._blob_term!(gd.atoms, gd.atom_symbols, _R, info.symbol)
    @test _err(
        gd,
        ld,
        ts(_rs("main"), blob, _vv()),
        _rf("domain_error", _rs("statistics_key"), blob)
    )
    @test _err(
        gd,
        ld,
        ts(_rs("r03w"), blob, _vv()),
        _rf("domain_error", _rs("statistics_key"), blob)
    )
    @test lk_lock_free(gd, LK.L_THREAD)
    # an engine that is on no thread has no user time (pl-thread.c:7520: has_tid)
    info.has_tid = false
    @test _ok(gd, ld, ts(_rs("r03w"), _rs("cputime"), _rg(0.0)))
    info.has_tid = true
    @test _send(gd, ld, "r03w", "r03_go")
    @test _ended(info)
    # swipl: ended, not joined -> permission_error(statistics,thread,Id); joined -> existence_error(thread,Id)
    perm = _rf("permission_error", _rs("statistics"), _rs("thread"), _rs("r03w"))
    @test _err(gd, ld, ts(_rs("r03w"), _rs("errors"), _vv()), perm)
    @test _err(gd, ld, ts(_rs("r03w"), _rs("cputime"), _vv()), perm)
    @test _join(gd, ld, "r03w")
    @test _err(
        gd,
        ld,
        ts(_rs("r03w"), _rs("errors"), _vv()),
        _rf("existence_error", _rs("thread"), _rs("r03w"))
    )
end

@testset "THR-REST1 r04: set_thread/2 (swipl 10.1.20 errors; the record's state hand-written: thread_property/2 and the flag `debug` are not in the kernel)" begin
    gd, ld = _gd_ld()
    st(t, p) = _rf("set_thread", t, p)
    inst = _rs("instantiation_error")
    typ(a, b) = _rf("type_error", _rs(a), b)
    @test _err(
        gd,
        ld,
        st(_rs("foo"), _rf("debug", _rs("false"))),
        _rf("existence_error", _rs("thread"), _rs("foo"))
    )
    @test _err(gd, ld, st(_vv(), _rf("debug", _rs("false"))), inst)
    @test _err(
        gd,
        ld,
        st(_rf("foo", _rs("x")), _rf("debug", _rs("false"))),
        typ("thread", _rf("foo", _rs("x")))
    )
    # swipl: 3, foo, foo(1,2) -> type_error(property,P); foo(1) -> domain_error(thread_property,foo(1)); a variable -> instantiation_error
    @test _err(gd, ld, st(_rs("main"), _rg(3)), typ("property", _rg(3)))
    @test _err(gd, ld, st(_rs("main"), _vv()), inst)
    @test _err(gd, ld, st(_rs("main"), _rs("foo")), typ("property", _rs("foo")))
    @test _err(
        gd,
        ld,
        st(_rs("main"), _rf("foo", _rg(1), _rg(2))),
        typ("property", _rf("foo", _rg(1), _rg(2)))
    )
    @test _err(
        gd,
        ld,
        st(_rs("main"), _rf("foo", _rg(1))),
        _rf("domain_error", _rs("thread_property"), _rf("foo", _rg(1)))
    )
    # swipl: debug(x) / debug_mode(x) type_error(bool,x); debug(_), class(_), alias(_), debug_mode(_) instantiation_error; class(3), alias(3) type_error(atom,3)
    @test _err(gd, ld, st(_rs("main"), _rf("debug", _rs("x"))), typ("bool", _rs("x")))
    @test _err(gd, ld, st(_rs("main"), _rf("debug", _vv())), inst)
    @test _err(gd, ld, st(_rs("main"), _rf("class", _vv())), inst)
    @test _err(gd, ld, st(_rs("main"), _rf("class", _rg(3))), typ("atom", _rg(3)))
    @test _err(gd, ld, st(_rs("main"), _rf("alias", _vv())), inst)
    @test _err(gd, ld, st(_rs("main"), _rf("alias", _rg(3))), typ("atom", _rg(3)))
    @test _err(gd, ld, st(_rs("self"), _rf("debug_mode", _rs("x"))), typ("bool", _rs("x")))
    @test _err(gd, ld, st(_rs("self"), _rf("debug_mode", _vv())), inst)
    # swipl: a thread that has an alias cannot get another: permission_error(re-alias,thread,main)
    @test _err(gd, ld, st(_rs("main"), _rf("alias", _rs("x"))),
        _rf("permission_error", _rs("re-alias"), _rs("thread"), _rs("main")))
    # debug(Bool): `self`, `main`, 1 name the calling thread (swipl: thread_property(main,debug(B)) follows)
    @test _ok(gd, ld, st(_rs("self"), _rf("debug", _rs("false"))))
    @test _main(gd).debug == false
    @test _ok(gd, ld, st(_rs("main"), _rf("debug", _rs("true"))))
    @test _main(gd).debug == true
    @test _ok(gd, ld, st(_rg(1), _rf("debug", _rs("false"))))
    @test _main(gd).debug == false
    # class(Atom) (swipl: thread_property(main,class(C)) follows)
    @test _ok(gd, ld, st(_rs("main"), _rf("class", _rs("r04c"))))
    @test LK.sym_text(_main(gd).class) == "r04c"
    @test _ok(gd, ld, st(_rs("main"), _rf("class", _rs("user"))))
    @test LK.sym_text(_main(gd).class) == "user"
    # debug_mode(Bool) (swipl: the flag `debug` follows; `on` is accepted)
    @test _ok(gd, ld, st(_rs("main"), _rf("debug_mode", _rs("true"))))
    @test ld.debugstatus_debugging == true
    @test _ok(gd, ld, st(_rs("main"), _rf("debug_mode", _rs("false"))))
    @test ld.debugstatus_debugging == false
    @test _ok(gd, ld, st(_rs("main"), _rf("debug_mode", _rs("on"))))
    @test ld.debugstatus_debugging == true
    @test _ok(gd, ld, st(_rs("main"), _rf("debug_mode", _rs("false"))))
    # a worker (swipl: debug(true), class(cls1), debug_mode(true) true; alias(zz) permission_error(re-alias,thread,w))
    info = _spawn(gd, ld, _worker("r04"), "r04w", _rf("class", _rs("r04wc")))
    @test _getmsg(gd, ld, "r04_ready")
    @test LK.sym_text(info.class) == "r04wc"
    @test _err(gd, ld, st(_rs("r04w"), _rf("alias", _rs("r04zz"))),
        _rf("permission_error", _rs("re-alias"), _rs("thread"), _rs("r04w")))
    @test _ok(gd, ld, st(_rs("r04w"), _rf("debug", _rs("true"))))
    @test info.debug == true
    @test _ok(gd, ld, st(_rs("r04w"), _rf("class", _rs("r04c2"))))
    @test LK.sym_text(info.class) == "r04c2"
    wld = _copy_standard_streams!(LK._thread_ld(ld, info), ld)
    @test _ok(gd, ld, st(_rs("r04w"), _rf("debug_mode", _rs("true"))))
    @test wld.debugstatus_debugging == true
    @test _ok(gd, ld, st(_rs("r04w"), _rf("debug_mode", _rs("false"))))
    @test wld.debugstatus_debugging == false
    @test _send(gd, ld, "r04w", "r04_go")
    @test _ended(info)
    @test _join(gd, ld, "r04w")
    # swipl: a joined thread -> existence_error(thread,w)
    @test _err(
        gd,
        ld,
        st(_rs("r04w"), _rf("debug", _rs("true"))),
        _rf("existence_error", _rs("thread"), _rs("r04w"))
    )
end

@testset "THR-REST1 r05: \$debug_thread_class/4, debug_reset_from_class/0 (swipl 10.1.20)" begin
    gd, ld = _gd_ld()
    dtc(c, d, m, s) = _rf("\$debug_thread_class", c, d, m, s)
    inst = _rs("instantiation_error")
    unbound(g, M, S) = _ok(gd, ld, g, _rf("var", M), _rf("var", S))
    counts(g, M, S, m, s) = _ok(gd, ld, g, _rf("==", M, _rg(m)), _rf("==", S, _rg(s)))
    # swipl: var class instantiation_error, 3 type_error(atom,3), var, debug-flag instantiation_error, foo type_error(bool,foo)
    @test _err(gd, ld, dtc(_vv(), _rs("false"), _vv(), _vv()), inst)
    @test _err(
        gd,
        ld,
        dtc(_rg(3), _rs("false"), _vv(), _vv()),
        _rf("type_error", _rs("atom"), _rg(3))
    )
    @test _err(gd, ld, dtc(_rs("r05c"), _vv(), _vv(), _vv()), inst)
    @test _err(
        gd,
        ld,
        dtc(_rs("r05c"), _rs("foo"), _vv(), _vv()),
        _rf("type_error", _rs("bool"), _rs("foo"))
    )
    # swipl: a class nobody has, set true: true with 0 and 0; the same again: true with the outputs UNBOUND (C returns true without
    # unifying A3, A4 when the table says so already); `1` and `on` are the Booleans true
    M = _vv()
    S = _vv()
    @test counts(dtc(_rs("r05n"), _rs("true"), M, S), M, S, 0, 0)
    M = _vv()
    S = _vv()
    @test unbound(dtc(_rs("r05n"), _rg(1), M, S), M, S)
    M = _vv()
    S = _vv()
    @test unbound(dtc(_rs("r05n"), _rs("on"), M, S), M, S)
    # the main thread with a class (swipl: counted, its mode set, the flag `debug` follows).  Kernel: counted only when MAIN calls
    # (the loop in pl_debug_thread_class4_va uses `_thread_ld`; this piece's src fix, commit it with the test)
    @test _ok(gd, ld, _rf("set_thread", _rs("main"), _rf("debug_mode", _rs("false"))))
    @test _ok(gd, ld, _rf("set_thread", _rs("main"), _rf("class", _rs("r05m"))))
    M = _vv()
    S = _vv()
    @test unbound(dtc(_rs("r05m"), _rs("false"), M, S), M, S)
    M = _vv()
    S = _vv()
    @test counts(dtc(_rs("r05m"), _rs("true"), M, S), M, S, 1, 1)
    @test ld.debugstatus_debugging == true
    M = _vv()
    S = _vv()
    @test unbound(dtc(_rs("r05m"), _rs("true"), M, S), M, S)
    M = _vv()
    S = _vv()
    @test counts(dtc(_rs("r05m"), _rs("false"), M, S), M, S, 1, 1)
    @test ld.debugstatus_debugging == false
    # debug_reset_from_class (swipl: table true, set_thread(main,debug_mode(false)), reset -> flag true)
    M = _vv()
    S = _vv()
    @test _ok(gd, ld, dtc(_rs("r05m"), _rs("true"), M, S))
    @test _ok(gd, ld, _rf("set_thread", _rs("main"), _rf("debug_mode", _rs("false"))))
    @test ld.debugstatus_debugging == false
    @test _ok(gd, ld, _rs("debug_reset_from_class"))
    @test ld.debugstatus_debugging == true
    @test _ok(gd, ld, _rf("set_thread", _rs("main"), _rf("class", _rs("r05n2"))))   # a class whose table entry is the default false
    @test ld.debugstatus_debugging == false
    @test _ok(gd, ld, _rf("set_thread", _rs("main"), _rf("debug_mode", _rs("true"))))
    @test _ok(gd, ld, _rs("debug_reset_from_class"))
    @test ld.debugstatus_debugging == false
    # another thread of a class (swipl: (cls,true) 1,1 for a running thread, again unbound, (cls,false) 1,1)
    @test _ok(gd, ld, _rf("set_thread", _rs("main"), _rf("debug_mode", _rs("false"))))
    info = _spawn(gd, ld, _worker("r05"), "r05w", _rf("class", _rs("r05wc")))
    @test _getmsg(gd, ld, "r05_ready")
    wld = _copy_standard_streams!(LK._thread_ld(ld, info), ld)
    M = _vv()
    S = _vv()
    @test counts(dtc(_rs("r05wc"), _rs("true"), M, S), M, S, 1, 1)
    @test wld.debugstatus_debugging == true
    M = _vv()
    S = _vv()
    @test unbound(dtc(_rs("r05wc"), _rs("true"), M, S), M, S)
    M = _vv()
    S = _vv()
    @test counts(dtc(_rs("r05wc"), _rs("false"), M, S), M, S, 1, 1)
    @test wld.debugstatus_debugging == false
    @test _send(gd, ld, "r05w", "r05_go")
    @test _ended(info)
    @test _join(gd, ld, "r05w")
    # swipl: joined, the class has no thread left -> 0, 0
    M = _vv()
    S = _vv()
    @test counts(dtc(_rs("r05wc"), _rs("true"), M, S), M, S, 0, 0)
    @test _fails(gd, ld, _rf("debug_reset_from_class", _vv()))   # swipl: debug_reset_from_class/1 does not exist
end

@testset "THR-REST1 r06: \$thread_local_clause_count/3, \$thread_local_predicate_size/3 (swipl 10.1.20; the byte size is the kernel's)" begin
    gd, ld = _gd_ld()
    # the head must be module-qualified (swipl: an unqualified head answers false, the predicate is not transparent)
    cnt(h, t, n) = _rf("\$thread_local_clause_count", _rf(":", _rs("user"), h), t, n)
    siz(h, t, n) = _rf("\$thread_local_predicate_size", _rf(":", _rs("user"), h), t, n)
    @test _ok(gd, ld, _rf("thread_local", _rf("/", _rs("r06tl"), _rg(1))))
    @test _ok(gd, ld, _rf("dynamic", _rf("/", _rs("r06dy"), _rg(1))))
    @test _ok(gd, ld, _rf("assertz", _rf("r06st", _rg(1))))
    info = _spawn(gd, ld,
        _worker("r06", _rf("assertz", _rf("r06tl", _rg(1))),
            _rf("assertz", _rf("r06tl", _rg(2))), _rf("assertz", _rf("r06tl", _rg(3)))), "r06w")
    @test _getmsg(gd, ld, "r06_ready")
    head = _rf("r06tl", _vv())
    # swipl: count(user:tl(_), w1, 5) for the five clauses the thread asserted; by number too; a wrong count or a non-integer fails
    @test _ok(gd, ld, cnt(head, _rs("r06w"), _rg(3)))
    @test _ok(gd, ld, cnt(head, _rg(info.pl_tid), _rg(3)))
    N = _vv()
    @test _ok(gd, ld, cnt(head, _rs("r06w"), N), _rf("==", N, _rg(3)))
    @test _fails(gd, ld, cnt(head, _rs("r06w"), _rg(2)))
    @test _fails(gd, ld, cnt(head, _rs("r06w"), _rs("a")))
    # swipl: size an integer > 0 (upstream's test: > 100*24 for 100 clauses)
    B = _vv()
    @test _ok(gd, ld, siz(head, _rs("r06w"), B), _rf("integer", B), _rf(">", B, _rg(0)))
    B = _vv()
    @test _ok(gd, ld, siz(head, _rg(info.pl_tid), B), _rf("integer", B))
    @test _fails(gd, ld, siz(head, _rs("r06w"), _rs("a")))
    # swipl: false for an unknown thread, a non-thread term, a variable thread, a dynamic predicate that is not thread-local,
    # a static one, an undefined one
    for mk in (cnt, siz)
        @test _fails(gd, ld, mk(head, _rs("nonexist"), _vv()))
        @test _fails(gd, ld, mk(head, _rf("foo", _rs("x")), _vv()))
        @test _fails(gd, ld, mk(head, _vv(), _vv()))
        @test _fails(gd, ld, mk(_rf("r06dy", _vv()), _rs("main"), _vv()))
        @test _fails(gd, ld, mk(_rf("r06dy", _vv()), _rs("r06w"), _vv()))
        @test _fails(gd, ld, mk(_rf("r06st", _vv()), _rs("main"), _vv()))
        @test _fails(gd, ld, mk(_rf("r06nopred", _vv()), _rs("main"), _vv()))
    end
    # swipl: a variable head instantiation_error; the head 3 type_error(callable,3)
    @test _err(gd, ld, cnt(_vv(), _rs("main"), _vv()), _rs("instantiation_error"))
    @test _err(
        gd,
        ld,
        _rf("\$thread_local_clause_count", _rg(3), _rs("main"), _vv()),
        _rf("type_error", _rs("callable"), _rg(3))
    )
    @test _err(
        gd,
        ld,
        _rf("\$thread_local_predicate_size", _vv(), _rs("main"), _vv()),
        _rs("instantiation_error")
    )
    # swipl: main declared it and never used it: count 0 (true), size FAILS; after assertz(r06tl(9)) in main: count 1, size an integer
    # (the kernel's answer for the first two rows is the least certain of the file: `getProcDefinitionForThread(def, 1)` for main)
    N = _vv()
    @test _ok(gd, ld, cnt(head, _rs("main"), N), _rf("==", N, _rg(0)))
    @test _fails(gd, ld, siz(head, _rs("main"), _vv()))
    @test _ok(gd, ld, _rf("assertz", _rf("r06tl", _rg(9))))
    N = _vv()
    @test _ok(gd, ld, cnt(head, _rs("main"), N), _rf("==", N, _rg(1)))
    B = _vv()
    @test _ok(gd, ld, siz(head, _rs("main"), B), _rf("integer", B))
    # swipl: the thread joined, neither answers for it
    @test _send(gd, ld, "r06w", "r06_go")
    @test _ended(info)
    @test _join(gd, ld, "r06w")
    @test _fails(gd, ld, cnt(head, _rs("r06w"), _vv()))
    @test _fails(gd, ld, siz(head, _rs("r06w"), _vv()))
end

@testset "THR-REST1 r07: thread_setconcurrency/2 (swipl 10.1.20: 0 at start, the set value reads back, -1 -> system_error 'Invalid argument')" begin
    gd, ld = _gd_ld()
    tsc(o, n) = _rf("thread_setconcurrency", o, n)
    # the level is the process's (libc keeps one word): the start value is read and restored, not assumed (swipl: 0 in a fresh process)
    O = _vv()
    C = _vv()
    C2 = _vv()
    @test _ok(gd, ld, tsc(O, O), _rf("integer", O), tsc(_vv(), _rg(3)), tsc(C, C),
        _rf("==", C, _rg(3)),
        tsc(_vv(), O), tsc(C2, C2), _rf("==", C2, O))
    # swipl: the call that sets the new value answers the old one (0 -> 3: Old = 0)
    O = _vv()
    B = _vv()
    @test _ok(gd, ld, tsc(O, O), tsc(B, _rg(3)), _rf("==", B, O), tsc(_vv(), O))
    # swipl: -1 -> error(system_error, context(system:thread_setconcurrency/2, 'Invalid argument'))
    E = _vv()
    M = _vv()
    @test _ok(gd, ld,
        _rf(
            "catch",
            tsc(_vv(), _rg(-1)),
            _rf("error", E, _rf("context", _vv(), M)),
            _rs("true")
        ),
        _rf("==", E, _rs("system_error")), _rf("==", M, _rs("Invalid argument")))
    # swipl: the C `succeed` is outside the `if`: an Old that does not unify (7) and a New that is no integer both succeed; swipl leaves the
    # type_error(integer,a) pending ("did not clear exception", printed); the kernel clears it silently (a deliberate difference)
    @test _ok(gd, ld, tsc(_rg(7), _rg(3)))
    @test _ok(gd, ld, tsc(_vv(), _rs("a")))
    @test _ok(gd, ld, tsc(_vv(), _rg(0)))
end

@testset "THR-REST1 r09: \$thread_sigwait/1 (swipl 10.1.20: a signalled goal ends the wait with false; a signalled throw with that exception)" begin
    gd, ld = _gd_ld()
    # swipl: the waiting thread runs the signalled goal, the call then fails (thread_wait_signal returns -1), the thread's status is `false`;
    # throw(boom) -> exception(boom). The message after the wait is never sent.
    for (tag, goal, status) in (("r09a", _rs("true"), _rs("false")),
        ("r09b", _rf("throw", _rs("boom")), _rf("exception", _rs("boom"))))
        info = _spawn(gd, ld,
            _rconj(_rf("thread_send_message", _rs("main"), _rs(tag * "_ready")),
                _rf("\$thread_sigwait", _vv()),
                _rf("thread_send_message", _rs("main"), _rs(tag * "_passed"))), tag * "w")
        @test _getmsg(gd, ld, tag * "_ready")
        @test _ok(gd, ld, _rf("thread_signal", _rs(tag * "w"), goal))
        @test _ended(info)
        S = _vv()
        @test _ok(gd, ld, _rf("thread_join", _rs(tag * "w"), S), _rf("==", S, status))
        @test _fails(
            gd,
            ld,
            _rf("thread_get_message", _rs("main"), _rs(tag * "_passed"),
                _rlist(_rf("timeout", _rg(0))))
        )
    end
    # a Prolog signal (hand-written: swipl cannot raise one from Prolog): returned as its name, its bit cleared. Raised on the calling engine and
    # the foreign function called DIRECTLY: no Prolog step can dispatch it first
    @test LK.raiseSignal(ld, LK.SIG_CLAUSE_GC)
    ok, t0 = _call(ld, LK.pl_thread_sigwait1_va, _vv())
    @test ok && lk_eq(lk_answer(ld, t0), _rs("prolog:clause_gc"))
    @test !LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)
    LK.updateAlerted(ld)
    # two pending: the lower number first (the loop walks the bits upwards), the other stays
    @test LK.raiseSignal(ld, LK.SIG_CLAUSE_GC)
    @test LK.raiseSignal(ld, LK.SIG_ATOM_GC)
    ok, t0 = _call(ld, LK.pl_thread_sigwait1_va, _vv())
    @test ok && lk_eq(lk_answer(ld, t0), _rs("prolog:atom_gc"))
    @test LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC) &&
        !LK.pendingGcSignal(ld, LK.SIG_ATOM_GC)
    # an argument that does not unify with the name: false, the signal is consumed all the same
    ok, _ = _call(ld, LK.pl_thread_sigwait1_va, _rs("foo"))
    @test !ok
    @test !LK.pendingGcSignal(ld, LK.SIG_CLAUSE_GC)
    LK.updateAlerted(ld)
end

@testset "THR-REST1 r10: thread_affinity/3, the errors of get_cpuset and of get_thread (swipl 10.1.20, queried 2026-12-20; no mask is set)" begin
    gd, ld = _gd_ld()
    ta(t, n) = _rf("thread_affinity", t, _vv(), n)
    # swipl: an empty New is domain_error(cpu_affinity,[]) (pl-thread.c get_cpuset `n == 0`; kills TR1-M38's other domain, and TR1-M40's skipped read)
    @test _err(
        gd, ld, ta(_rs("main"), _rnil()), _rf("domain_error", _rs("cpu_affinity"), _rnil())
    )
    # swipl: a negative CPU is domain_error(not_less_than_zero,-1); a CPU past the count existence_error(cpu,100000). Old is read from the thread
    # and differs from New, so `PL_compare(A2, A3) != 0` reads New (TR1-M40 reads it only when Old equals New: no error)
    @test _err(gd, ld, ta(_rs("main"), _rlist(_rg(-1))),
        _rf("domain_error", _rs("not_less_than_zero"), _rg(-1)))
    @test _err(gd, ld, ta(_rs("main"), _rlist(_rg(100000))),
        _rf("existence_error", _rs("cpu"), _rg(100000)))
    # swipl: an unknown thread raises existence_error(thread,T), by alias and by number (pl-thread.c `get_thread(A1, &info, true)`; TR1-M41 fails silently)
    @test _err(gd, ld, ta(_rs("nonexist"), _vv()),
        _rf("existence_error", _rs("thread"), _rs("nonexist")))
    @test _err(gd, ld, ta(_rg(99999), _vv()),
        _rf("existence_error", _rs("thread"), _rg(99999)))
end

@testset "THR-REST1 r11: get_cpuset, called directly (pl-thread.c:2343-2374: `i < 0` and `i >= cpu_count`; a mask is built, none is set)" begin
    gd, ld = _gd_ld()
    n = LK.CpuCount()
    mk(xs::Int...) =
        (t=LK.PL_new_term_ref(ld); _put!(ld, t, _rlist((_rg(x) for x in xs)...)); t)
    # CPU 0 and the last CPU (n - 1) exist: the set holds them, no error is pending (TR1-M35 takes 0 for a negative CPU, TR1-M34 is silent here)
    @test LK.get_cpuset(ld, mk(0)) == BitSet([0])
    @test LK.PL_exception(ld, 0) == 0
    @test LK.get_cpuset(ld, mk(n - 1)) == BitSet([n - 1])
    @test LK.PL_exception(ld, 0) == 0
    # swipl 10.1.20 (cpu_count 4, `thread_affinity(main,_,[4])`): CPU number n is existence_error(cpu,n); the count itself is no CPU (TR1-M34 lets it in)
    @test LK.get_cpuset(ld, mk(n)) === nothing
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    if ex != 0
        @test lk_eq(
            LK.child(lk_answer(ld, ex), 2), _rf("existence_error", _rs("cpu"), _rg(n))
        )
        LK.PL_clear_exception(ld)
    end
    # a negative CPU is domain_error(not_less_than_zero,-1) and not the CPU count's error
    @test LK.get_cpuset(ld, mk(-1)) === nothing
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    if ex != 0
        @test lk_eq(LK.child(lk_answer(ld, ex), 2),
            _rf("domain_error", _rs("not_less_than_zero"), _rg(-1)))
        LK.PL_clear_exception(ld)
    end
end

@testset "THR-REST1 r12: forThreadLocalDataUnsuspended visits a RUNNING thread (pl-thread.c; the site TR1-M22's old text names)" begin
    gd, ld = _gd_ld()
    visit() = (
        seen=Any[];
        LK.forThreadLocalDataUnsuspended(
            ld, (tld, ctx) -> (push!(ctx, tld); nothing), seen
        );
        seen
    )
    @test LK.PL_thread_self(ld) == 1
    i2 = LK.alloc_thread(gd)
    i3 = LK.alloc_thread(gd)
    @test isempty(visit())                       # reserved records and the caller are passed over
    @atomic i2.thread_data.magic = LK.LD_MAGIC   # started: `initialise_thread`
    @atomic i3.thread_data.magic = LK.LD_MAGIC
    # `info->status == PL_THREAD_RUNNING || info->in_exit_hooks`: a running thread that is not in its exit hooks is visited (TR1-M22 asks only the second)
    i2.status = LK.PL_THREAD_RUNNING
    seen = visit()
    @test length(seen) == 1 && seen[1] === i2.thread_data
    # a thread in its exit hooks is visited as well, in id order
    i3.in_exit_hooks = true
    seen = visit()
    @test length(seen) == 2 && seen[1] === i2.thread_data && seen[2] === i3.thread_data
    # neither running nor in the hooks: passed over
    i2.status = LK.PL_THREAD_EXITED
    i3.in_exit_hooks = false
    @test isempty(visit())
end

@testset "THR-REST1 r13: thread_statistics/3 reads the clock of the calling thread for runtime and system_time (pl-thread.c: `cputime`, `runtime`, `system_time` are recomputed for the caller)" begin
    gd, ld = _gd_ld()
    ts(k, v) = _rf("thread_statistics", _rs("main"), _rs(k), v)
    # swipl 10.1.20: thread_statistics(main,runtime,[T,D]) answers two integers (the list form, milliseconds). The kernel recomputes the user clock of the
    # calling thread before it reads it (`ThreadCPUTime(CPU_USER)`); a stale value is planted, a fresh one is never negative (TR1-S1 refreshes cputime only)
    ld.statistics.user_cputime = -1.0
    R = _vv()
    D = _vv()
    @test _ok(
        gd,
        ld,
        ts("runtime", _rlist(R, D)),
        _rf("integer", R),
        _rf("integer", D),
        _rf(">=", R, _rg(0))
    )
    @test ld.statistics.user_cputime >= 0.0
    # the same for the system clock
    ld.statistics.system_cputime = -1.0
    R = _vv()
    D = _vv()
    @test _ok(
        gd, ld, ts("system_time", _rlist(R, D)), _rf("integer", R), _rf(">=", R, _rg(0))
    )
    @test ld.statistics.system_cputime >= 0.0
end

@testset "THR-REST1 r14: set_thread(self, alias(A)) inside a thread that has no alias (pl-thread.c:3066-3070: `aliasThread(PL_thread_self(), ATOM_thread, alias)`)" begin
    gd, ld = _gd_ld()
    # swipl 10.1.20 (queried 2026-12-20): a thread created without alias runs set_thread(self, alias(zzz)); is_thread(zzz) is true, the thread is
    # reached by that alias, and joins with `true`. TR1-S3 answers true without entering the alias
    tid = _next_tid(gd)
    ok, _ = _call(ld, LK.pl_thread_create3_va,
        _rconj(_rf("set_thread", _rs("self"), _rf("alias", _rs("r14a"))),
            _rf("thread_send_message", _rs("main"), _rs("r14_ready")),
            _rf("thread_get_message", _rs("r14_go"))),
        LK.PL_new_term_ref(ld), _rnil())
    @test ok
    info = gd.thread.infos[tid]
    @test _getmsg(gd, ld, "r14_ready")
    @test _ok(gd, ld, _rf("is_thread", _rs("r14a")))
    @test _ok(gd, ld, _rf("is_thread", _rg(info.pl_tid)))
    # the message goes by number: a failing alias must not leave the worker waiting for it
    @test _ok(gd, ld, _rf("thread_send_message", _rg(info.pl_tid), _rs("r14_go")))
    @test _ended(info)
    S = _vv()
    @test _ok(gd, ld, _rf("thread_join", _rg(info.pl_tid), S), _rf("==", S, _rs("true")))
    @test _fails(gd, ld, _rf("is_thread", _rs("r14a")))
end

@testset "THR-REST1 r15: \$thread_local_predicate_size/3 asks the flag, not only the vector (pl-thread.c:8229-8260 `isoff(def, P_THREAD_LOCAL)`)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    siz(h, t, n) = _rf("\$thread_local_predicate_size", _rf(":", _rs("user"), h), t, n)
    @test _ok(gd, ld, _rf("thread_local", _rf("/", _rs("r15tl"), _rg(1))))
    info = _spawn(gd, ld, _worker("r15", _rf("assertz", _rf("r15tl", _rg(1)))), "r15w")
    @test _getmsg(gd, ld, "r15_ready")
    head = _rf("r15tl", _vv())
    def = _rproc(db, head).definition
    # the worker localised the predicate: the flag is on, the vector is there, the size is an integer
    @test (def.flags & LK.P_THREAD_LOCAL) != 0 && def.local_ !== nothing
    B = _vv()
    @test _ok(gd, ld, siz(head, _rs("r15w"), B), _rf("integer", B), _rf(">", B, _rg(0)))
    # the state `resetProcedure!` leaves (it clears every flag but SPY_ME and P_DIRTYREG and keeps `local_`): the vector still holds the worker's
    # instance, the flag is off. upstream's C answers false for it (`isoff(def, P_THREAD_LOCAL)`, where its union of `impl.local` and `impl.clauses`
    # makes the vector unreadable); TR1-M9 drops that test and measures the instance
    def.flags &= ~LK.P_THREAD_LOCAL
    @test _fails(gd, ld, siz(head, _rs("r15w"), _vv()))
    def.flags |= LK.P_THREAD_LOCAL
    B = _vv()
    @test _ok(gd, ld, siz(head, _rs("r15w"), B), _rf("integer", B))
    @test _send(gd, ld, "r15w", "r15_go")
    @test _ended(info)
    @test _join(gd, ld, "r15w")
end
