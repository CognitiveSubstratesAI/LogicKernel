# ORIGINAL: INIT18's mutant list — the signal-mask group of pl-setup.c (src/pl-setup.jl); no swipl-devel counterpart.
# tools/mutants/INIT18.py — the mutation battery of INIT18, run ONCE, in CI (.github/workflows/mutation.yml). Format: tools/mutate_drive.py's (as INIT17.py).
# NOTHING here has run on the kernel: each KILL names the testset of test/core_lang/test_init18_swipl.jl EXPECTED to kill the mutant (state: evidence/INIT18/handoff.md).
# Every `old` was checked (python3 -I text count) to occur EXACTLY once in its source file, ids unique, new != old, the TARGETS files present with @test.
# The `old` strings are in the repo's formatted style BEFORE `tools/warm.sh fmt`: RE-FIT any that fmt rewraps.
# TARGETS (audit D-0238): grep of src/, test/, tools/ for the function names of the step: only test/core_lang/test_init18_swipl.jl calls them
# (src/pl-gcdriver.jl and src/pl-init.jl name blockSignals/unblockSignals in comments only; test/static_analysis_manifest.jl lists them for JET, it asserts no value).
# A mutant that makes SIG_IGN a non-handler would kill the test process by a signal (a failed run: killed all the same); K5, S1 and S6 end the test
# process by SIGUSR1 this way (K5: value 0 makes `raise` fatal at the first delivery row); they count as killed only if the driver treats a non-zero exit as a kill.
# EQUIVALENT / UNOBSERVABLE (not listed, with the code reason):
#   * `_c_sigemptyset(set)` removed in blockSignal, unblockSignal and resetSignalMask: `Ref(SigSet())` is all-zero already (the C needs it: its `sigset_t` is uninitialised).
#   * listBlocked's `SIG_BLOCK` as another `how`: the new set is NULL, `how` is ignored by sigprocmask.
#   * set_sighandler's failure branch answering `old[].handler` instead of `SIG_DFL`: `old` stays the zero action, whose handler is SIG_DFL.
#   * `_c_sigdelset(tmp, SIGKILL)`-like additions: not made.
#   * sigaction's mask argument of the new action: an empty mask and a zero mask are the same value.
INIT18T = "test/core_lang/test_init18_swipl.jl"
TARGETS = [INIT18T]
T = [INIT18T]
SET = "src/pl-setup.jl"


