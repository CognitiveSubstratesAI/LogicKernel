# ORIGINAL: INIT18's gate: the OS signal-mask group of pl-setup.c (src/pl-setup.jl), swipl-devel 18168e629eab.
# test/core_lang/test_init18_swipl.jl — SigSet, SigAction, set_sighandler, allSignalMask, listBlocked, blockSignals, unblockSignals, unblockSignal, blockSignal, resetSignalMask.
#   * EXPECTED VALUES: none of these is reachable from a predicate (swipl 10.1.20 cannot be asked), so every value is derived from the C at the pin
#     (src/pl-setup.c: set_sighandler 643, allSignalMask 974, listBlocked 1000 (inside `#if 0`), blockSignals 1022, unblockSignals 1033, unblockSignal 1049,
#     blockSignal 1060, resetSignalMask 1079) and from the man pages of the calls (sigaction(2), pthread_sigmask(3), sigsetops(3), sigpending(2), signal(7)).
#     The mask of the calling thread is read with the test's own `pthread_sigmask` ccall, never through the functions under test. allSignalMask's set is
#     every signal 1..31 but SIGQUIT 3, SIGBUS 7, the memory-fault signal 11, SIGCONT 18, SIGSTOP 19 and SIGPROF 27 (the C's six `sigdelset` calls); the kernel
#     never blocks SIGKILL 9, so 9 is left out of the "now blocked" rows.
#   * SAFETY: the signal of the delivery rows is SIGSTKFLT (16) with the handler SIG_IGN set FIRST: a blocked signal that is ignored stays pending on Linux
#     (kernel `sig_ignored`: "blocked signals are never ignored"), and is dropped when it is unblocked. The process cannot be killed by a failing row.
#     Every row restores the mask it found (`finally`). A `@cfunction` handler is installed and read back, never raised.
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _I18 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _I18_KEEP = [3, 7, 11, 18, 19, 27]
"Signals 1..31 that `allSignalMask` holds: 1..31 without the six `sigdelset` ones."
const _I18_MASKED = [
    1, 2, 4, 5, 6, 8, 9, 10, 12, 13, 14, 15, 16, 17, 20, 21, 22, 23, 24, 25, 26, 28, 29, 30,
    31
]
# SIGSTKFLT and SIGPWR: signals the Julia runtime leaves alone (it blocks SIGUSR1 in every thread for its signal listener and
# handles SIGUSR1 and SIGUSR2 itself), so their mask bit and action are those of a fresh process
const _I18_SIGA = 16
const _I18_SIGB = 30

"The mask of the calling thread, read with the test's own `pthread_sigmask`."
function _i18_mask()
    m = Ref(LK.SigSet())
    rc = ccall(:pthread_sigmask, Cint, (Cint, Ptr{Cvoid}, Ref{LK.SigSet}), 0, C_NULL, m)
    rc == 0 || error("pthread_sigmask failed: $rc")
    return m[]
end
"Set the mask of the calling thread to `s` (SIG_SETMASK), with the test's own call."
function _i18_setmask(s::LK.SigSet)
    return ccall(
        :pthread_sigmask, Cint, (Cint, Ref{LK.SigSet}, Ptr{Cvoid}), 2, Ref(s), C_NULL
    )
end
"Whether `sig` is in `s`, by the test's own `sigismember`."
_i18_in(s::LK.SigSet, sig) = ccall(:sigismember, Cint, (Ref{LK.SigSet}, Cint), s, sig) == 1
"The signals 1..64 (but the two glibc-internal 32 and 33) in `s`."
_i18_members(s::LK.SigSet) = [i for i in vcat(1:31, 34:64) if _i18_in(s, i)]
"The signals pending for the calling thread (`sigpending`)."
function _i18_pending()
    m = Ref(LK.SigSet())
    rc = ccall(:sigpending, Cint, (Ref{LK.SigSet},), m)
    rc == 0 || error("sigpending failed: $rc")
    return m[]
end
"The handler of `sig`, by a `sigaction` query of the test's own (a NULL new action)."
function _i18_handler(sig)
    o = Ref(LK.SigAction())
    rc = ccall(:sigaction, Cint, (Cint, Ptr{Cvoid}, Ref{LK.SigAction}), sig, C_NULL, o)
    rc == 0 || error("sigaction query failed: $rc")
    return o[].handler
