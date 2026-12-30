"""S13WINNAMES: the forced SIGINT of the Windows branches (pl-setup.c handleSigInt, pl-thread.c PL_w32thread_raise)."""

_T = "test/core_lang/test_s13plat_osnum.jl"
TARGETS = [_T]


def m(i, file, old, new):
    return dict(id="S13WINNAMES-" + i, file=file, old=old, new=new, targets=[_T])


MUTANTS = [
    m("M1", "src/os/windows/pl-thread-win.jl",
       "@atomic ld.gc.sig_forced = sig", "raiseSignal(ld, sig)"),
    m("M2", "src/pl-inline.jl",
       "(@atomic :monotonic ld.gc.sig_forced) == 2", "(@atomic :monotonic ld.gc.sig_forced) == 15"),
    m("M3", "src/pl-setup.jl",
       "@atomic ld.gc.sig_pending &= ~SIGMASK_MASK(W32_SIGINT)", "nothing"),
    m("M4", "src/pl-setup.jl",
       "@atomic ld.gc.sig_forced = 0\n", "nothing\n"),
    m("M5", "src/pl-setup.jl",
       "SIGMASK_MASK(W32_SIGINT) != 0 || return 0", "SIGMASK_MASK(W32_SIGINT) >= 0 || return 0"),
]