def m(id, old, new, targets=T, file=SET):
    return dict(id=id, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    # ---- constants and records ----
    m("INIT18-K1 SIG_UNBLOCK is 0 (KILL 'SigSet, SigAction, constants'; 'blockSignal, unblockSignal')",
      "const SIG_UNBLOCK = Cint(os_number_ex(:SIG_UNBLOCK))", "const SIG_UNBLOCK = Cint(os_number_ex(:SIG_UNBLOCK) - 1)"),
    m("INIT18-K2 SIG_SETMASK is 1 (KILL 'SigSet, SigAction, constants'; 'resetSignalMask')",
      "const SIG_SETMASK = Cint(os_number_ex(:SIG_SETMASK))", "const SIG_SETMASK = Cint(os_number_ex(:SIG_SETMASK) - 1)"),
    m("INIT18-K3 SIG_BLOCK is 1 (KILL 'SigSet, SigAction, constants'; 'blockSignal, unblockSignal')",
      "const SIG_BLOCK = Cint(os_number_ex(:SIG_BLOCK))", "const SIG_BLOCK = Cint(os_number_ex(:SIG_BLOCK) + 1)"),
    m("INIT18-K4 SIGSTOP is 20 (KILL 'SigSet, SigAction, constants'; 'allSignalMask')",
      "const SIGSTOP = os_number_ex(:SIGSTOP)", "const SIGSTOP = os_number_ex(:SIGSTOP) + 1"),
    m("INIT18-K5 SIG_IGN is 0 (KILL 'SigSet, SigAction, constants'; 'set_sighandler': the first raise kills the process)",
      "const SIG_IGN = Ptr{Cvoid}(1)", "const SIG_IGN = Ptr{Cvoid}(0)"),
    m("INIT18-K6 SIGQUIT is 4 (KILL 'SigSet, SigAction, constants'; 'allSignalMask')",
      "const SIGQUIT = 3", "const SIGQUIT = 4"),
    m("INIT18-K7 SIGBUS is 8 (KILL 'SigSet, SigAction, constants'; 'allSignalMask')",
      "const SIGBUS = os_number_ex(:SIGBUS)", "const SIGBUS = os_number_ex(:SIGBUS) + 1"),
    m("INIT18-K8 the memory-fault signal is 12 (KILL 'SigSet, SigAction, constants'; 'allSignalMask')",
      "const SIG_MEMFAULT = 11", "const SIG_MEMFAULT = 12"),
    m("INIT18-K9 SIGCONT is 17 (KILL 'SigSet, SigAction, constants'; 'allSignalMask')",
      "const SIGCONT = os_number_ex(:SIGCONT)", "const SIGCONT = os_number_ex(:SIGCONT) - 1"),
    m("INIT18-K10 SIGPROF is 28 (KILL 'SigSet, SigAction, constants'; 'allSignalMask', 'blockSignals, unblockSignals')",
      "const SIGPROF = 27", "const SIGPROF = 28"),
    m("INIT18-R1 SigSet has 15 words (KILL 'SigSet, SigAction, constants': sizeof)",
      "    bits::NTuple{16, UInt64}\nend\n\"The empty set", "    bits::NTuple{15, UInt64}\nend\n\"The empty set",
      file="src/pl-global.jl"),
    m("INIT18-R2 sa_flags is a long (KILL 'SigSet, SigAction, constants': sizeof, fieldoffset)",
      "    flags::Cint\n    restorer::Ptr{Cvoid}", "    flags::Clong\n    restorer::Ptr{Cvoid}"),
    # ---- set_sighandler ----
    m("INIT18-S1 set_sighandler installs the default (KILL 'set_sighandler': _i18_handler === SIG_IGN)",
      "    new = Ref(SigAction(func, SigSet(), Cint(0), SIG_DFL))", "    new = Ref(SigAction(SIG_DFL, SigSet(), Cint(0), SIG_DFL))"),
    m("INIT18-S2 set_sighandler sets SA_RESTART (KILL 'set_sighandler': flags & ~SA_RESTORER == 0)",
      "    new = Ref(SigAction(func, SigSet(), Cint(0), SIG_DFL))", "    new = Ref(SigAction(func, SigSet(), Cint(0x10000000), SIG_DFL))"),
    m("INIT18-S3 set_sighandler answers the default for success (KILL 'set_sighandler': === SIG_IGN, === h)",
      "        return old[].handler                                    #   return old.sa_handler", "        return SIG_DFL"),
    m("INIT18-S4 set_sighandler reverses the test (KILL 'set_sighandler')",
      "    if _c_sigaction(sig, new, old) == 0 ", "    if _c_sigaction(sig, new, old) != 0 "),
    m("INIT18-S5 set_sighandler answers the new handler on failure (KILL 'set_sighandler': set_sighandler(9, SIG_IGN) === SIG_DFL)",
      "    else\n        return SIG_DFL\n    end\nend\n\n# PORT: pl-setup.c allSignalMask", "    else\n        return func\n    end\nend\n\n# PORT: pl-setup.c allSignalMask"),
    m("INIT18-S6 set_sighandler passes the signal plus one (KILL 'set_sighandler': _i18_handler(USR1))",
      "    if _c_sigaction(sig, new, old) == 0 ", "    if _c_sigaction(sig + 1, new, old) == 0 "),
    # ---- allSignalMask ----
    m("INIT18-M1 allSignalMask starts from the empty set (KILL 'allSignalMask')",
      "    _c_sigfillset(tmp)\n", "    _c_sigemptyset(tmp)\n"),
    m("INIT18-M2 allSignalMask keeps SIGSTOP (KILL 'allSignalMask')",
      "    _c_sigdelset(tmp, SIGSTOP)\n", "    nothing\n"),
    m("INIT18-M3 allSignalMask keeps SIGCONT (KILL 'allSignalMask')",
      "    _c_sigdelset(tmp, SIGCONT)\n", "    nothing\n"),
    m("INIT18-M4 allSignalMask keeps SIGQUIT (KILL 'allSignalMask')",
      "    _c_sigdelset(tmp, SIGQUIT)\n", "    nothing\n"),
    m("INIT18-M5 allSignalMask keeps the memory-fault signal (KILL 'allSignalMask')",
      "    _c_sigdelset(tmp, SIG_MEMFAULT)\n", "    nothing\n"),
    m("INIT18-M6 allSignalMask keeps SIGBUS (KILL 'allSignalMask')",
      "    _c_sigdelset(tmp, SIGBUS)\n", "    nothing\n"),
    m("INIT18-M7 allSignalMask keeps SIGPROF (KILL 'allSignalMask')",
      "    _c_sigdelset(tmp, SIGPROF)                                  # #ifdef O_PROFILE\n", "    nothing\n"),
    m("INIT18-M8 allSignalMask does not store the set (KILL 'allSignalMask': set2 is all ones)",
      "    set[] = tmp[]                                               # *set = allmask\n", "    nothing\n"),
    # ---- blockSignals, unblockSignals ----
    m("INIT18-B1 blockSignals keeps no old mask (KILL 'blockSignals, unblockSignals': old[] == base)",
      "    _c_sigprocmask(SIG_BLOCK, set, old)                         # sigprocmask(SIG_BLOCK, &set, old)", "    _c_sigprocmask(SIG_BLOCK, set, nothing)"),
    m("INIT18-B2 blockSignals sets the mask (KILL 'blockSignals, unblockSignals': SIGPROF stays blocked)",
      "    _c_sigprocmask(SIG_BLOCK, set, old)                         # sigprocmask(SIG_BLOCK, &set, old)", "    _c_sigprocmask(SIG_SETMASK, set, old)"),
    m("INIT18-B3 blockSignals unblocks (KILL 'blockSignals, unblockSignals': now)",
      "    _c_sigprocmask(SIG_BLOCK, set, old)                         # sigprocmask(SIG_BLOCK, &set, old)", "    _c_sigprocmask(SIG_UNBLOCK, set, old)"),
    m("INIT18-B4 blockSignals blocks nothing (KILL 'blockSignals, unblockSignals': now)",
      "    allSignalMask(set)\n\n    _c_sigprocmask(SIG_BLOCK, set, old)", "    _c_sigprocmask(SIG_BLOCK, set, old)"),
    m("INIT18-B5 unblockSignals(old) unblocks the old set (KILL 'blockSignals, unblockSignals': mask == base)",
      "        _c_sigprocmask(SIG_SETMASK, old, nothing)               # sigprocmask(SIG_SETMASK, old, NULL)", "        _c_sigprocmask(SIG_UNBLOCK, old, nothing)"),
    m("INIT18-B6 unblockSignals swaps its branches (KILL 'blockSignals, unblockSignals')",
      "    if old !== nothing\n        _c_sigprocmask(SIG_SETMASK, old, nothing)", "    if old === nothing\n        _c_sigprocmask(SIG_SETMASK, old, nothing)"),
    m("INIT18-B7 unblockSignals(nothing) sets the mask (KILL 'blockSignals, unblockSignals': SIGPROF unblocked)",
      "        _c_sigprocmask(SIG_UNBLOCK, set, nothing)               # sigprocmask(SIG_UNBLOCK, &set, NULL)", "        _c_sigprocmask(SIG_SETMASK, set, nothing)"),
    m("INIT18-B8 unblockSignals(nothing) unblocks the empty set (KILL 'blockSignals, unblockSignals': after)",
      "        allSignalMask(set)\n\n        _c_sigprocmask(SIG_UNBLOCK", "        _c_sigprocmask(SIG_UNBLOCK"),
    m("INIT18-B9 sigprocmask passes old and set swapped (KILL 'blockSignals, unblockSignals': old[] == base)",
      "                (Cint, Ref{SigSet}, Ref{SigSet}),\n                how,\n                set,\n                old\n",
      "                (Cint, Ref{SigSet}, Ref{SigSet}),\n                how,\n                old,\n                set\n"),
    # ---- blockSignal, unblockSignal ----
    m("INIT18-D1 blockSignal unblocks (KILL 'blockSignal, unblockSignal')",
      "\n    _c_sigprocmask(SIG_BLOCK, set, nothing)", "\n    _c_sigprocmask(SIG_UNBLOCK, set, nothing)"),
    m("INIT18-D2 blockSignal sets the mask (KILL 'blockSignal, unblockSignal': members of the mask)",
      "\n    _c_sigprocmask(SIG_BLOCK, set, nothing)", "\n    _c_sigprocmask(SIG_SETMASK, set, nothing)"),
    m("INIT18-D3 blockSignal adds no signal (KILL 'blockSignal, unblockSignal')",
      "    _c_sigaddset(set, sig)\n\n    _c_sigprocmask(SIG_BLOCK, set, nothing)", "    _c_sigprocmask(SIG_BLOCK, set, nothing)"),
    m("INIT18-D4 unblockSignal blocks (KILL 'blockSignal, unblockSignal')",
      "\n    _c_sigprocmask(SIG_UNBLOCK, set, nothing)", "\n    _c_sigprocmask(SIG_BLOCK, set, nothing)"),
    m("INIT18-D5 unblockSignal sets the mask (KILL 'blockSignal, unblockSignal': mask == orig)",
      "\n    _c_sigprocmask(SIG_UNBLOCK, set, nothing)", "\n    _c_sigprocmask(SIG_SETMASK, set, nothing)"),
    m("INIT18-D6 unblockSignal adds no signal (KILL 'blockSignal, unblockSignal')",
      "    _c_sigaddset(set, sig)\n\n    _c_sigprocmask(SIG_UNBLOCK, set, nothing)", "    _c_sigprocmask(SIG_UNBLOCK, set, nothing)"),
    # ---- resetSignalMask ----
    m("INIT18-E1 resetSignalMask unblocks nothing (KILL 'resetSignalMask')",
      "    _c_sigprocmask(SIG_SETMASK, set, nothing)                   # sigprocmask(SIG_SETMASK, &set, NULL)", "    nothing"),
    m("INIT18-E2 resetSignalMask blocks the empty set (KILL 'resetSignalMask')",
      "    _c_sigprocmask(SIG_SETMASK, set, nothing)                   # sigprocmask(SIG_SETMASK, &set, NULL)", "    _c_sigprocmask(SIG_BLOCK, set, nothing)"),
    m("INIT18-E3 resetSignalMask unblocks the empty set (KILL 'resetSignalMask')",
      "    _c_sigprocmask(SIG_SETMASK, set, nothing)                   # sigprocmask(SIG_SETMASK, &set, NULL)", "    _c_sigprocmask(SIG_UNBLOCK, set, nothing)"),
    # ---- listBlocked ----
    m("INIT18-L1 listBlocked reads the signals 1..30 (KILL 'listBlocked': the lists)",
      "    for i in 1:31\n        if _c_sigismember(current, i) == 1", "    for i in 1:30\n        if _c_sigismember(current, i) == 1"),
    m("INIT18-L2 listBlocked swaps blocked and unblocked (KILL 'listBlocked')",
      "        if _c_sigismember(current, i) == 1\n", "        if _c_sigismember(current, i) != 1\n"),
    m("INIT18-L3 listBlocked's unblocked list has the blocked ones (KILL 'listBlocked')",
      "        if _c_sigismember(current, i) != 1\n            push!(unblocked, i)", "        if true\n            push!(unblocked, i)"),
    m("INIT18-L4 listBlocked's heading (KILL 'listBlocked': the text)",
      "    print(io, \"Blocked: \")", "    print(io, \"Blocked:\")"),
    m("INIT18-L5 listBlocked ends without the blank line (KILL 'listBlocked': the text)",
      "    print(io, \"\\n\\n\")", "    print(io, \"\\n\")"),
    m("INIT18-L6 listBlocked answers the lists swapped (KILL 'listBlocked')",
      "    return (blocked, unblocked)", "    return (unblocked, blocked)"),
]
