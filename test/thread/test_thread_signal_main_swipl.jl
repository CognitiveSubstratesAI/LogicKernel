# ORIGINAL: LK-ONLY — the main thread's record holds the main engine (src/pl-thread.jl `_set_main_engine!`; pl-thread.c initPrologThreads,
# `info->thread_data = &PL_local_data`): what another thread can do to `main` through it.
# test/thread/test_thread_signal_main_swipl.jl:
#   * m1: another thread signals `main`, and main runs the goal, as itself; m2: a signalled throw ends main's wait for a message;
#   * m3: `thread_statistics(main, K, V)` asked by another thread; m4: main's queue once the engine is entered;
#   * m5: who enters the engine, and who does not.
# The expected answers of m1 to m4 are swipl 10.1.20's (`swipl -g`): m1 `true-main`, m2 `from_other-true`, m3 a number for each of the keys and
# `domain_error(statistics_key, nosuch)`, m4 `true-1` and an empty queue.
# Every wait of the main thread for another one's work is bounded by `timeout(60)`.
# UNVERIFIED on the kernel (nothing was run when the file was written): the gate decides.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-thread.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "core_lang", "rules_common.jl"))

_eq(a, b) = _rf("==", a, b)
_create(goal, id) = _rf("thread_create", goal, id, _rlist())
_join_true(id, st) = _rconj(_rf("thread_join", id, st), _eq(st, _rs("true")))
_get60(q, msg) =
    _rf("thread_get_message", q, msg, _rlist(_rf("timeout", _rg(60))))

const _STAT_KEYS = ("inferences", "cputime", "process_cputime", "stack")

# a booted database with the rows' clauses, its engine attached to the calling task as the main thread, with an open foreign frame
function _gd_ld()
    db = _RDB()
    gd, ld = db.gd, db.ld
    I, S, M, X, E = _rv(1), _rv(2), _rv(3), _rv(4), _rv(5)
    row!(name, body...) = _radd!(db, _rs(name), _rconj(body...))
    # m1: main runs the goal (`thread_self` answers main), then finds its message
    row!(
        "m1",
        _create(
            _rf(
                "thread_signal", _rs("main"),
                _rconj(
                    _rf("thread_self", X),
                    _rf("thread_send_message", _rs("main"), _rf("ran", X))
                )
            ), I
        ),
        _join_true(I, S),
        _get60(_rs("main"), _rf("ran", M)),
        _eq(M, _rs("main"))
    )
    # m2: main waits for a message nobody sends; the signal of the other thread throws there
    row!(
        "m2",
        _create(
            _rconj(
                _rf("thread_get_message", _rs("go")),       # main is inside its catch/3 when it sends `go`
                _rf("thread_signal", _rs("main"), _rf("throw", _rs("from_other")))
            ), I
        ),
        _rf(
            "catch",
            _rconj(
                _rf("thread_send_message", I, _rs("go")), _get60(_rs("main"), _rs("never"))
            ), E, _rs("true")
        ),
        _eq(E, _rs("from_other")),
        _join_true(I, S)
    )
    # m3: the statistics of main, read by the other thread, which joins with `true` only when the answer is a number
    for k in _STAT_KEYS
        row!(
            "m3_" * k,
            _create(
                _rconj(
                    _rf("thread_statistics", _rs("main"), _rs(k), X), _rf("number", X)
                ), I
            ),
            _join_true(I, S)
        )
    end
    row!(
        "m3_nosuch",
        _create(
            _rf(
                "catch",
                _rconj(
                    _rf("thread_statistics", _rs("main"), _rs("nosuch"), X), _rs("fail")
                ),
                _rf(
                    "error", _rf("domain_error", _rs("statistics_key"), _rs("nosuch")), E
                ), _rs("true")
            ), I
        ),
        _join_true(I, S)
    )
    # m4: main's queue is one queue before and after the engine is entered (by the first thread_create/3)
    row!(
        "m4",
        _rf("thread_send_message", _rs("main"), _rf("hello", _rg(0))),
        _create(_rf("thread_send_message", _rs("main"), _rf("hello", _rg(1))), I),
        _join_true(I, S),
        _get60(_rs("main"), _rf("hello", _rg(1))),
        _get60(_rs("main"), _rf("hello", _rg(0))),
        _rf("\\+", _rf("thread_peek_message", _rs("main"), M))
    )
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# a row of the database holds: no exception is left pending (a failed row's exception is cleared)
function _holds(gd, ld, name::String)::Bool
    g = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, g + 1, _rs(name))
    ok = LK.callProlog(gd, ld, LK.MODULE_user(gd).index, g, LK.PL_Q_PASS_EXCEPTION)
    LK.PL_exception(ld, 0) != 0 && LK.PL_clear_exception(ld)
    return ok
end

@testset "S13MAIN1 m1: a goal another thread signals to main is run by main (pl-thread.c:3644-3731)" begin
    gd, ld = _gd_ld()
    @test _holds(gd, ld, "m1")
    @test gd.thread.infos[1].thread_data === ld             # entered by thread_create/3
    @test ld.thread_sig_head === nothing                    # served: nothing is left in main's list
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "S13MAIN1 m2: a signalled throw ends main's wait for a message" begin
    gd, ld = _gd_ld()
    @test _holds(gd, ld, "m2")
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "S13MAIN1 m3: thread_statistics/3 of main from another thread" begin
    gd, ld = _gd_ld()
    for k in _STAT_KEYS
        @test _holds(gd, ld, "m3_" * k)
    end
    @test _holds(gd, ld, "m3_nosuch")
    @test !LK.holdsLock(gd, LK.L_THREAD)
end

@testset "S13MAIN1 m4: main's queue is the same one once its engine is entered" begin
    gd, ld = _gd_ld()
    mq = gd.thread.main_messages
    @test _holds(gd, ld, "m4")
    @test gd.thread.infos[1].thread_data === ld
    @test gd.thread.main_messages === mq
end

@testset "S13MAIN1 m5: the engine is entered once, and only thread 1's" begin
    db = _RDB()
    gd = db.gd
    main = gd.thread.infos[1]
    main.thread_data = nothing                              # the state initPrologThreads! makes
    info = LK.alloc_thread(gd)
    other = info.thread_data
    @test other.thread_info === info
    LK._set_main_engine!(gd, other)                         # thread 2's engine is not the main one
    @test main.thread_data === nothing
    LK._set_main_engine!(gd, db.ld)
    @test main.thread_data === db.ld
    second = LK.PL_local_data{_R}(gd)                       # it names thread 1's record as well (src/pl-global.jl): the first one stays
    LK._set_main_engine!(gd, second)
    @test main.thread_data === db.ld
    @test !LK.holdsLock(gd, LK.L_THREAD)
end
