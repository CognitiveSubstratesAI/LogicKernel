# S13SEXC: the record of a stream's pending exception is erased where pl-stream.c erases it (Sset_exception, unallocStream).
# Every row is to be killed by test/files/test_s13sexc_swipl.jl; the other targets exercise the same code.
S = "src/os/pl-stream.jl"
F = "src/os/pl-file.jl"
TARGETS = [
    "test/files/test_s13sexc_swipl.jl",
    "test/core_lang/test_stream_exception_swipl.jl",
    "test/core_lang/test_stream1_swipl.jl",
    "test/files/test_stream_filter_swipl.jl",
]

MUTANTS = [
    dict(id="S13SEXC-1 the dropped record is not erased (KILL x01)", file=S, targets=TARGETS,
         old="        ld === nothing || Base.invokelatest(erase_stream_exception!, ld, e[])\n",
         new="        nothing\n"),
    dict(id="S13SEXC-2 the filter on the stream records the exception too (KILL x03)", file=S, targets=TARGETS,
         old="        ex === nothing || (s.exception = Ref{AbstractStreamException}(ex))\n",
         new="        ex === nothing || (s.exception = Ref{AbstractStreamException}(ex))\n        ex === nothing || s.upstream === nothing || (s.upstream.exception = Ref{AbstractStreamException}(ex))\n"),
    dict(id="S13SEXC-3 Sclearerr does not pass the engine on (KILL x01, x03)", file=S, targets=TARGETS,
         old="        Sset_exception(us, nothing, ld)\n",
         new="        Sset_exception(us, nothing)\n"),
    dict(id="S13SEXC-4 the close does not erase the record (KILL x04)", file=S, targets=TARGETS,
         old="        S__erase_exception(s, ld)               # unallocStream(): Julia's GC frees the rest\n",
         new="        nothing\n"),
    dict(id="S13SEXC-5 the last release does not erase the record (KILL x05)", file=S, targets=TARGETS,
         old="    S__erase_exception(s, ld)                   # unallocStream()\n",
         new="    nothing\n"),
    dict(id="S13SEXC-6 unallocStream does not erase the record (KILL x06)", file=S, targets=TARGETS,
         old="    S__erase_exception(s, ld)\n    return (s.flags",
         new="    return (s.flags"),
    dict(id="S13SEXC-7 the collector's erased arm does not erase the record (KILL x06)", file=F, targets=TARGETS,
         old="        S__erase_exception(s, ld)                   # unallocStream(s)\n",
         new="        nothing                         # unallocStream(s)\n"),
    dict(id="S13SEXC-8 reportStreamError does not erase the record it raised (KILL x07)", file=F, targets=TARGETS,
         old="                PL_erase(ld, (exr[]::StreamException{T}).record)    # PL_erase(s->exception)\n",
         new=""),
]
