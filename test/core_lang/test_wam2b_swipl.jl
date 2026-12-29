# ORIGINAL: WAM2's gate (pl-wam.c PL_can_yield print_unhandled_exception, pl-setup.c PL_sigaction emptyStack gcPolicy, pl-trace.c enlargeMinFreeStacks
# pl_spy pl_nospy) against swipl 10.1.20.
# test/core_lang/test_wam2_swipl.jl — the small functions of pl-wam.c, pl-setup.c and pl-trace.c WAM2 adds.
#   * PL_can_yield: true while the innermost open query was opened with `PL_Q_ALLOW_YIELD` (swipl's `'$can_yield'` answers `no` at its
#     toplevel, queried on the pin, swipl 10.1.20: the toplevel's query has no such flag).
#   * print_unhandled_exception: a ball is printed unless it is an unwind its query handles (`unwind(abort)`; thread_exit with `PL_Q_EXCEPT_THREAD_EXIT`;
#     halt with `PL_Q_EXCEPT_HALT` or while `gd.halt_cleaning != CLN_NORMAL`). The unbooted database has no print_message/2, so the message
#     is collected on `ld.messages` (printMessage's fallback, `_qlf_pl_write!`).
#   * PL_sigaction: the C copied row by row (EINVAL, the free user slot, old, the THROW/predicate/cfunction cases, deactivation); no swipl twin
#     (a C API function; `on_signal/3` is the Prolog face, tested in the signal files).
#   * emptyStack, gcPolicy, enlargeMinFreeStacks: direct value rows, the upstream slip of enlargeMinFreeStacks (the trail test compares `l`,
#     assigns `t`) pinned.
#   * `$spy/1` and `$nospy/1` (pl_spy, pl_nospy, in the foreigns table): swipl 10.1.20 prints `spy(p)` and `nospy(p)` (severity
#     informational) once each, a second `$spy(p)` and a second `$nospy(p)` are silent, `$nospy(q)` of an unknown predicate raises
#     `existence_error(procedure,q)`, `$spy(q)` fails with no exception, and the debug flag is on after `$spy`. All pinned from that run.
# UNVERIFIED on the kernel: gate decides (every pin is swipl's; no row has run on the kernel).
using Test, LogicKernel
# TERM TYPES PER CHUNK: ALL — src/pl-wam.jl, src/pl-setup.jl, src/pl-trace.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

# `wy` and `wp` are facts on the unbooted database: a query needs a defined procedure, `wp` is the spy point
_w_db()::_RDB = _rdb_unbooted(((_rs("wy"), nothing), (_rs("wp"), nothing)))

"A term reference holding `t`."
function _w_ref(ld::LK.PL_local_data{_R}, t::_R)::Int
    r = LK.PL_new_term_ref(ld)
    LK.putSlotValue!(ld, r + 1, t, LK.PutVarMap())      # term reference `r` is slot `r + 1`
    return r
end

"Open the query `wy` with `flags` (the caller holds a foreign frame): its qid."
function _w_open(db::_RDB, flags::UInt32)::Int
    dummy = LK.PL_new_term_ref(db.ld)
    return LK.PL_open_query(db.gd, db.ld, nothing, flags, _rproc(db, _rs("wy")), dummy)
end

function _w_close(db::_RDB, qid::Int)::Nothing
    LK.PL_close_query(db.ld, qid)
    return nothing
end

const _W_CAN = LK.PL_Q_NORMAL | LK.PL_Q_ALLOW_YIELD
const _W_UNWINDBALL = _rf("unwind", _rs("abort"))
const _W_EXIT = _rf("unwind", _rf("thread_exit", _rs("x")))
const _W_HALT = _rf("unwind", _rf("halt", _rg(0)))
const _W_ERROR = _rf("error", _rs("foo"), _rv(1))

