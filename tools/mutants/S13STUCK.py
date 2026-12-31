# ORIGINAL: S13STUCK — no swipl-devel counterpart.
# tools/mutants/S13STUCK.py — the mutation list of the time limit of a CI file group (test/ci_resume.jl) and of the repairs of the
# files that stood still.
RT = ["test/test_ci_resume.jl"]
TARGETS = [
    "test/test_ci_resume.jl",
    "test/library/test_s13stuck_wb.jl",
    "test/library/test_s13cproc_swipl.jl",
    "test/library/test_s13rows12_pk_wb.jl",
]
R = "test/ci_resume.jl"
U = "test/runtests.jl"
N = "packages/clib/nonblockio.jl"
P = "packages/clib/process.jl"
# not test_s13plt_clib.jl, the whole package's tests, which reaches both too: on the twelfth upload the unchanged baseline ran past its limit in it
# (run 51919327098)
CT = ["test/library/test_s13stuck_wb.jl", "test/library/test_s13cproc_swipl.jl"]
ROWS = ["test/library/test_s13rows12_pk_wb.jl"]
MUTANTS = [
    dict(id="S13STUCK-1 the time runs from the child's start (KILL: three units of 1.2 s)", file=R, targets=RT,
         old="            seen, since = n, time()\n", new="            seen = n\n"),
    dict(id="S13STUCK-2 the start-up has a limit too (KILL: the start-up of 4 s)", file=R, targets=RT,
         old="        n == before && continue\n", new=""),
    dict(id="S13STUCK-3 no SIGKILL after the grace time (KILL: status 137)", file=R, targets=RT,
         old="kill(p, Base.SIGKILL)", new="kill(p, Base.SIGTERM)"),
    dict(id="S13STUCK-4 SIGKILL at once (KILL: status 143)", file=R, targets=RT,
         old="        kill(p, Base.SIGTERM)\n", new="        kill(p, Base.SIGKILL)\n"),
    dict(id="S13STUCK-5 a child that answers 0 to the signal is clean (KILL: status 124)", file=R, targets=RT,
         old="return status == 0 ? 124 : status ", new="return status "),
    dict(id="S13STUCK-6 the limit is not named (KILL: the text)", file=R, targets=RT,
         old="isempty(label) || (cut[label] = most)", new="nothing"),
    dict(id="S13STUCK-7 every unit counts as the first (KILL: firsts)", file=R, targets=RT,
         old="limit(label, n == before + 1)", new="limit(label, true)"),
    dict(id="S13STUCK-8 the file's cost is not looked at (KILL: 2820.0)", file=R, targets=RT,
         old=", 2.0 * get(costs, file, 0.0))", new=")"),
    dict(id="S13STUCK-9 no start line (KILL: the last testset)", file=U, targets=RT,
         old='        println("  [unit] ", label, "  starts") ', new="        nothing "),
    dict(id="S13STUCK-10 a signal does not end a wait on a socket (KILL ROWS: the control row)", file=N, targets=ROWS,
         old="    S__poll(ld, nothing, fd, events, -1) == S_SIGNALLED || return true\n",
         new="    S__poll(ld, nothing, fd, events, -1) == S_SIGNALLED && return true\n"),
    dict(id="S13STUCK-11 the parts of a large write start at its beginning (KILL: got == data)", file=N, targets=CT,
         old="fd::SOCKET, (pointer(mem) + from + done)::Ptr{UInt8},", new="fd::SOCKET, (pointer(mem) + from)::Ptr{UInt8},"),
    dict(id="S13STUCK-12 a signal does not end waitpid (KILL: the EINTR row)", file="src/os/pl-spawn.jl", targets=CT,
         old="        ld !== nothing && S__signalled(ld) && return (-1, 0, Int(_PROC_EINTR))\n", new=""),
    dict(id="S13STUCK-13 waitpid does not wait (KILL: the status of the child)", file="src/os/pl-spawn.jl", targets=CT,
         old="(r != 0 || (options & _PROC_WNOHANG) != 0) && return", new="return"),
]
