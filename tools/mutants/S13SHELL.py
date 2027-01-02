# ORIGINAL: the mutant list of S13SHELL, shell/1,2 and pipe streams on posix_spawn and waitpid - no swipl-devel counterpart. NOTHING
# was run when this list was written. Each id names the rows of test_s13shell_swipl.pl that kill it.
#   tools/mutate.sh run tools/mutants/S13SHELL.py
SH = "test/core_lang/test_s13shell_swipl.jl"
SIG = "test/files/test_s13divstr_signal_swipl.jl"
TARGETS = [SH, SIG]
S = "src/os/pl-spawn.jl"
O = "src/os/pl-os.jl"
P = "src/os/pl-stream.jl"


def m(id, file, old, new):
    return dict(id=id, file=file, old=old, new=new, targets=[SH])


MUTANTS = [
    m("S13SHELL-1 a shell inherits the ignored SIGINT (KILL sigint)", O,
      "_PROC_SPAWN_SETSID, 2)", "_PROC_SPAWN_SETSID, 0)"),
    m("S13SHELL-2 the read child of a pipe writes it on descriptor 2 (KILL psignals, penv, pstdin)", P,
      "(rd, wr, 1) : (wr, rd, 0)", "(rd, wr, 2) : (wr, rd, 0)"),
    m("S13SHELL-3 the parent keeps the child's end of the pipe (KILL: a read never ends)", P,
      "    close_ok(theirs)\n", ""),
    m("S13SHELL-4 the pipes are not closed on exec (KILL fds_open, big_write)", S,
      "flag = Cint(os_number_ex(:O_CLOEXEC))", "flag = Cint(0)"),
    m("S13SHELL-5 close of a pipe does not wait for the child (KILL late: the order of the lines)", P,
      "        _waitpid(proc, Cint(0))\n", "        nothing\n"),
    m("S13SHELL-6 the environment given is not used (KILL env: PROLOGCHILD)", S,
      "envp = env === nothing ? environ : pointer(envv)", "envp = environ"),
    m("S13SHELL-7 the child keeps the signal mask of the thread (KILL mask, pmask: SigBlk of the shell itself)", S,
      "    flags |= _PROC_SPAWN_SETSIGMASK\n", ""),
    m("S13SHELL-8 the status of a shell is the whole wait status (KILL exit3, exit200, notfound)", O,
      "return (status >> 8) & 0xff", "return status"),
    m("S13SHELL-9 a child inherits Julia's ignored SIGTRAP (KILL signals, psignals: SigIgn)", S,
      "    ccall((:sigaddset, LIBC), Cint, (Ptr{UInt64}, Cint), set, _PROC_SIGTRAP)\n", ""),
    dict(id="S13SHELL-10 a pipe's read answers the signal itself, as a file's (KILL after: false-early)", file=P,
         old="            h.proc === nothing || return -1                 # Sread_pipe: S__fillbuf answers the EINTR\n", new="",
         targets=[SIG]),
]
