# ORIGINAL: S13GETS5's mutant list - a test tool with no twin in swipl-devel.
# The stream lock of PL_write_term (pl-write.c) and with_tty_raw/1 (pl-file.c): one mutant for each path that takes or
# gives back the lock. Written from the files' text, NOT run.
TARGETS = ["test/core_text/test_s13gets5_lock.jl"]
T = TARGETS
W = "src/pl-write.jl"
F = "src/os/pl-file.jl"
MUTANTS = [
    dict(id="S13GETS5-1 PL_write_term takes no lock", file=W, targets=T,
         old="    out = PL_acquire_stream(s)\n    out === nothing && return false\n",
         new="    out = s\n"),
    dict(id="S13GETS5-2 PL_write_term does not release", file=W, targets=T,
         old="    rc = PL_release_stream(ld, out) && rc\n",
         new=""),
    dict(id="S13GETS5-3 PL_write_term releases only after a write that succeeded", file=W, targets=T,
         old="    rc = PL_release_stream(ld, out) && rc\n",
         new="    rc = rc && PL_release_stream(ld, out)\n"),
    dict(id="S13GETS5-4 PL_write_term goes on with a closed stream", file=W, targets=T,
         old="    out === nothing && return false\n    PutOpenToken",
         new="    out === nothing && (out = s)\n    PutOpenToken"),
    dict(id="S13GETS5-5 with_tty_raw takes no lock", file=F, targets=T,
         old="    stream = getStream(Suser_input(ld))\n    if stream === nothing\n",
         new="    stream = Suser_input(ld)\n    if stream === nothing\n"),
    dict(id="S13GETS5-6 with_tty_raw does not release", file=F, targets=T,
         old="    save && PopTty(gd, ld, stream, buf, true)\n    releaseStream(stream)\n",
         new="    save && PopTty(gd, ld, stream, buf, true)\n"),
    dict(id="S13GETS5-7 with_tty_raw releases only when the goal succeeds", file=F, targets=T,
         old="    save && PopTty(gd, ld, stream, buf, true)\n    releaseStream(stream)\n",
         new="    save && PopTty(gd, ld, stream, buf, true)\n    rval && releaseStream(stream)\n"),
]
