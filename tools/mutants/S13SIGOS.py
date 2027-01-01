# ORIGINAL: S13SIGOS's mutant list — no swipl-devel counterpart.
# tools/mutants/S13SIGOS.py — the mutation battery of S13SIGOS (the OS signal handlers of pl-setup.c, `set_sighandler`, through
# libuv: src/pl-setup.jl, src/pl-wam.jl, src/pl-init.jl, packages/clib/unix.jl). Format: tools/mutate_drive.py's.
# NOT LISTED: the 10 ms between two turns (speed only) and the thread-1 tests (they need a Prolog thread on another Julia thread).
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13sigos_swipl.jl", "test/library/test_s13cunix_swipl.jl"]
TARGETS = T
S = "src/pl-setup.jl"

MUTANTS = [
    dict(id="SO-1 the signal is not unblocked in thread 1", file=S, targets=T,
         old="            _os_sigmask(1, sig) && (os.unblocked |= bit)\n", new="            nothing\n"),
    dict(id="SO-2 the callback notes the next signal", file=S, targets=T,
         old="::os_signals_t\n    @atomic os.arrived |= UInt64(1) << (sig - 1)\n", new="::os_signals_t\n    @atomic os.arrived |= UInt64(1) << sig\n"),
    dict(id="SO-3 a running engine takes no turn of the event loop (KILL t12)", file="src/pl-wam.jl", targets=T,
         old="    os_signals_due(ld) && os_signals_turn!(ld, false) ", new="    false && os_signals_turn!(ld, false) "),
    dict(id="SO-4 kill/2 to the own process takes no turn", file="packages/clib/unix.jl", targets=T,
         old="    pid == Libc.getpid() && os_signals_turn!(ld, true)\n", new=""),
    dict(id="SO-5 main does not ask for the OS handlers", file="src/pl-main.jl", targets=T,
         old="os_signals::Bool=true\n)::Int", new="os_signals::Bool=false\n)::Int"),
    dict(id="SO-6 the signals flag is not read", file=S, targets=T,
         old="    truePrologFlag(ld, PLFLAG_SIGNALS) || return false  #", new="    #"),
    dict(id="SO-7 a kernel that may not end its process installs", file=S, targets=T,
         old="    (gd.halt_exit && Threads.threadid() == 1) || return false\n",
         new="    Threads.threadid() == 1 || return false\n"),
    dict(id="SO-8 the saved action is not put back", file=S, targets=T,
         old="        sig == SIGCHLD ||\n            ccall(:sigaction,", new="        true ||\n            ccall(:sigaction,"),
    dict(id="SO-9 ignore installs the handler", file=S, targets=T,
         old="        set_sighandler(os, sig, OSIG_IGN)\n", new="        set_sighandler(os, sig, OSIG_PL)\n"),
    dict(id="SO-10 a program's handler of SIGINT is not installed", file=S, targets=T,
         old="            _os_signal_sync!(sh, sign)                          # SIGINT is Julia's until here\n        end\n    elseif",
         new="        end\n    elseif"),
    dict(id="SO-11 terminate_handler does not kill", file=S, targets=T,
         old="        ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), sig) ", new="        nothing "),
    dict(id="SO-12 Julia's own signals are taken", file=S, targets=T,
         old="    sig in OS_SIGNALS_LEFT && return false\n", new=""),
]