@testset "PL_can_yield: the innermost open query's PL_Q_ALLOW_YIELD (swipl: '\$can_yield' is no at the toplevel)" begin
    db = _w_db()
    ld = db.ld
    @test !LK.PL_can_yield(ld)                                   # no query: HAS_LD && LD->query is false
    fid = LK.PL_open_foreign_frame(ld)
    q1 = _w_open(db, _W_CAN)
    @test LK.PL_can_yield(ld)
    fid2 = LK.PL_open_foreign_frame(ld)                          # a foreign predicate called by q1 holds a frame above its environment (PL_open_query: assert(fli_context > environment_frame))
    q2 = _w_open(db, LK.PL_Q_NORMAL)                             # a query without the flag inside one with it: the innermost counts
    @test !LK.PL_can_yield(ld)
    _w_close(db, q2)
    LK.PL_discard_foreign_frame(ld, fid2)
    @test LK.PL_can_yield(ld)
    _w_close(db, q1)
    @test !LK.PL_can_yield(ld)                                   # closed: no query again
    q3 = _w_open(db, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS)
    @test !LK.PL_can_yield(ld)                                   # other flags only
    _w_close(db, q3)
    LK.PL_discard_foreign_frame(ld, fid)
end

"`print_unhandled_exception` of `ball` under a query opened with `flags` (optionally below a parent opened with `pflags`): (result, messages added)."
function _w_pue(
    ball::_R, flags::UInt32; pflags::Union{Nothing, UInt32}=nothing,
    cleaning::Int=LK.CLN_NORMAL, qid0::Bool=false
)::Tuple{Bool, Int}
    db = _w_db()
    ld = db.ld
    db.gd.halt_cleaning = cleaning
    fid = LK.PL_open_foreign_frame(ld)
    ex = _w_ref(ld, ball)                                            # the ball's reference lives in the caller's frame, below every query
    qp = pflags === nothing ? 0 : _w_open(db, pflags)
    fid2 = qp == 0 ? nothing : LK.PL_open_foreign_frame(ld)          # the parent's foreign predicate opens the inner query inside its own frame
    q = _w_open(db, flags)
    n0 = length(ld.messages)
    rc = LK.print_unhandled_exception(ld, qid0 ? 0 : q, ex)
    added = length(ld.messages) - n0
    _w_close(db, q)
    fid2 === nothing || LK.PL_discard_foreign_frame(ld, fid2)
    qp != 0 && _w_close(db, qp)
    LK.PL_discard_foreign_frame(ld, fid)
    return (rc, added)
end

@testset "print_unhandled_exception: printed unless the query handles the unwind" begin
    # unwind(abort) is never printed
    @test _w_pue(_W_UNWINDBALL, LK.PL_Q_NORMAL) == (false, 0)
    @test _w_pue(_W_UNWINDBALL, LK.PL_Q_NORMAL | LK.PL_Q_EXCEPT_HALT) == (false, 0)
    # thread_exit: printed without PL_Q_EXCEPT_THREAD_EXIT, not with it (the flag of a parent query counts)
    rc, added = _w_pue(_W_EXIT, LK.PL_Q_NORMAL)
    @test rc && added > 0
    @test _w_pue(_W_EXIT, LK.PL_Q_NORMAL | LK.PL_Q_EXCEPT_THREAD_EXIT) == (false, 0)
    @test _w_pue(_W_EXIT, LK.PL_Q_NORMAL; pflags=LK.PL_Q_EXCEPT_THREAD_EXIT) == (false, 0)
    @test _w_pue(_W_EXIT, LK.PL_Q_NORMAL | LK.PL_Q_EXCEPT_HALT)[1]    # the halt flag does not handle thread_exit
    # halt: printed without PL_Q_EXCEPT_HALT, not with it, not while the halt clean-up runs
    rc, added = _w_pue(_W_HALT, LK.PL_Q_NORMAL)
    @test rc && added > 0
    @test _w_pue(_W_HALT, LK.PL_Q_NORMAL | LK.PL_Q_EXCEPT_HALT) == (false, 0)
    @test _w_pue(_W_HALT, LK.PL_Q_NORMAL; pflags=LK.PL_Q_EXCEPT_HALT) == (false, 0)
    @test _w_pue(
        _W_HALT, LK.PL_Q_NORMAL; qid0=true, pflags=LK.PL_Q_EXCEPT_HALT
    ) == (false, 0)
    @test _w_pue(_W_HALT, LK.PL_Q_NORMAL; cleaning=LK.CLN_PROLOG) == (false, 0)
    @test _w_pue(_W_HALT, LK.PL_Q_NORMAL; cleaning=LK.CLN_IO) == (false, 0)
    @test _w_pue(_W_HALT, LK.PL_Q_NORMAL | LK.PL_Q_EXCEPT_THREAD_EXIT)[1]   # the thread_exit flag does not handle halt
    # the cleaning state does not hide other balls
    @test _w_pue(_W_ERROR, LK.PL_Q_NORMAL; cleaning=LK.CLN_PROLOG)[1]
    @test _w_pue(_W_EXIT, LK.PL_Q_NORMAL; cleaning=LK.CLN_PROLOG)[1]
    # an ordinary error, a plain atom and an unknown unwind are printed
    for ball in (_W_ERROR, _rs("plainball"), _rf("unwind", _rs("foo")))
        rc, added = _w_pue(
            ball, LK.PL_Q_NORMAL | LK.PL_Q_EXCEPT_HALT | LK.PL_Q_EXCEPT_THREAD_EXIT
        )
        @test rc && added > 0
    end
    # the message is unhandled_exception(Ball)
    let db = _w_db(), ld = db.ld
        fid = LK.PL_open_foreign_frame(ld)
        ex = _w_ref(ld, _W_ERROR)
        q = _w_open(db, LK.PL_Q_NORMAL)
        @test LK.print_unhandled_exception(ld, q, ex)
        texts = [_rcanonical(m[2]) for m in ld.messages]
        @test "unhandled_exception(error(foo,_))" in texts
        @test all(m -> m[1] == :error, ld.messages)
        _w_close(db, q)
        LK.PL_discard_foreign_frame(ld, fid)
    end
