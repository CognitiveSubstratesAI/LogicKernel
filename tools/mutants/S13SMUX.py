# ORIGINAL: S13SMUX's mutant list: no swipl-devel counterpart.
# tools/mutants/S13SMUX.py: the mutation battery of S13SMUX (the mutex of a stream). Written, not run.
# Format: tools/mutate_drive.py's (`id`, `file`, `old` (EXACTLY once), `new`, `targets`).
T = "test/core_lang/test_s13smux_swipl.jl"
A = "test/files/test_stream_class_a_swipl.jl"
F1 = "test/files/test_file1_rest.jl"
TARGETS = [T, A, F1]
S = "src/os/pl-stream.jl"
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="S13SMUX-1 Snew makes no mutex", file=S, targets=TARGETS,
         old="    (flags & SIO_NOMUTEX) == 0 && (s.mutex = recursiveMutex())\n", new=""),
    dict(id="S13SMUX-2 Slock takes no mutex", file=S, targets=TARGETS,
         old="    SLOCK(s)\n    return S__lock(s)\n", new="    return S__lock(s)\n"),
    dict(id="S13SMUX-3 StryLock ignores a busy mutex", file=S, targets=TARGETS,
         old="    STRYLOCK(s) || return -1\n", new="    STRYLOCK(s)\n"),
    dict(id="S13SMUX-4 Sunlock keeps the mutex", file=S, targets=TARGETS,
         old="    SUNLOCK(s)\n    unalloc && unallocStream(s)\n", new="    unalloc && unallocStream(s)\n"),
    dict(id="S13SMUX-5 Sunlock keeps the reference", file=S, targets=TARGETS,
         old="    unalloc = Sunreference_free(s)\n", new="    unalloc = SIO_REF_COUNT(s.references[]) == 0 && s.erased\n"),
    dict(id="S13SMUX-6 releaseStream unlocks", file=F, targets=TARGETS,
         old="    s.magic == SIO_MAGIC && return Sunlock(s) == 0\n",
         new="    s.magic == SIO_MAGIC && return S__writeout(s) == 0\n"),
    dict(id="S13SMUX-7 an erased stream keeps the mutex", file=S, targets=TARGETS,
         old="    if s.erased\n        SUNLOCK(s)\n        return -1\n", new="    if s.erased\n        return -1\n"),
    dict(id="S13SMUX-8 Sshare does not repeat the held locks", file=S, targets=TARGETS,
         old="            recursiveMutexLock(m)\n        end\n        s.mutex = m\n",
         new="        end\n        s.mutex = m\n"),
    dict(id="S13SMUX-9 close leaves the buffer locks", file=S, targets=TARGETS,
         old="        rc = Sunlock(s)\n        rval == 0 && (rval = rc)\n", new="        s.locks -= 1\n"),
    dict(id="S13SMUX-10 close keeps the mutex held", file=S, targets=TARGETS,
         old="    s.magic = SIO_CMAGIC\n    SUNLOCK(s)\n", new="    s.magic = SIO_CMAGIC\n"),
    dict(id="S13SMUX-11 SIO_CLOSE_TRYLOCK closes a held stream", file=S, targets=TARGETS,
         old=("            if (flags & SIO_CLOSE_FORCE) == 0\n"
              "                Base.Libc.errno(Base.Libc.EDEADLK)\n"
              "                return -1\n"
              "            end\n"), new=""),
    dict(id="S13SMUX-12 flushing keeps the mutex", file=S, targets=TARGETS,
         old="    SUNLOCK(s)\n    return rc\n", new="    return rc\n"),
]
