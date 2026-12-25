# ORIGINAL: LK-ONLY — S13DIVWAM2: no signal is handled inside sig_atomic/1 (pl-pro.c:419-430) and inside a cleanup goal (callCleanupHandler,
# pl-wam.c:925-935): `startCritical` ... `endCritical` around the goal. A thread signal sent to the thread itself inside the goal runs after it.
# The expected texts are swipl 10.1.20's (`swipl -g`, the same clauses):
#   s1 `absigc`, s2 (no critical section) `sigabc`, s3 `absigc` (the goal exits), s4 `absigc` (the goal fails).
# And the ball kept while the frames above its catcher are discarded (dbg_discardChoicesAfter, pl-wam.c:2763-2783: PushVal, PopVal):
# a cleanup goal that catches a ball of its own and collects moves it; g1 answers `x(f(a,b))` in swipl 10.1.20.
# NOT RUN when written (edit-only step).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — src/pl-wam.jl, src/pl-pro.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "rules_common.jl"))

const _M = _rv(1)
_put(x) = _rf("assertz", _rf("s13_seen", _rs(x)))
_self() = _rf("thread_self", _M)
# the goal of the rows: send `sig` to this thread, then log a and b
_abc() = _rconj(_rf("thread_signal", _M, _put("sig")), _put("a"), _put("b"))
_scc(goal, cleanup) = _rf("setup_call_cleanup", _rs("true"), goal, cleanup)

"A booted database with the rows' clauses, its engine attached to the calling task, a foreign frame open."
function _crit_db()
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    LK.TLD_set_LD(ld)
    LK.PL_open_foreign_frame(ld)
    _radd!(db, _rs("s1"), _rconj(_self(), _rf("sig_atomic", _abc()), _put("c")))
    _radd!(db, _rs("s2"), _rconj(_self(), _abc(), _put("c")))
    _radd!(db, _rs("s3"), _rconj(_self(), _scc(_rs("true"), _abc()), _put("c")))
    _radd!(db, _rs("s4"), _rconj(_self(), _scc(_rs("fail"), _abc())))
    _radd!(db, _rs("s4"), _put("c"))
    # s13_run(G, T): the atoms the goal G logged, joined
    G, T, L, X = _rv(1), _rv(2), _rv(3), _rv(4)
    _radd!(
        db, _rf("s13_run", G, T),
        _rconj(
            _rf("retractall", _rf("s13_seen", _rv(5))), _rf("call", G),
            _rf("findall", X, _rf("s13_seen", X), L), _rf("atomic_list_concat", L, T)
        )
    )
    return db
end

@testset "a signal waits for the end of the critical section (swipl 10.1.20)" begin
    db = _crit_db()
    for (goal, text) in
        (("s1", "absigc"), ("s2", "sigabc"), ("s3", "absigc"), ("s4", "absigc"))
        row = _rcall(db, _rf("s13_run", _rs(goal), _rv(1)))
        @test first.(row) == ["s13_run($goal,$text)"]
        @test db.ld.critical == 0
    end
end

@testset "the pending ball survives a collection in a cleanup goal (swipl 10.1.20)" begin
    db = _RDB()
    gd, ld = db.gd, db.ld
    ld.GD = gd
    E, L = _rv(1), _rv(2)
    ball = _rf("x", _rf("f", _rs("a"), _rs("b")))
    _radd!(db, _rf("g1", E), _rf("catch", _rs("g2"), E, _rs("true")))
    _radd!(
        db, _rs("g2"),
        _rconj(_rf("numlist", _rg(1), _rg(1000), L), _rf("length", L, _rv(3)), _rs("g3"))
    )
    _radd!(
        db, _rs("g3"),
        _rconj(
            _scc(_rf("member", _rv(1), _rints(1:2)), _rs("g4")), _rf("throw", ball)
        )
    )
    _radd!(
        db, _rs("g4"),
        _rconj(
            _rf("catch", _rf("throw", _rs("y")), _rv(1), _rs("true")),
            _rs("garbage_collect")
        )
    )
    collections = ld.gc.stats.totals.collections
    @test first.(_rcall(db, _rf("g1", _rv(1)))) == ["g1(x(f(a,b)))"]
    @test ld.gc.stats.totals.collections > collections              # the cleanup goal did collect
    @test ld.tmp_top == 0
end