end

# the handler table of a fresh database and a procedure to use as a Prolog handler
function _w_sig()
    db = _w_db()
    return (db, db.gd.signals_handlers, _rproc(db, _rs("wp")))
end

_w_act(cf::Int, pred, flags::Int) = LK.pl_sigaction_t{_R}(cf, pred, flags)

@testset "PL_sigaction: EINVAL, the free user slot, old, the activation cases, deactivation" begin
    @test LK.SIG_USER_OFFSET == LK.SIG_PROLOG_OFFSET + 8 == 40
    # an invalid signal is EINVAL (-1), old is left alone, act is not applied
    let (db, h, pr) = _w_sig()
        old = _w_act(7, nothing, 9)
        for bad in (-1, 65, 1000)
            Libc.errno(0)
            @test (LK.PL_sigaction(h, bad, _w_act(0, pr, 0), old), Libc.errno()) ==
                (-1, Libc.EINVAL)
        end
        @test (old.sa_cfunction, old.sa_predicate, old.sa_flags) == (7, nothing, 9)
        @test all(sh -> sh.predicate === nothing, h)
        # sig 0 and 64: 0 is the search, 64 is the highest valid signal
        @test LK.PL_sigaction(h, 64, nothing, nothing) == 64
    end
    # sig 0 takes the first free slot from SIG_USER_OFFSET; an activated slot is not free any more
    let (db, h, pr) = _w_sig()
        @test LK.PL_sigaction(h, 0, nothing, nothing) == 40          # a query only: the slot stays free
        @test LK.PL_sigaction(h, 0, _w_act(0, pr, 0), nothing) == 40
        @test LK.PL_sigaction(h, 0, _w_act(0, pr, 0), nothing) == 41
        @test LK.PL_sigaction(h, 0, _w_act(0, pr, 0), nothing) == 42
        @test h[LK.SIGNAL_INDEX(40)].predicate === pr
        @test h[LK.SIGNAL_INDEX(41)].predicate === pr
        # the slots below SIG_USER_OFFSET are not searched (all eight are the kernel's own signals since SIG_TRACE_GC)
        @test all(s -> h[LK.SIGNAL_INDEX(s)].predicate === nothing, 32:39)
    end
    # a full user range: -2 (upstream's EBUSY test cannot hold; DIVERGES in the marker)
    let (db, h, pr) = _w_sig()
        for s in 40:64
            @test LK.PL_sigaction(h, s, _w_act(0, pr, 0), nothing) == s
        end
        Libc.errno(0)
        @test (LK.PL_sigaction(h, 0, _w_act(0, pr, 0), nothing), Libc.errno()) ==
            (-2, Int(Libc.EBUSY))
        h[LK.SIGNAL_INDEX(64)].flags = 0                             # the last slot free again: the search ends ON it
        @test LK.PL_sigaction(h, 0, nothing, nothing) == 64
    end
    # old reports handler, predicate and flags; a Prolog handler with PLSIG_SYNC
    let (db, h, pr) = _w_sig()
        old = _w_act(7, pr, 9)
        @test LK.PL_sigaction(h, 50, _w_act(0, pr, LK.PLSIG_SYNC), old) == 50
        @test (old.sa_cfunction, old.sa_predicate, old.sa_flags) == (0, nothing, 0)   # old is the state BEFORE
        sh = h[LK.SIGNAL_INDEX(50)]
        @test sh.predicate === pr && sh.handler == 0
        @test sh.flags == LK.PLSIG_PREPARED | LK.PLSIG_SYNC
        old2 = _w_act(0, nothing, 0)
        @test LK.PL_sigaction(h, 50, nothing, old2) == 50
        @test old2.sa_predicate === pr
        @test old2.sa_cfunction == 0
        @test old2.sa_flags == LK.PLSIG_PREPARED | LK.PLSIG_SYNC
        # the other slots are untouched
        @test h[LK.SIGNAL_INDEX(40)].flags == 0
        @test h[LK.SIGNAL_INDEX(51)].flags == 0
    end
    # PLSIG_THROW: alone it is active (flags THROW, no predicate); with a predicate or a cfunction it is EINVAL and nothing changes
    let (db, h, pr) = _w_sig()
        @test LK.PL_sigaction(h, 45, _w_act(0, nothing, LK.PLSIG_THROW), nothing) == 45
        sh = h[LK.SIGNAL_INDEX(45)]
        @test sh.flags == LK.PLSIG_PREPARED | LK.PLSIG_THROW
        @test sh.predicate === nothing && sh.handler == 0
        Libc.errno(0)
        @test (
            LK.PL_sigaction(h, 45, _w_act(0, pr, LK.PLSIG_THROW), nothing), Libc.errno()
        ) == (-1, Libc.EINVAL)
        @test LK.PL_sigaction(h, 45, _w_act(3, nothing, LK.PLSIG_THROW), nothing) == -1
        @test sh.flags == LK.PLSIG_PREPARED | LK.PLSIG_THROW && sh.predicate === nothing
        # a predicate with a cfunction is EINVAL too; so is a predicate with THROW on a free slot
        @test LK.PL_sigaction(h, 46, _w_act(3, pr, 0), nothing) == -1
        @test h[LK.SIGNAL_INDEX(46)].flags == 0 && h[LK.SIGNAL_INDEX(46)].handler == 0
        @test LK.PL_sigaction(h, 46, _w_act(0, pr, LK.PLSIG_THROW), nothing) == -1
        @test h[LK.SIGNAL_INDEX(46)].predicate === nothing
    end
    # a cfunction (handler token): active on a free slot, recorded with the user flags
    let (db, h, pr) = _w_sig()
        hup = _w_act(LK.SIGH_HUP, nothing, LK.PLSIG_SYNC)
        @test LK.PL_sigaction(h, 47, hup, nothing) == 47
        sh = h[LK.SIGNAL_INDEX(47)]
        @test sh.handler == LK.SIGH_HUP && sh.predicate === nothing
        @test sh.flags == LK.PLSIG_PREPARED | LK.PLSIG_SYNC
        # a prepared signal whose saved handler IS the cfunction: the action is not active, the signal is unprepared
        sh.saved_handler = LK.SIGH_HUP
        @test LK.PL_sigaction(h, 47, hup, nothing) == 47
        @test sh.handler == LK.SIGH_NONE && sh.predicate === nothing && sh.flags == 0
        @test sh.saved_handler == LK.SIGH_NONE                       # unprepareSignal! reset it
        # a free (unprepared) signal with saved handler == cfunction: active (isoff PLSIG_PREPARED)
        sh.saved_handler = LK.SIGH_HUP
        @test LK.PL_sigaction(h, 47, _w_act(LK.SIGH_HUP, nothing, 0), nothing) == 47
        @test sh.handler == LK.SIGH_HUP && sh.flags == LK.PLSIG_PREPARED
        # a prepared signal and a cfunction different from the saved handler: active, the handler changes
        sh.saved_handler = LK.SIGH_HUP
        @test LK.PL_sigaction(h, 47, _w_act(LK.SIGH_ALERT, nothing, 0), nothing) == 47
        @test sh.handler == LK.SIGH_ALERT
    end
    # deactivation: an empty action unprepares the signal and forgets handler, predicate and flags
    let (db, h, pr) = _w_sig()
        both = _w_act(0, pr, LK.PLSIG_SYNC | LK.PLSIG_NOFRAME)
        @test LK.PL_sigaction(h, 48, both, nothing) == 48
        sh = h[LK.SIGNAL_INDEX(48)]
        @test sh.flags == LK.PLSIG_PREPARED | LK.PLSIG_SYNC | LK.PLSIG_NOFRAME
        old = _w_act(0, nothing, 0)
        @test LK.PL_sigaction(h, 48, _w_act(0, nothing, LK.PLSIG_SYNC), old) == 48
        @test old.sa_predicate === pr                                # old is the state before the deactivation
        @test sh.handler == 0 && sh.predicate === nothing && sh.flags == 0
        # now the slot is free for the search again
        @test LK.PL_sigaction(h, 0, nothing, nothing) == 40
    end
    # act === old: old is filled from the table, act (the same record) is then ignored
    let (db, h, pr) = _w_sig()
        @test LK.PL_sigaction(h, 49, _w_act(0, pr, 0), nothing) == 49
        both = _w_act(0, nothing, 0)
        @test LK.PL_sigaction(h, 49, both, both) == 49
        @test both.sa_predicate === pr && both.sa_flags == LK.PLSIG_PREPARED
        @test h[LK.SIGNAL_INDEX(49)].predicate === pr                # not deactivated
        @test h[LK.SIGNAL_INDEX(49)].flags == LK.PLSIG_PREPARED
        # a prepared cfunction that is the saved handler too: as an action of its own it would deactivate the signal (see 47 above)
        @test LK.PL_sigaction(h, 51, _w_act(LK.SIGH_HUP, nothing, 0), nothing) == 51
        sh = h[LK.SIGNAL_INDEX(51)]
        sh.saved_handler = LK.SIGH_HUP
        both = _w_act(0, nothing, 0)
        @test LK.PL_sigaction(h, 51, both, both) == 51
        @test sh.handler == LK.SIGH_HUP && sh.flags == LK.PLSIG_PREPARED
    end
    # an action replacing an active one keeps no stale user flags
    let (db, h, pr) = _w_sig()
        @test LK.PL_sigaction(h, 52, _w_act(0, pr, LK.PLSIG_SYNC), nothing) == 52
        @test LK.PL_sigaction(h, 52, _w_act(0, pr, LK.PLSIG_NOFRAME), nothing) == 52
        @test h[LK.SIGNAL_INDEX(52)].flags == LK.PLSIG_PREPARED | LK.PLSIG_NOFRAME
    end
