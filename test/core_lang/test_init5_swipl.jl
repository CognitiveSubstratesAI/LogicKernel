# ORIGINAL: INIT5's gate: the signal functions of pl-setup.c (swipl-devel 18168e629eab) in src/pl-setup.jl
# test/core_lang/test_init5_swipl.jl — is_fatal_signal, abort_handler, halt_handler, hupHandler, terminate_handler, cgc_handler,
# terminate_on_signal!, initTerminationSignals!, cleanupSignals!, resetSignals! (LEFTROWS4's definition).
#   * Every function is a `static` C function (or takes no Prolog-visible arguments): swipl cannot be asked, so each expected value is
#     HAND-WRITTEN from the C source at the pin (src/pl-setup.c: is_fatal_signal 460-483, hupHandler 717-724, terminate_handler 727-759,
#     terminate_on_signal 761-764, initTerminationSignals 766-778, cgc_handler 843-848, abort_handler 851-856, halt_handler 858-868,
#     cleanupSignals 945-951, resetSignals 954-961). The balls (`unwind(abort)`, `unwind(halt(5))`) are the ones the oracle rows of
#     test/core_lang/test_halt_swipl.jl pin to swipl 10.1.19.
#   * The signal numbers are Linux's (SIGHUP 1, SIGQUIT 3, SIGILL 4, SIGBUS 7, SIGFPE 8, the invalid memory reference 11, SIGTERM 15, SIGABRT 6, SIGSYS 31).
#   * Every halt is recorded, never carried out (`gd.halt_exit = false`): `gd.halt_exited` holds the raw status of each.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "rules_common.jl"))

# a fresh database whose halts are recorded, never carried out
function _i5_db()::_RDB
    db = _RDB()
    db.gd.halt_exit = false
    return db
end

# an exit hook is a C function `int (*)(int, void *)`; it logs the status it is called with
const _I5_SEEN = Int[]
function _i5_hook(st::Cint, arg::Ptr{Cvoid})::Cint
    push!(_I5_SEEN, Int(st))
    return Cint(0)
end
_i5_vp(n::Integer) = Ptr{Cvoid}(UInt(n))

# the pending exception of `ld` as `write_canonical/1` writes it, "" where there is none
function _i5_ball(ld::LK.PL_local_data{_R})::String
    ex = LK.PL_exception(ld, 0)
    return ex == 0 ? "" : _rcanonical(lk_answer(ld, ex))
end

# how many entries of the handler table are in a state other than "no handler, no flags"
_i5_touched(h) = count(sh -> sh.handler != LK.SIGH_NONE || sh.flags != 0, h)

@testset "is_fatal_signal (pl-setup.c)" begin
    for sig in (4, 7, 8, 11, 31)                    # ILL, BUS, FPE, SEGV, SYS
        @test LK.is_fatal_signal(sig)
    end
    for sig in (0, 1, 2, 3, 5, 6, 9, 10, 12, 13, 14, 15, 17, 30, 32, 64, -1)
        @test !LK.is_fatal_signal(sig)
    end
    @test count(LK.is_fatal_signal, 0:64) == 5      # no other number in the signal range
end

@testset "abort_handler and halt_handler (pl-setup.c)" begin
    db = _i5_db()
    gd, ld = db.gd, db.ld
    @test _i5_ball(ld) == ""                        # non-vacuity: nothing is pending
    @test LK.abort_handler(ld, 15) === nothing
    @test _i5_ball(ld) == "unwind(abort)"
    db = _i5_db()
    gd, ld = db.gd, db.ld
    gd.halt_status = 65536 + 5                      # code 5 and a flag above 16 bits
    @test _i5_ball(ld) == ""
    @test LK.halt_handler(gd, ld, 15) === nothing
    @test _i5_ball(ld) == "unwind(halt(5))"         # Status & PL_CLEANUP_STATUS_MASK
    db = _i5_db()
    gd, ld = db.gd, db.ld
    gd.halt_status = 3
    @test LK.halt_handler(gd, ld, 15) === nothing
    @test _i5_ball(ld) == "unwind(halt(3))"         # the status in progress, not a constant
end

@testset "hupHandler (pl-setup.c)" begin
    db = _i5_db()
    gd, ld = db.gd, db.ld
    empty!(gd.halt_exited)
    @test LK.hupHandler(gd, ld, 1) === nothing      # PL_halt(128+sig)
    @test [raw & 0xffff for raw in gd.halt_exited] == [129]
    db = _i5_db()
    gd, ld = db.gd, db.ld
    empty!(gd.halt_exited)
    LK.hupHandler(gd, ld, 15)                       # the status follows the signal
    @test [raw & 0xffff for raw in gd.halt_exited] == [143]
end

