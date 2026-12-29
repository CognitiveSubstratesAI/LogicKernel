# ORIGINAL: the rows of `dispatch_signal` (pl-setup.c:486-633 at swipl-devel 18168e629eab): Prolog handlers, PLSIG_THROW, the critical region.
# test/core_lang/test_dispatch_signal_swipl.jl. NOT RUN when written (edit-only lane, nothing compiled).
# Expected values from swipl (2026-12-22, `kill -USR1` to itself with `on_signal(usr1, _, H)`): H = h, a clause storing its argument: `usr1`;
# H = t, a clause throwing ball(S): `ball(usr1)`; H = throw: `error(signal(usr1,10), _)`. The kernel installs no OS handler
# (`prepareSignal!`), so the rows call `dispatch_signal` themselves; the engine's fields after it are read off the C text.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-setup.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

const _USR1 = 10

function _sg_db()
    db = _RDB()
    gd, ld = db.gd, db.ld
    S = _rv(1)
    _radd!(db, _rf("sg_h", S), _rf("nb_setval", _rs("sg_got"), S))
    _radd!(db, _rf("sg_t", S), _rf("throw", _rf("ball", S)))
    _radd!(db, _rs("sg_ran"), _rf("nb_getval", _rs("sg_got"), _rs("usr1")))
    ld.GD = gd
    LK.PL_open_foreign_frame(ld)
    return db, gd, ld
end

# whether the handler `sg_h/1` stored `usr1`; an exception of the call (no such variable) is cleared
function _sg_ran(gd, ld)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, _rs("sg_ran"))
    ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
    LK.PL_exception(ld, 0) != 0 && LK.PL_clear_exception(ld)
    return ok
end

# SIGUSR1's record: the Prolog handler `name/1` (nothing: none), no handler function, the given flags
function _sg_set!(db, name::Union{Nothing, String}, flags::Int)
    sh = db.gd.signals_handlers[LK.SIGNAL_INDEX(_USR1)]
    sh.handler = LK.SIGH_NONE
    sh.predicate = name === nothing ? nothing : _rproc(db, _rf(name, _rv(1)))
    sh.flags = flags
    return nothing
end

# what every dispatch puts back
_sg_state(ld) = (
    ld.lTop, ld.fli_context, ld.signal_current, ld.signal_is_sync, ld.depth_info_limit,
    ld.gc.status.blocked, ld.shift_status.blocked
)

@testset "S13SIG2 h: a Prolog handler runs with the signal's name, in a frame of its own" begin
    for (flags, sync) in ((LK.PLSIG_SYNC, true), (0, false))
        db, gd, ld = _sg_db()
        _sg_set!(db, "sg_h", flags)
        @test !_sg_ran(gd, ld)
        ld.signal_current = 3                                   # a handler of signal 3 is interrupted
        ld.depth_info_limit = 1000
        st = _sg_state(ld)
        @test LK.dispatch_signal(ld, _USR1, sync) === nothing
        @test _sg_state(ld) == st
        @test ld.exception_term == 0
        ld.signal_current = 0
        ld.depth_info_limit = LK.DEPTH_NO_LIMIT
        @test _sg_ran(gd, ld)
    end
end

@testset "S13SIG2 t: the exception of a Prolog handler stays pending" begin
    db, gd, ld = _sg_db()
    _sg_set!(db, "sg_t", LK.PLSIG_SYNC)
    ctx = ld.fli_context
    LK.dispatch_signal(ld, _USR1, true)
    @test ld.fli_context == ctx && ld.signal_current == 0
    ex = LK.PL_exception(ld, 0)
    @test ex != 0 && lk_eq(lk_answer(ld, ex), _rf("ball", _rs("usr1")))
    LK.PL_clear_exception(ld)
end