end

@testset "emptyStack and gcPolicy: the policy record of a stack" begin
    p = LK.gc_stack_policy(7, 11, 2, true, 3, 400)
    @test LK.emptyStack(p) === nothing
    @test p.gced_size == 0
    @test (p.small, p.factor, p.gc, p.policy, p.min_free) == (11, 2, true, 3, 400)    # nothing else is touched

    db = _w_db()
    ld = db.ld
    for (s, name) in ((ld.gc.global_policy, "global"), (ld.gc.trail_policy, "trail"))
        @test LK.gcPolicy(ld, s, 5) === nothing
        @test (s.gc, s.small, s.factor, s.policy) == (true, LK.SMALLSTACK, 3, 5)
        LK.gcPolicy(ld, s, 0)
        @test s.policy == 0 && s.gc
    end
    # the local stack (and any record that is not the global or the trail one) is not collected: no policy is kept
    loc = ld.gc.local_policy
    loc.small, loc.factor, loc.policy = 9, 9, 9
    LK.gcPolicy(ld, loc, 5)
    @test (loc.gc, loc.small, loc.factor, loc.policy) == (false, 0, 0, 0)
    other = LK.gc_stack_policy(true)                                  # a record that is none of the engine's: identity decides
    LK.gcPolicy(ld, other, 4)
    @test (other.gc, other.small, other.factor, other.policy) == (false, 0, 0, 0)
