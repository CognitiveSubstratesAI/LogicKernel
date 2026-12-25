# ORIGINAL: S13CUNIX's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CUNIX.py — the mutation battery of S13CUNIX (library(unix): packages/clib/unix.c, the ERR_ARGTYPE and
# pred/arity parts of packages/clib/error.c, its static-extension entry). Format: tools/mutate_drive.py's.
# NOT LISTED: the success paths of exec/1, kill/2, dup/2 (exec and wait: S13DIVCLIB2.py) and detach_IO/1 with what it calls
# (no test process may be replaced, signalled or detached), and the EINTR loop of wait/2.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cunix_swipl.jl"]
TARGETS = T
U = "packages/clib/unix.jl"
E = "packages/clib/error.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="UX-L1 library(unix) is no static extension", file=L, targets=T,
         old='("unix", install_unix)', new='("no_unix", install_unix)'),
    dict(id="UX-F1 fork_/1 fails instead of refusing", file=U, targets=T,
         old='    flush_stream(ld, "user_output")                             # general call to flush all IO?\n',
         new='    return FFALSE\n'),
    dict(id="UX-X1 exec of a non-callable names the wrong type", file=U, targets=T,
         old='CLIB_ERR_ARGTYPE, 1, cmd, "compound"', new='CLIB_ERR_ARGTYPE, 1, cmd, "callable"'),
    dict(id="UX-X2 an argument of exec that has no text names the wrong type", file=U, targets=T,
         old='ld, CLIB_ERR_ARGTYPE, i, a, "atomic"', new='ld, CLIB_ERR_ARGTYPE, i, a, "atom"'),
    dict(id="UX-X3 a failed execvp names the wrong object type", file=U, targets=T,
         old='err, "execute", "command", cmd', new='err, "execute", "file", cmd'),
    dict(id="UX-W1 wait accepts a negative process id", file=U, targets=T,
         old="        if pid_i <= 0\n", new="        if pid_i == 0\n"),
    dict(id="UX-W2 a failed waitpid has another context", file=U, targets=T,
         old='"wait", "process", Pid; pred="wait", arity=2', new='"wait", "process", Pid; pred="wait", arity=1'),
    dict(id="UX-K1 kill's pid type has another name", file=U, targets=T,
         old='1, Pid, "pid"; pred="kill"', new='1, Pid, "integer"; pred="kill"'),
    dict(id="UX-P1 pipe gives its ends the wrong way round", file=U, targets=T,
         old="PL_unify_stream(ld, Read, in_) && PL_unify_stream(ld, Write, out)",
         new="PL_unify_stream(ld, Read, out) && PL_unify_stream(ld, Write, in_)"),
    dict(id="UX-D1 a failed dup2 raises nothing", file=U, targets=T,
         old='                pl_error(\n                    ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "dup", "stream", from;',
         new='                false && pl_error(\n                    ld, CLIB_ERR_ERRNO, Int(Libc.errno()), "dup", "stream", from;'),
    dict(id="UX-E1 environ keeps the = in the value", file=U, targets=T,
         old="entry[(len + 2):end]", new="entry[(len + 1):end]"),
    dict(id="UX-C1 set_dumpable always clears the flag", file=U, targets=T,
         old="PR_SET_DUMPABLE, Culong(i), 0, 0, 0", new="PR_SET_DUMPABLE, Culong(0), 0, 0, 0"),
    dict(id="UX-C2 an unknown prctl option fails", file=U, targets=T,
         old='return PL_domain_error(ld, "prctl_option", option) ? FTRUE : FFALSE', new="return FFALSE"),
    dict(id="UX-S1 sysconf(pagesize) asks for another value", file=U, targets=T,
         old='(30, "pagesize"),', new='(2, "pagesize"),'),
    dict(id="UX-S2 an unknown sysconf name raises", file=U, targets=T,
         old="        return FFALSE\n    end\n\n    return PL_type_error(ld, \"compound\", conf)",
         new="    end\n\n    return PL_type_error(ld, \"compound\", conf)"),
    dict(id="UX-A1 ERR_ARGTYPE of a variable is a type error", file=E, targets=T,
         old='if PL_is_variable(ld, actual) && expected != "variable"', new="if false"),
    dict(id="UX-A2 pl_error's context loses the arity", file=E, targets=T,
         old="            PL_put_integer(ld, num, arity)\n", new="            PL_put_integer(ld, num, 0)\n"),
]