@testset "S13SIG2 e: PLSIG_THROW raises signal(Name, Sig)" begin
    db, gd, ld = _sg_db()
    _sg_set!(db, nothing, LK.PLSIG_THROW | LK.PLSIG_SYNC)
    LK.dispatch_signal(ld, _USR1, true)
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    if ex != 0
        formal = LK.PL_new_term_ref(ld)
        @test LK._PL_get_arg(ld, 1, ex, formal)
        @test lk_eq(lk_answer(ld, formal), _rf("signal", _rs("usr1"), _rg(_USR1)))
    end
    LK.PL_clear_exception(ld)
end

# pl-setup.c:600-613: the context of the exception names the predicate of the environment frame, `context(Name/Arity, _)`
@testset "S13JT2: PLSIG_THROW inside a predicate names it in the context" begin
    db, gd, ld = _sg_db()
    _sg_set!(db, nothing, LK.PLSIG_THROW | LK.PLSIG_SYNC)
    env, pred = ld.environment_frame, ld.frames[1].predicate
    ld.frames[1].predicate = _rproc(db, _rf("sg_t", _rv(1))).definition   # a frame record no query owns
    ld.environment_frame = 1
    LK.dispatch_signal(ld, _USR1, true)
    ld.environment_frame, ld.frames[1].predicate = env, pred
    ex = LK.PL_exception(ld, 0)
    @test ex != 0
    if ex != 0
        context = LK.PL_new_term_ref(ld)
        at = LK.PL_new_term_ref(ld)
        @test LK._PL_get_arg(ld, 2, ex, context) && LK._PL_get_arg(ld, 1, context, at)
        @test lk_eq(lk_answer(ld, at), _rf("/", _rs("sg_t"), _rg(1)))
    end
    LK.PL_clear_exception(ld)
end

# SYNC 11.0.4: 208da714f: a GC signal is handled there
@testset "S13SIG2 c: inside a critical region a signal is raised again, not handled, but for the GC signals" begin
    db, gd, ld = _sg_db()
    c0 = Int(ld.gc.stats.totals.collections)
    _sg_set!(db, "sg_h", LK.PLSIG_SYNC)
    LK.startCritical(ld)
    LK.dispatch_signal(ld, LK.SIG_GC, true)
    @test !LK.pendingGcSignal(ld, LK.SIG_GC) &&
        Int(ld.gc.stats.totals.collections) == c0 + 1
    LK.dispatch_signal(ld, _USR1, true)
    @test LK.pendingSignal(ld, _USR1) == 1
    @test LK.endCritical(ld)
    @test LK.handleSignals(ld) == 1
    @test LK.pendingSignal(ld, _USR1) == 0
    @test _sg_ran(gd, ld)
end

@testset "S13SIG2 n: PLSIG_NOFRAME runs the handler function at once, also in a critical region" begin
    db, gd, ld = _sg_db()
    sh = gd.signals_handlers[LK.SIGNAL_INDEX(LK.SIG_GC)]
    c0 = Int(ld.gc.stats.totals.collections)
    sh.flags = LK.PLSIG_NOFRAME
    LK.startCritical(ld)
    LK.dispatch_signal(ld, LK.SIG_GC, false)
    LK.endCritical(ld)
    @test Int(ld.gc.stats.totals.collections) == c0 + 1 &&
        !LK.pendingGcSignal(ld, LK.SIG_GC)
end

@testset "S13SIG2 a: the handler of SIG_PLABORT leaves its exception pending" begin
    db, gd, ld = _sg_db()
    @test LK.raiseSignal(ld, LK.SIG_PLABORT)
    @test LK.handleSignals(ld) == -1
    ex = LK.PL_exception(ld, 0)
    @test ex != 0 && lk_eq(lk_answer(ld, ex), _rf("unwind", _rs("abort")))
    LK.PL_clear_exception(ld)
end