end

@testset "enlargeMinFreeStacks: bytes in, words stored, raise only; the trail slip of upstream" begin
    w = sizeof(LK.word)
    db = _w_db()
    ld = db.ld
    mf = (
        ld.gc.local_policy, ld.gc.global_policy, ld.gc.trail_policy, ld.gc.argument_policy
    )
    mf[1].min_free, mf[2].min_free, mf[3].min_free = 10, 20, 30
    @test LK.enlargeMinFreeStacks(ld, 100 * w, 200 * w, 300 * w) == LK.BOOLEX_TRUE
    @test (mf[1].min_free, mf[2].min_free, mf[3].min_free) == (100, 200, 300)
    # never lowered
    @test LK.enlargeMinFreeStacks(ld, 1 * w, 2 * w, 3 * w) == LK.BOOLEX_TRUE
    @test (mf[1].min_free, mf[2].min_free, mf[3].min_free) == (100, 200, 300)
    # a size that is no multiple of the word: the division truncates
    mf[1].min_free, mf[2].min_free, mf[3].min_free = 0, 0, 0
    LK.enlargeMinFreeStacks(ld, 5 * w + 3, 6 * w + 7, 7 * w + 1)
    @test (mf[1].min_free, mf[2].min_free, mf[3].min_free) == (5, 6, 7)
    # the slip: the trail's test compares with l (the local size) but assigns t
    mf[1].min_free, mf[2].min_free, mf[3].min_free = 0, 0, 60        # trail 60 >= l (50): untouched although < t (300)
    LK.enlargeMinFreeStacks(ld, 50 * w, 0, 300 * w)
    @test mf[3].min_free == 60
    mf[3].min_free = 40                                              # trail 40 < l (50): assigned t, not l
    LK.enlargeMinFreeStacks(ld, 50 * w, 0, 300 * w)
    @test mf[3].min_free == 300
    # the argument stack's record is not touched
    a0 = mf[4].min_free
    LK.enlargeMinFreeStacks(ld, 1000 * w, 1000 * w, 1000 * w)
    @test mf[4].min_free == a0
