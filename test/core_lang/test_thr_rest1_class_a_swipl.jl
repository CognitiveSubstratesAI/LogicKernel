# ORIGINAL: LK-ONLY — thread_statistics/3 of THR-REST1 (pl-thread.c thread_statistics; the lane's other nine predicates are THR-A's: not registered here)
using Test, LogicKernel
const LK = LogicKernel

# test/core_lang/test_thr_rest1_class_a_swipl.jl — r01 registration of thread_statistics/3; r03 thread_statistics/3.
# (r02, r04-r09 of the lane's file are not taken: their predicates are THR-A's definitions and are not registered here.)
# Kill rows are `@test`s INSIDE testsets.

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
    return _ok(gd, ld, _rf("catch", goal, _rf("error", E, _vv()), _rs("true")), _rf("==", E, formal))
end
# the goal fails without raising
function _fails(gd, ld, goal::_R)::Bool
    r = !_run(gd, ld, _rf("catch", goal, _vv(), _rs("fail")))
    LK.PL_exception(ld, 0) != 0 && LK.PL_clear_exception(ld)
    return r
end
_ended(info)::Bool =
    timedwait(() -> istaskdone(info.task::Task), 120.0) === :ok && !istaskfailed(info.task::Task)

function _spawn(gd, ld, goal::_R, alias::String, opts::_R...)
    ok, _ = _call(ld, LK.pl_thread_create3_va, goal, LK.PL_new_term_ref(ld),
        _rlist(_rf("alias", _rs(alias)), opts...))
    @assert ok
    return gd.thread.infos[gd.thread.highest_allocated]
end
_send(gd, ld, to::String, msg::String) = _ok(gd, ld, _rf("thread_send_message", _rs(to), _rs(msg)))
_getmsg(gd, ld, msg::String) = _ok(gd, ld,
    _rf("thread_get_message", _rs("main"), _rs(msg), _rlist(_rf("timeout", _rg(60)))))
_join(gd, ld, alias::String) = _ok(gd, ld, _rf("thread_join", _rs(alias), _vv()))
# a worker: runs `before`, tells `main` `<tag>_ready`, waits for `<tag>_go` in its own queue
_worker(tag::String, before::_R...) = _rconj(before...,
    _rf("thread_send_message", _rs("main"), _rs(tag * "_ready")),
    _rf("thread_get_message", _rs(tag * "_go")))
_main(gd) = gd.thread.infos[1]

@testset "THR-REST1 r01: registration (pl-thread.c BeginPredDefs)" begin
    es = [e for e in LK.PL_predicates_from_thread if e.predicate_name == "thread_statistics" && e.arity == 3]
    @test length(es) == 1
    @test length(es) == 1 && (es[1].flags & LK.PL_FA_VARARGS) != 0
end

@testset "THR-REST1 r03: thread_statistics/3 (swipl 10.1.20 errors; values: only the type, the kernel's counts differ)" begin
    gd, ld = _gd_ld()
    ts(t, k, v) = _rf("thread_statistics", t, k, v)
    inst = _rs("instantiation_error")
    # swipl: nonexist existence_error(thread,nonexist); var instantiation_error; foo(x) type_error(thread,foo(x));
    # key foo domain_error(statistics_key,foo) (context statistics/2); var key instantiation_error; key 3 type_error(atom,3)
    @test _err(gd, ld, ts(_rs("nonexist"), _rs("errors"), _vv()), _rf("existence_error", _rs("thread"), _rs("nonexist")))
    @test _err(gd, ld, ts(_vv(), _rs("errors"), _vv()), inst)
    @test _err(gd, ld, ts(_rf("foo", _rs("x")), _rs("errors"), _vv()), _rf("type_error", _rs("thread"), _rf("foo", _rs("x"))))
    @test _err(gd, ld, ts(_rs("main"), _rs("foo"), _vv()), _rf("domain_error", _rs("statistics_key"), _rs("foo")))
    @test _err(gd, ld, ts(_rs("main"), _vv(), _vv()), inst)
    @test _err(gd, ld, ts(_rs("main"), _rg(3), _vv()), _rf("type_error", _rs("atom"), _rg(3)))
    # swipl: errors, warnings, inferences, heapused integers, cputime a float (main and another thread); the numbers are swipl's own
    for (key, ty) in (("errors", "integer"), ("warnings", "integer"), ("inferences", "integer"),
        ("heapused", "integer"), ("cputime", "float"))
        V = _vv()
        @test _ok(gd, ld, ts(_rs("main"), _rs(key), V), _rf(ty, V))
    end
    # the worker asks for its own statistics (swipl: integer and float) and is asked by main
    I = _vv(); C = _vv()
    info = _spawn(gd, ld, _rconj(ts(_rs("r03w"), _rs("inferences"), I), _rf("integer", I),
        ts(_rs("r03w"), _rs("cputime"), C), _rf("float", C),
        _rf("thread_send_message", _rs("main"), _rs("r03_ready")),
        _rf("thread_get_message", _rs("r03_go"))), "r03w")
    @test _getmsg(gd, ld, "r03_ready")
    for (key, ty) in (("errors", "integer"), ("inferences", "integer"), ("heapused", "integer"), ("cputime", "float"))
        V = _vv()
        @test _ok(gd, ld, ts(_rs("r03w"), _rs(key), V), _rf(ty, V))
        V = _vv()
        @test _ok(gd, ld, ts(_rg(info.pl_tid), _rs(key), V), _rf(ty, V))
    end
    @test _err(gd, ld, ts(_rs("r03w"), _rs("foo"), _vv()), _rf("domain_error", _rs("statistics_key"), _rs("foo")))
    @test _err(gd, ld, ts(_rs("r03w"), _vv(), _vv()), inst)
    @test _send(gd, ld, "r03w", "r03_go")
    @test _ended(info)
    # swipl: ended, not joined -> permission_error(statistics,thread,Id); joined -> existence_error(thread,Id)
    perm = _rf("permission_error", _rs("statistics"), _rs("thread"), _rs("r03w"))
    @test _err(gd, ld, ts(_rs("r03w"), _rs("errors"), _vv()), perm)
    @test _err(gd, ld, ts(_rs("r03w"), _rs("cputime"), _vv()), perm)
    @test _join(gd, ld, "r03w")
    @test _err(gd, ld, ts(_rs("r03w"), _rs("errors"), _vv()), _rf("existence_error", _rs("thread"), _rs("r03w")))
    # NOT tested (named refusal, NotPortedError): thread_statistics of the MAIN thread asked from another thread (swipl answers).
end
