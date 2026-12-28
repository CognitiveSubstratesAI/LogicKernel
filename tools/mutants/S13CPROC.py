# ORIGINAL: S13CPROC's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CPROC.py — the mutation battery of S13CPROC (library(process): packages/clib/process.c, its
# static-extension entry). Format: tools/mutate_drive.py's.
# NOT LISTED: the reaping of `detached(true)`
# children (not observable from Prolog) and the EINTR loops of the two waits.
# NOT LISTED (S13DIVCLIB): the error of a start that fails for want of memory or processes.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13cproc_swipl.jl"]
TARGETS = T
P = "packages/clib/process.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="PR-X1 a collected database's children stay in the list of the one with its address", file=P, targets=T,
         old="    filter!(pp -> pp.gd != key, processes)          # the caller holds the lock\n", new=""),
    dict(id="PR-L1 library(process) is no static extension", file=L, targets=T,
         old='("process", install_process)', new='("no_process", install_process)'),
    dict(id="PR-O1 an unknown pipe option has another domain", file=P, targets=T,
         old='PL_domain_error(ld, "pipe_option", head)', new='PL_domain_error(ld, "stream_option", head)'),
    dict(id="PR-O2 pipe(P) accepts a bound P", file=P, targets=T,
         old="found || return PL_uninstantiation_error(ld, stream.term)", new="found || return false"),
    dict(id="PR-S1 a killed child is said to have exited", file=P, targets=T,
         old="_unify_status(ld, code, :killed, sig)", new="_unify_status(ld, code, :exit, sig)"),
    dict(id="PR-S2 a non-zero exit raises nothing", file=P, targets=T,
         old="status & 0x7f == 0 && (status >> 8) & 0xff == 0 && return true",
         new="status & 0x7f == 0 && return true"),
    dict(id="PR-W1 a negative pid is accepted", file=P, targets=T,
         old="    if n <= 0  ", new="    if n < -1  "),
    dict(id="PR-W2 release(false) is accepted", file=P, targets=T,
         old='r || return PL_domain_error(ld, "true", release_t)', new='true || return PL_domain_error(ld, "true", release_t)'),
    dict(id="PR-K1 a missing process is a system error", file=P, targets=T,
         old="elseif err == CLIB_ESRCH", new="elseif err == CLIB_ENOENT"),
    dict(id="PR-C1 a detached child stays in the parent's group", file=P, targets=T,
         old="info.detached && (flags |= _PROC_SPAWN_SETSID)", new="false && (flags |= _PROC_SPAWN_SETSID)"),
    dict(id="PR-C2 cwd is ignored", file=P, targets=T,
         old="    if cwd !== nothing\n        # posix_spawn_file_actions_addchdir_np", new="    if false\n        # posix_spawn_file_actions_addchdir_np"),
    dict(id="PR-T1 a terminal of another session needs no adopting", file=P, targets=T,
         old="    info.detached && return false\n    fd = child_stdin_fd(ld, info)",
         new="    return false\n    fd = child_stdin_fd(ld, info)"),
    dict(id="PR-A1 the terminal is not adopted", file=P, targets=T,
         old="    ctty === nothing || adopt_ctty(fa, ctty)\n", new="\n"),
    dict(id="PR-A2 no new session for the terminal", file=P, targets=T,
         old="ctty === nothing || (flags |= _PROC_SPAWN_SETSID)", new="ctty === nothing || (flags |= 0)"),
]