end

"The messages of `ld` that read `text` (canonical)."
_w_count(ld::LK.PL_local_data{_R}, text::String)::Int =
    count(m -> _rcanonical(m[2]) == text, ld.messages)

@testset "\$spy/1 and \$nospy/1: swipl 10.1.20 prints spy(p) and nospy(p) once, errors for an unknown nospy" begin
    db = _w_db()
    ld = db.ld
    proc = _rproc(db, _rs("wp"))
    def = proc.definition
    @test (def.flags & LK.SPY_ME) == 0
    fid = LK.PL_open_foreign_frame(ld)
    wp = _w_ref(ld, _rs("wp"))
    wq = _w_ref(ld, _rs("wq"))

    @test LK.pl_spy(ld, wp) == LK.FTRUE
    @test (def.flags & LK.SPY_ME) != 0
    @test ld.debugstatus_debugging                                   # debug flag true after $spy (swipl: true)
    @test _w_count(ld, "spy(wp)") == 1
    @test LK.pl_spy(ld, wp) == LK.FTRUE                              # a second spy is silent (swipl: one message)
    @test _w_count(ld, "spy(wp)") == 1
    @test (def.flags & LK.SPY_ME) != 0

    @test LK.pl_nospy(ld, wp) == LK.FTRUE
    @test (def.flags & LK.SPY_ME) == 0
    @test _w_count(ld, "nospy(wp)") == 1
    @test LK.pl_nospy(ld, wp) == LK.FTRUE                            # a second nospy is silent
    @test _w_count(ld, "nospy(wp)") == 1
    @test all(m -> m[1] == :error, ld.messages)                      # the unbooted fallback collects every message as :error

    # an unknown predicate: spy fails and raises nothing; nospy raises existence_error(procedure,wq) (swipl: error(existence_error(procedure,q),_))
    n0 = length(ld.messages)
    @test LK.pl_spy(ld, wq) == LK.FFALSE
    @test ld.exception_term == 0
    @test length(ld.messages) == n0
    @test LK.pl_nospy(ld, wq) == LK.FFALSE
    @test ld.exception_term != 0
    @test startswith(
        _rcanonical(lk_answer(ld, LK.PL_exception(ld, 0))),
        "error(existence_error(procedure,wq),"
    )
    LK.PL_clear_exception(ld)
    @test _w_count(ld, "spy(wq)") == 0 && _w_count(ld, "nospy(wq)") == 0
    LK.PL_discard_foreign_frame(ld, fid)
end
