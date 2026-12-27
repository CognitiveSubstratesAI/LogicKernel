# ORIGINAL: S13GETS3's mutant list - a test tool with no twin in swipl-devel.
# The stream lock of pl-file.c (getStream, tryGetStream, releaseStream, get_stream_handle). Written from the files' text,
# NOT run. A mutant that keeps a lock is killed by the lock count before any wait.
TARGETS = ["test/core_text/test_s13gets3_lock.jl"]
T = TARGETS
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="S13GETS-1 getStream takes no lock", file=F, targets=T,
         old="    if s.magic == SIO_MAGIC && Slock(s) == 0\n",
         new="    if s.magic == SIO_MAGIC\n"),
    dict(id="S13GETS-2 releaseStream only writes out", file=F, targets=T,
         old="    s.magic == SIO_MAGIC && return Sunlock(s) == 0\n",
         new="    s.magic == SIO_MAGIC && return S__writeout(s) == 0\n"),
    dict(id="S13GETS-3 tryGetStream takes no lock", file=F, targets=T,
         old="    if s !== nothing && s.magic == SIO_MAGIC && StryLock(s) == 0\n",
         new="    if s !== nothing && s.magic == SIO_MAGIC\n"),
    dict(id="S13GETS-4 get_stream_handle never skips the lock for SH_UNLOCKED (blob arm)", file=F, targets=T,
         old="        if (flags & SH_UNLOCKED) != 0\n            return s\n",
         new="        if false\n            return s\n"),
    dict(id="S13GETS-5 get_stream_handle returns a named stream unlocked", file=F, targets=T,
         old="                locked = getStream(stream)\n                if locked !== nothing\n",
         new="                locked = stream\n                if locked !== nothing\n"),
]
