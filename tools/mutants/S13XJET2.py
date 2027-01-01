# ORIGINAL: S13XJET2 — no swipl-devel counterpart.
# tools/mutants/S13XJET2.py — the mutation list of the real faults S13XJET2 found among xpce's possible errors.
# Run in CI by tools/mutate_ci.py; each `old` occurs EXACTLY once.

TARGETS = ["packages/xpce/test/test_s13xjet2.jl"]
DIR_JL = "packages/xpce/src/unx/directory.jl"

MUTANTS = [
    dict(id="XK0 a call with no path leaves errno alone (KILL: test_s13xjet2.jl, EFAULT)",
         file=DIR_JL, targets=TARGETS, old="    Libc.errno(Libc.EFAULT)\n    return -1", new="    return -1"),
    dict(id="XK1 stat() takes no NULL path (KILL: test_s13xjet2.jl, the file that is not there)",
         file=DIR_JL, targets=TARGETS, old="    fn === nothing && return _efault()\n", new=""),
]
