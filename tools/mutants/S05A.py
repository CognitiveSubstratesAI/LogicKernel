# ORIGINAL: S05A's mutant list - a test tool with no twin in swipl-devel.
# tools/mutants/S05A.py - the mutation battery of Slock and StryLock (pl-stream.c: src/os/pl-stream.jl), ported in the S05 stack.
# Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`. KILL names the testset of
# test/files/test_stream_class_a_swipl.jl EXPECTED to fail: nothing was compiled or run, the verdicts are the battery's.
# TARGETS (audit D-0238): Slock and StryLock have no caller in src/; the one test file that calls them is the class A file.
T = ["test/files/test_stream_class_a_swipl.jl"]
TARGETS = T                                    # the baseline's (mutate_ci.py plan reads TARGETS)
S = "src/os/pl-stream.jl"


def m(i, file, old, new, targets=T):
    return dict(id=i, file=file, targets=targets, old=old, new=new)


MUTANTS = [
    m("S05A-lock-noop (KILL Slock and StryLock: the lock count and the temporary buffer)", S,
      "    SLOCK(s)\n    return S__lock(s)\n", "    SLOCK(s)\n    return 0\n"),
    m("S05A-trylock-noop (KILL Slock and StryLock: the lock count and the temporary buffer)", S,
      "    STRYLOCK(s) || return -1\n    return S__lock(s)\n", "    STRYLOCK(s) || return -1\n    return 0\n"),
    m("S05A-lock-erased-ok (KILL Slock and StryLock: an erased stream answers -1)", S,
      "    SLOCK(s)\n    return S__lock(s)\n", "    SLOCK(s)\n    S__lock(s)\n    return 0\n"),
    m("S05A-trylock-erased-ok (KILL Slock and StryLock: an erased stream answers -1)", S,
      "    STRYLOCK(s) || return -1\n    return S__lock(s)\n", "    STRYLOCK(s) || return -1\n    S__lock(s)\n    return 0\n"),
]