end
_i18_raise(sig) = ccall(:raise, Cint, (Cint,), sig)
"Throw unless `sig` is ignored: raised under the default action it ends the test process before any test has failed."
function _i18_need_ignored(sig)
    h = _i18_handler(sig)
    h === Ptr{Cvoid}(1) || error("signal $sig is not ignored (handler $h): not raised")
    return nothing
end
"A C-callable handler that does nothing (installed, never raised)."
_i18_noop(sig::Cint)::Nothing = nothing

"Run `f` with the mask the thread had restored afterwards, and SIGSTKFLT's handler restored to the default."
function _i18_guard(f)
    orig = _i18_mask()
    h = _i18_handler(_I18_SIGA)
    try
        f(orig)
    finally
        _i18_setmask(orig)
        LK.set_sighandler(_I18_SIGA, h)
    end
end

@testset "INIT18 pl-setup.c signal-mask group" begin
    @testset "SigSet, SigAction, constants" begin
        # glibc: sigset_t 1024 bits = 128 bytes; struct sigaction: handler 0, mask 8, flags 136, restorer 144, size 152
        @test sizeof(LK.SigSet) == 128
        @test sizeof(LK.SigAction) == 152
        @test fieldoffset(LK.SigAction, 1) == 0
        @test fieldoffset(LK.SigAction, 2) == 8
        @test fieldoffset(LK.SigAction, 3) == 136
        @test fieldoffset(LK.SigAction, 4) == 144
        @test all(==(UInt64(0)), LK.SigSet().bits)
        a = LK.SigAction()
        @test a.handler === Ptr{Cvoid}(0) && a.flags == 0 && a.restorer === Ptr{Cvoid}(0)
        @test a.mask == LK.SigSet()
        @test LK.SIG_DFL === Ptr{Cvoid}(0)
        @test LK.SIG_IGN === Ptr{Cvoid}(1)
        @test (LK.SIG_BLOCK, LK.SIG_UNBLOCK, LK.SIG_SETMASK) === (Cint(0), Cint(1), Cint(2))
        @test (
            LK.SIGQUIT, LK.SIGBUS, LK.SIG_MEMFAULT, LK.SIGCONT, LK.SIGSTOP, LK.SIGPROF
        ) ===
            (3, 7, 11, 18, 19, 27)
        @test _I18_KEEP ==
            [LK.SIGQUIT, LK.SIGBUS, LK.SIG_MEMFAULT, LK.SIGCONT, LK.SIGSTOP, LK.SIGPROF]
        @test sort(vcat(_I18_MASKED, _I18_KEEP)) == collect(1:31)
        # the libc wrappers: the empty set has no member; adding and deleting one signal is seen by sigismember
        s = Ref(LK.SigSet())
        @test LK._c_sigemptyset(s) == 0
        @test LK._c_sigismember(s, 5) == 0
        @test LK._c_sigaddset(s, 5) == 0
        @test LK._c_sigismember(s, 5) == 1 && LK._c_sigismember(s, 6) == 0
        @test LK._c_sigdelset(s, 5) == 0
        @test LK._c_sigismember(s, 5) == 0
        @test LK._c_sigfillset(s) == 0
        @test LK._c_sigismember(s, 5) == 1
        @test LK._c_sigaddset(s, 0) == -1               # an invalid signal number: EINVAL
    end

    @testset "allSignalMask" begin
        set = Ref(LK.SigSet())
        @test LK.allSignalMask(set) === nothing
        @test filter(<(32), _i18_members(set[])) == _I18_MASKED
        # the real-time signals 34..64 are all in
        @test filter(>(33), _i18_members(set[])) == collect(34:64)
        for k in _I18_KEEP
            @test !_i18_in(set[], k)
        end
        # the result overwrites what the argument held, and a second call gives the same set (the C's memo)
        set2 = Ref(LK.SigSet(ntuple(_ -> typemax(UInt64), 16)))
        LK.allSignalMask(set2)
        @test set2[] == set[]
        LK.allSignalMask(set2)
        @test set2[] == set[]
    end

    @testset "blockSignals, unblockSignals" begin
        _i18_guard() do orig
            # SIGPROF (27) is not in allSignalMask: blocked beforehand, it must stay blocked through block (an OR, not SETMASK)
            # and through unblock-all (UNBLOCK of allSignalMask, not SETMASK)
            LK.blockSignal(LK.SIGPROF)
            base = _i18_mask()
            @test _i18_in(base, LK.SIGPROF) && !_i18_in(orig, LK.SIGPROF)
            old = Ref(LK.SigSet(ntuple(_ -> typemax(UInt64), 16)))
            @test LK.blockSignals(old) === nothing
            # the kernel writes only its own 8 bytes of the 128-byte sigset_t (sigprocmask(2)): compare the members
            @test _i18_members(old[]) == _i18_members(base)   # sigprocmask(SIG_BLOCK, &set, old) fills `old`
            now = _i18_mask()
            for i in vcat(1:8, 10:31)
                @test _i18_in(now, i) == (i in _I18_MASKED || _i18_in(base, i))
            end
            @test !_i18_in(now, 9)                       # the kernel never blocks SIGKILL
            @test _i18_in(now, LK.SIGPROF)
            for i in 34:64
                @test _i18_in(now, i)
            end
            # `old` restores the mask
            @test LK.unblockSignals(old) === nothing
            @test _i18_mask() == base
            # a NULL `old`: block without keeping the old mask; unblock everything of allSignalMask
            @test LK.blockSignals(nothing) === nothing
            @test _i18_in(_i18_mask(), _I18_SIGA)
            @test _i18_in(_i18_mask(), LK.SIGPROF)
            @test LK.unblockSignals(nothing) === nothing
            after = _i18_mask()
            for i in vcat(1:31, 34:64)
                @test _i18_in(after, i) == (i in _I18_KEEP ? _i18_in(base, i) : false)
            end
            @test _i18_in(after, LK.SIGPROF)             # not in the set: still blocked
        end
    end

    @testset "blockSignal, unblockSignal" begin
        _i18_guard() do orig
            @test !_i18_in(orig, _I18_SIGA)              # a precondition of the Julia process
            @test LK.blockSignal(_I18_SIGA) === nothing
            now = _i18_mask()
            @test _i18_members(now) == sort(vcat(_i18_members(orig), _I18_SIGA))
            @test LK.blockSignal(_I18_SIGB) === nothing
            @test _i18_in(_i18_mask(), _I18_SIGB) && _i18_in(_i18_mask(), _I18_SIGA)
            @test LK.unblockSignal(_I18_SIGA) === nothing
            @test !_i18_in(_i18_mask(), _I18_SIGA) && _i18_in(_i18_mask(), _I18_SIGB)
            @test LK.unblockSignal(_I18_SIGB) === nothing
            @test _i18_mask() == orig
            # unblocking a signal that is not blocked alters nothing
            @test LK.unblockSignal(_I18_SIGB) === nothing
            @test _i18_mask() == orig

            # delivery: a blocked, ignored signal stays pending until it is unblocked (then it is dropped)
            LK.set_sighandler(_I18_SIGA, LK.SIG_IGN)
            _i18_need_ignored(_I18_SIGA)
            @test LK.blockSignal(_I18_SIGA) === nothing
            @test _i18_raise(_I18_SIGA) == 0
            @test _i18_in(_i18_pending(), _I18_SIGA)
            LK.unblockSignal(_I18_SIGA)
            @test !_i18_in(_i18_pending(), _I18_SIGA)
            # the same through blockSignals/unblockSignals(old)
            old = Ref(LK.SigSet())
            LK.blockSignals(old)
            @test _i18_raise(_I18_SIGA) == 0
            @test _i18_in(_i18_pending(), _I18_SIGA)
            LK.unblockSignals(old)
            @test !_i18_in(_i18_pending(), _I18_SIGA)
            @test _i18_mask() == orig
        end
    end

    @testset "resetSignalMask" begin
        _i18_guard() do orig
            LK.blockSignal(_I18_SIGA)
            LK.blockSignal(_I18_SIGB)
            @test _i18_mask() != LK.SigSet()
            @test LK.resetSignalMask() === nothing
            @test _i18_mask() == LK.SigSet()            # an empty mask, whatever was blocked
            @test _i18_members(_i18_mask()) == Int[]
            LK.blockSignals(nothing)
            @test !isempty(_i18_members(_i18_mask()))
            LK.resetSignalMask()
            @test _i18_mask() == LK.SigSet()
        end
    end

    @testset "listBlocked" begin
        _i18_guard() do orig
            LK.resetSignalMask()
            io = IOBuffer()
            @test LK.listBlocked(io) == (Int[], collect(1:31))
            @test String(take!(io)) ==
                "Blocked: \nUnBlocked: " * join([" $i" for i in 1:31]) * "\n\n"
            LK.blockSignal(_I18_SIGA)
            LK.blockSignal(_I18_SIGB)
            io = IOBuffer()
            r = LK.listBlocked(io)
            @test r == ([16, 30], setdiff(1:31, [16, 30]))
            @test String(take!(io)) ==
                "Blocked:  16 30\nUnBlocked: " *
                  join([" $i" for i in setdiff(1:31, [16, 30])]) * "\n\n"
            # without an argument: the same text to the standard error stream (upstream's `Sdprintf`)
            mktemp() do path, f
                @test redirect_stderr(() -> LK.listBlocked(), f) == r
                flush(f)
                @test read(path, String) ==
                    "Blocked:  16 30\nUnBlocked: " *
                      join([" $i" for i in setdiff(1:31, [16, 30])]) * "\n\n"
            end
            # the real block of allSignalMask
            LK.blockSignals(nothing)
            blocked, unblocked = LK.listBlocked(IOBuffer())
            @test blocked == filter(!=(9), _I18_MASKED)  # 9: never blocked
            @test sort(vcat(blocked, unblocked)) == collect(1:31)
            @test issubset(_I18_KEEP, unblocked)
        end
    end

    @testset "set_sighandler" begin
        _i18_guard() do orig
            cur = _i18_handler(_I18_SIGA)
            @test cur === LK.SIG_DFL                     # a fresh process: the default action
            # ignore: the previous handler is returned, and the signal no longer kills
            @test LK.set_sighandler(_I18_SIGA, LK.SIG_IGN) === cur
            @test _i18_handler(_I18_SIGA) === LK.SIG_IGN
            _i18_need_ignored(_I18_SIGA)
            @test _i18_raise(_I18_SIGA) == 0             # delivered at once and ignored: this process lives
            # back to the default: returns what was set
            @test LK.set_sighandler(_I18_SIGA, cur) === LK.SIG_IGN
            @test _i18_handler(_I18_SIGA) === cur
            # a C function: its address is kept and handed back (never raised)
            h = @cfunction(_i18_noop, Cvoid, (Cint,))
            @test h !== LK.SIG_DFL && h !== LK.SIG_IGN
            @test LK.set_sighandler(_I18_SIGA, h) === cur
            @test _i18_handler(_I18_SIGA) === h
            @test LK.set_sighandler(_I18_SIGA, LK.SIG_IGN) === h
            @test LK.set_sighandler(_I18_SIGA, cur) === LK.SIG_IGN
            # the flags and mask of the new action are zero: no SA_RESTART, an empty sa_mask
            o = Ref(LK.SigAction())
            LK.set_sighandler(_I18_SIGA, h)
            ccall(
                :sigaction,
                Cint,
                (Cint, Ptr{Cvoid}, Ref{LK.SigAction}),
                _I18_SIGA,
                C_NULL,
                o
            )
            @test (o[].flags & ~Cint(0x04000000)) == 0   # glibc adds SA_RESTORER on x86_64: nothing else (no SA_RESTART)
            @test _i18_members(o[].mask) == Int[]        # only the kernel's words of sa_mask are defined
            LK.set_sighandler(_I18_SIGA, cur)
            # sigaction fails (EINVAL) for SIGKILL, SIGSTOP and signal 0: SIG_DFL, nothing altered
            @test LK.set_sighandler(9, LK.SIG_IGN) === LK.SIG_DFL
            @test _i18_handler(9) === LK.SIG_DFL
            @test LK.set_sighandler(19, LK.SIG_IGN) === LK.SIG_DFL
            @test _i18_handler(19) === LK.SIG_DFL
            @test LK.set_sighandler(0, LK.SIG_IGN) === LK.SIG_DFL
        end
    end

    @testset "term-type independent" begin
        # no term in any signature: the same rows under every term type of the run
        @test hasmethod(LK.blockSignals, Tuple{Nothing})
        @test hasmethod(LK.set_sighandler, Tuple{Int, Ptr{Cvoid}})
        @test _I18 isa DataType
    end
end
