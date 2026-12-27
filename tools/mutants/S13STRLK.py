# ORIGINAL: S13STRLK's mutant list: no swipl-devel counterpart.
# Mutation battery of the locks of the current and user streams (src/os/pl-file.jl, src/os/pl-fmt.jl) and of the byte write
# of an unbuffered stream (src/os/pl-stream.jl). Format: tools/mutate_drive.py's. Run once, in CI. NOT RUN: every KILL is an
# EXPECTATION read off test/core_text/test_s13strlk_lock.jl, none observed.
T = "test/core_text/test_s13strlk_lock.jl"
TARGETS = [
    T,
    "test/core_lang/test_fli_api1_cells.jl",
    "test/core_text/test_s13gets3_lock.jl",
    "test/core_text/test_s13gets5_lock.jl",
    "test/files/test_stream_class_a_swipl.jl",
]
F = "src/os/pl-file.jl"
FMT = "src/os/pl-fmt.jl"
W = "src/pl-write.jl"
S = "src/os/pl-stream.jl"
MUTANTS = [
    dict(id="S13STRLK-GO1 the current output is returned unlocked", file=F, targets=TARGETS,
         old="s = getStream(Scurout(ld))\n        if s === nothing",
         new="s = Scurout(ld)\n        if s === nothing"),
    dict(id="S13STRLK-GO2 user as output is returned unlocked", file=F, targets=TARGETS,
         old="s = getStream(Suser_output(ld))\n            if s === nothing",
         new="s = Suser_output(ld)\n            if s === nothing"),
    dict(id="S13STRLK-GI1 the current input is returned unlocked", file=F, targets=TARGETS,
         old="s = getStream(Scurin(ld))\n        if s === nothing",
         new="s = Scurin(ld)\n        if s === nothing"),
    dict(id="S13STRLK-GI2 user as input is returned unlocked", file=F, targets=TARGETS,
         old="s = getStream(Suser_input(ld))\n            if s === nothing",
         new="s = Suser_input(ld)\n            if s === nothing"),
    dict(id="S13STRLK-FI1 format does not lock its stream", file=FMT, targets=TARGETS,
         old="    Slock(out)\n    rval = do_format(",
         new="    rval = do_format("),
    dict(id="S13STRLK-FI2 format does not unlock its stream", file=FMT, targets=TARGETS,
         old="    Sunlock(out)\n",
         new=""),
    dict(id="S13STRLK-WR1 do_write2 does not release its stream", file=W, targets=TARGETS,
         old="        return streamStatus(ld, s) && rc ? FTRUE : FFALSE\n",
         new="        return rc ? FTRUE : FFALSE\n"),
    dict(id="S13STRLK-FB1 an unbuffered byte stays in the Julia IO", file=S, targets=TARGETS,
         old="if S_write(s, one, 1, 1) != 1 ||\n                (s.functions == Siofunctions && h isa Sjulia_io && Sflush_julia_io(h) < 0)",
         new="if S_write(s, one, 1, 1) != 1"),
]