@testset "S13SIG3 p: a deferred OS signal keeps its pending bit and is handled later" begin
    # the asynchronous PLSIG_SYNC signal is raised again (pl-setup.c:536-541), handleSignals runs its handler
    db, gd, ld = _sg_db()
    _sg_set!(db, "sg_h", LK.PLSIG_SYNC)
    LK.dispatch_signal(ld, _USR1, false)
    # only the bit is read here: a goal called to look at the handler's result would handle the signal first
    @test LK.pendingSignal(ld, _USR1) == 1 && LK.is_signalled(ld)
    @test LK.handleSignals(ld) == 1
    @test LK.pendingSignal(ld, _USR1) == 0 && !LK.is_signalled(ld)
    @test _sg_ran(gd, ld)
    # every signal number has a bit of its own
    db, gd, ld = _sg_db()
    masks = [LK.SIGMASK_MASK(s) for s in LK.MINSIGNAL:LK.MAXSIGNAL]
    @test allunique(masks) && reduce(|, masks) == typemax(UInt64)
    @test LK.SIGMASK_MASK(0) == 0 && LK.SIGMASK_MASK(LK.MAXSIGNAL + 1) == 0
    @test !LK.raiseSignal(ld, 0) && !LK.clearGcSignal!(ld, LK.MAXSIGNAL + 1)
end

const _SG_C_SIGNALS = Int[]                  # the signal of every call of the C handler

_sg_c_handler(sig::Cint)::Cvoid = (push!(_SG_C_SIGNALS, Int(sig)); nothing)

# `'$on_signal'(10, _, user:Old, user:New)` with `Old`, `New` the report `'$foreign_function'(F)` (`nothing`: a variable)
function _sg_on(old, new)
    ff(x) = x === nothing ? _rv(1) : _rf("\$foreign_function", x)
    return _rf(
        "\$on_signal", lk_gnd(_R, _USR1), _rv(2), _rf(":", _rs("user"), ff(old)),
        _rf(":", _rs("user"), ff(new))
    )
end

function _sg_call(gd, ld, goal)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, goal)
    ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
    LK.PL_exception(ld, 0) != 0 && LK.PL_clear_exception(ld)
    return ok
end

# swipl 11.1.0 takes a pointer integer only (0bf03c7fb): `'$foreign_function'(100)` of a plain integer, like a, 2.0 and
# 99999999999999999999 are `domain_error(signal_handler, '$foreign_function'(F))`
@testset "S13SIG4 f: a foreign handler function of a signal is stored, reported and called" begin
    db, gd, ld = _sg_db()
    fptr = @cfunction(_sg_c_handler, Cvoid, (Cint,))
    addr = mk_pointer(_R, Int64(UInt(fptr)))
    sh = gd.signals_handlers[LK.SIGNAL_INDEX(_USR1)]
    @test _sg_call(gd, ld, _sg_on(nothing, addr))
    @test sh.handler == Int(UInt(fptr)) && sh.predicate === nothing
    @test _sg_call(gd, ld, _sg_on(addr, addr))              # the report is the address
    empty!(_SG_C_SIGNALS)
    @test LK.dispatch_signal(ld, _USR1, true) === nothing
    @test _SG_C_SIGNALS == [_USR1]
    for n in (Int64(-5), Int64(100))
        @test _sg_call(gd, ld, _sg_on(nothing, mk_pointer(_R, n)))
        @test sh.handler == n &&
            _sg_call(gd, ld, _sg_on(mk_pointer(_R, n), mk_pointer(_R, n)))
    end
    # The kernel's difference (its marker is in the source): a negative value is not called (upstream's call of it is a memory fault)
    @test _sg_call(gd, ld, _sg_on(nothing, mk_pointer(_R, Int64(-5))))
    @test LK.dispatch_signal(ld, _USR1, true) === nothing
    @test _SG_C_SIGNALS == [_USR1]
    for x in (_rs("a"), lk_gnd(_R, 2.0), lk_gnd(_R, 100))
        goal = _rf(
            "catch", _rf(",", _sg_on(nothing, x), _rs("fail")),
            _rf("error", _rf("domain_error", _rs("signal_handler"), _rv(3)), _rv(4)),
            _rs("true")
        )
        @test _sg_call(gd, ld, goal)
    end
end