@testset "terminate_handler (pl-setup.c)" begin
    f = @cfunction(_i5_hook, Cint, (Cint, Ptr{Cvoid}))
    @test f != C_NULL
    db = _i5_db()
    gd, ld = db.gd, db.ld
    empty!(gd.halt_exited)
    empty!(_I5_SEEN)
    @test isempty(gd.os_exit_hooks)
    LK.PL_exit_hook(gd, f, _i5_vp(1))
    @test length(gd.os_exit_hooks) == 1             # non-vacuity: a hook is registered
    @test LK.terminate_handler(gd, ld, 15) === nothing
    @test _I5_SEEN == [143]                         # the hook ran with 128+SIGTERM
    @test gd.halt_exited == [143]                   # kill(getpid(), sig): the seam
    @test isempty(gd.os_exit_hooks)                 # run_on_halt empties the list
    # SIGQUIT 3 -> 131; the hook list is empty now, so only the kill is recorded
    empty!(_I5_SEEN)
    @test LK.terminate_handler(gd, ld, 3) === nothing
    @test isempty(_I5_SEEN)
    @test gd.halt_exited == [143, 131]
    # SIGABRT 6 -> 134 with a hook registered again
    LK.PL_exit_hook(gd, f, _i5_vp(2))
    LK.terminate_handler(gd, ld, 6)
    @test _I5_SEEN == [134]
    @test gd.halt_exited == [143, 131, 134]
end

@testset "cgc_handler (pl-setup.c)" begin
    db = _i5_db()
    gd, ld = db.gd, db.ld
    d = mktempdir()
    f = joinpath(d, "init5_cgc.pl")
    write(f, ":- assertz(c5(1)), assertz(c5(2)), retract(c5(1)), assertz(c5b(1)).\n")
    st, _ = LK.load_file!(gd, ld, f)
    @test st === :ok
    pr = _rproc(db, _rf("c5", _rg(1)))
    @test pr !== nothing
    cl = pr.definition.impl_clauses
    @test cl.erased_clauses == 1                    # non-vacuity: c5(1) is erased
    @test cl.number_of_clauses == 1
    @test LK.cgc_handler(gd, ld, LK.SIG_CLAUSE_GC) === nothing
    @test cl.erased_clauses == 0                    # reclaimed (pl_garbage_collect_clauses)
    @test cl.number_of_clauses == 1                 # c5(2) stays
end

@testset "terminate_on_signal! and initTerminationSignals! (pl-setup.c)" begin
    mk() = [LK.sig_handler{_R}() for _ in 1:LK.NUM_SIGNALS]
    h = mk()
    @test _i5_touched(h) == 0
    @test LK.terminate_on_signal!(h, 10) === nothing
    sh = h[LK.SIGNAL_INDEX(10)]
    @test sh.handler == LK.SIGH_TERMINATE
    @test sh.flags == LK.PLSIG_PREPARED
    @test sh.predicate === nothing
    @test _i5_touched(h) == 1                       # no other signal
    h = mk()
    @test LK.initTerminationSignals!(h) === nothing
    for sig in (15, 6, 3)                           # SIGTERM, SIGABRT, SIGQUIT
        sh = h[LK.SIGNAL_INDEX(sig)]
        @test sh.handler == LK.SIGH_TERMINATE
        @test sh.flags == LK.PLSIG_PREPARED
    end
    @test _i5_touched(h) == 3
    @test h[LK.SIGNAL_INDEX(10)].handler == LK.SIGH_NONE
    @test h[LK.SIGNAL_INDEX(1)].handler == LK.SIGH_NONE
    # initSignals! makes the same call: the table of a new database has the three
    t = LK.initSignals!(_R)
    for sig in (15, 6, 3)
        @test t[LK.SIGNAL_INDEX(sig)].handler == LK.SIGH_TERMINATE
    end
end

@testset "cleanupSignals! and resetSignals (pl-setup.c)" begin
    h = LK.initSignals!(_R)
    @test h[LK.SIGNAL_INDEX(15)].handler == LK.SIGH_TERMINATE   # non-vacuity
    @test h[LK.SIGNAL_INDEX(LK.SIG_GC)].handler == LK.SIGH_GC
    @test h[LK.SIGNAL_INDEX(LK.SIG_PLHALT)].handler == LK.SIGH_HALT
    @test count(((_, s),) -> h[LK.SIGNAL_INDEX(s)].flags != 0, LK.SIGNAMES) > 5
    @test LK.cleanupSignals!(h) === nothing
    for (name, sig) in Iterators.flatten((LK.SIGNAMES, LK.SIGNAMES_VIRTUAL))
        sh = h[LK.SIGNAL_INDEX(sig)]
        @test (name, sh.flags, sh.handler, sh.predicate) == (name, 0, LK.SIGH_NONE, nothing)
    end
    # SIG_TUNE_GC is not in the `signames` table: it keeps its record
    tune = h[LK.SIGNAL_INDEX(LK.SIG_TUNE_GC)]
    @test tune.handler == LK.SIGH_TUNE_GC
    @test tune.flags != 0
    # resetSignals: every pending signal is forgotten
    db = _i5_db()
    ld = db.ld
    @atomic ld.gc.sig_pending = UInt64(0b101)
    @test LK.is_signalled(ld)
    @test LK.resetSignals!(ld) === nothing
    @test (@atomic ld.gc.sig_pending) == UInt64(0)
    @test !LK.is_signalled(ld)
end
